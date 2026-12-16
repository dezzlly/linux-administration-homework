# Домашнє завдання №7 — Вивчення Helm

Гілка: [lesson-7](https://github.com/dezzlly/linux-administration-homework/tree/lesson-7).
Terraform створює Amazon EKS і приватний ECR. Helm розгортає Django Notes з ДЗ4:
Deployment, публічний LoadBalancer, ConfigMap та HPA **2–6 подів / CPU 70%**.
Фактичні результати запуску наведено у [VERIFICATION.md](VERIFICATION.md).

```text
Internet → AWS Classic Load Balancer:80 → Service → Pod (2–6)
                                                   ├─ Nginx:8080 → /static/
                                                   └─ Gunicorn/Django:8000 → PostgreSQL:5432
```

## Структура

```text
lesson-7/
├── main.tf, variables.tf, outputs.tf, backend.tf
├── backend.hcl.example
├── bootstrap/main.tf             # Окремий локальний стейт backend / відновлення мережі
├── modules/
│   ├── s3-backend/                # S3 + DynamoDB з ДЗ5
│   ├── vpc/                       # Пошук наявної VPC та теги підмереж
│   ├── ecr/                       # Immutable tags, scanning, AES256
│   └── eks/                       # IAM, EKS, managed nodes, add-ons
├── charts/django-app/
│   ├── Chart.yaml, values.yaml
│   └── templates/                 # Deployment, Service, ConfigMap, HPA, PostgreSQL, Ingress
├── scripts/                       # Push/deploy, Secret, міграції, перевірки
├── tests/infrastructure.tftest.hcl
└── VERIFICATION.md
```

## Мережа та стейт

Основний стек **не створює VPC**: модуль `vpc` знаходить `lesson-5-vpc` за Name
та її підмережі. EKS і два managed EC2 nodes працюють у приватних підмережах;
NAT з ДЗ5 забезпечує вихід до ECR та інших API. Публічні підмережі отримують
теги `kubernetes.io/role/elb=1`, приватні — `internal-elb=1`.
Теги кластеру мають значення `shared`: мережа залишається окремим стеком.

Стенд ДЗ5 був видалений після перевірки. Для цього випадку `bootstrap` має
`restore_network=true`: він повторно використовує **той самий модуль мережі
з `lesson-5/modules/vpc`** з тими самими CIDR, AZ і Name. AWS видасть нові ID.
Якщо VPC вже існує, залишайте `restore_network=false`; повторно її створювати
або імпортувати в інший стейт не потрібно.

Bootstrap має власний **локальний** стейт і створює приватний, зашифрований,
версійований S3-бакет та DynamoDB. Основний стек використовує окремий ключ
`lesson-7/terraform.tfstate`. Тому backend можна видалити останнім без міграції
основного стейту під час destroy. DynamoDB locking залишено за умовою ДЗ;
[HashiCorp позначає його deprecated](https://developer.hashicorp.com/terraform/language/backend/s3).
Зберігайте локальний стейт bootstrap до остаточного очищення.

## Передумови

- AWS CLI v2 з чинним входом у навчальний account; IAM права на EKS/EC2/IAM/ECR/S3/DynamoDB.
- Terraform 1.14.9, Helm 3.17.3, kubectl 1.35.x, Docker з Linux containers.
- Bash (Linux, WSL або AWS CloudShell), Python 3.10+; PyYAML потрібний лише для offline-перевірки chart.
- Регіон `us-west-2`, щонайменше 2 доступні AZ та квота на два `t3.medium`.

Нижче команди **Bash**. Залишайте той самий shell і каталог між блоками.
EKS, EC2, NAT та LoadBalancer тарифікуються; після перевірки виконайте очищення.

```bash
git clone --branch lesson-7 https://github.com/dezzlly/linux-administration-homework.git
cd linux-administration-homework/lesson-7
export AWS_REGION=us-west-2 AWS_DEFAULT_REGION=us-west-2 AWS_PAGER=""
aws sts get-caller-identity
```

## 1. Bootstrap backend і підключення мережі

Перевірте, чи залишилася VPC після ДЗ5:

```bash
aws ec2 describe-vpcs --filters Name=tag:Name,Values=lesson-5-vpc \
  --query 'Vpcs[].VpcId' --output text
terraform -chdir=bootstrap init
# Якщо VPC є:
terraform -chdir=bootstrap apply
# Якщо попередній стенд видалено, ЗАМІСТЬ команди вище:
# terraform -chdir=bootstrap apply -var=restore_network=true
terraform -chdir=bootstrap output -raw backend_config > backend.hcl
```

Підтверджуйте лише план з ресурсами свого навчального стенда. Параметр
`restore_network` потрібно надалі передавати з тим самим значенням у plan/apply/destroy.
Він не потрібний основному стеку EKS. Не запускайте bootstrap з порожнім стейтом
поверх уже створеного ним backend; відновіть свій локальний стейт.

## 2. EKS та ECR через Terraform

```bash
client_ip=$(curl -fsS https://checkip.amazonaws.com | tr -d '\n')
export TF_VAR_public_access_cidrs="[\"$client_ip/32\"]"
# Для поточного навчального account використайте готові ролі:
account=$(aws sts get-caller-identity --query Account --output text)
export TF_VAR_existing_cluster_role_arn="arn:aws:iam::$account:role/focc-eks-cluster-role"
export TF_VAR_existing_node_role_arn="arn:aws:iam::$account:role/focc-eks-managed-node-role"
terraform init -backend-config=backend.hcl
terraform plan -out=lesson-7.tfplan
terraform apply lesson-7.tfplan
aws eks update-kubeconfig --region "$AWS_REGION" --name "$(terraform output -raw cluster_name)"
kubectl get nodes -o wide
kubectl -n kube-system rollout status deployment/metrics-server --timeout=5m
kubectl top nodes
```

Для `kubectl` дозволено лише ваш public IPv4/32. Приватний API endpoint також
увімкнений, тому nodes не залежать від зовнішнього CIDR. Якщо IP змінився,
оновіть змінну й виконайте `terraform apply`. Доступ до Kubernetes отримує
IAM principal, що створив кластер; для іншого principal потрібен EKS access entry.
Не створюйте кластер під одним користувачем і не перевіряйте під іншим.

У власному account, де таких готових ролей немає, пропустіть три команди
`account=...` / `export TF_VAR_existing_...` та дозвольте модулю створити свої ролі.
Параметри `existing_cluster_role_arn` та `existing_node_role_arn` дають змогу
використати попередньо налаштовані адміністратором ролі. У цьому режимі Terraform
не створює, не змінює та не видаляє ролі або їхні policies; потрібен `iam:PassRole`.
Роль кластера має довіряти `eks.amazonaws.com` і мати AmazonEKSClusterPolicy,
роль nodes — `ec2.amazonaws.com`, AmazonEKSWorkerNodePolicy, AmazonEKS_CNI_Policy
та ECR pull permissions. При `null` (за замовчуванням) модуль створює власні ролі.

Add-ons `vpc-cni`, `kube-proxy`, `coredns`, `metrics-server` встановлює Terraform;
версії підбираються AWS API для обраної версії Kubernetes. Увімкнено STANDARD
support. Перед зміною версії перевірте [календар EKS](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html).

## 3. Docker → ECR → Helm

```bash
bash scripts/deploy.sh
```

Скрипт виконує `aws ecr get-login-password | docker login`, збирає кореневий
Dockerfile для `linux/amd64`, завантажує образ до ECR з тегом Git commit,
створює namespace і зовнішній Secret та запускає `helm upgrade --install`.
Повторний запуск використовує вже завантажений immutable tag. Для нового коду
спочатку створіть новий commit. Ролі nodes мають ECR pull permissions,
тому `imagePullSecrets` для цього ECR не потрібні.

Непублічні змінні ДЗ4 (`DJANGO_DEBUG`, `DJANGO_ALLOWED_HOSTS`, `POSTGRES_DB`,
`POSTGRES_USER`, `POSTGRES_HOST`, `POSTGRES_PORT`) перенесені у ConfigMap;
Deployment підключає їх через `envFrom.configMapRef`. Ключ Django й пароль БД
генеруються у Kubernetes Secret `django-secrets`, який підключено через
`envFrom.secretRef`. Секрети не зберігаються у values, Git, Terraform state чи ZIP.
`HTTP_PORT` був параметром Compose; у Helm його роль виконує `service.port`.

Init container очікує PostgreSQL, серіалізує міграції PostgreSQL advisory lock
між репліками та збирає статику. Nginx у кожному web-поді читає її зі спільного
`emptyDir`; Gunicorn запускається напряму без повторних міграцій з entrypoint ДЗ4.
Readiness перевіряє реальне з'єднання з PostgreSQL через `/health/`.

**База навчального стенда:** одна репліка PostgreSQL із `emptyDir`. Нотатки
спільні для всіх web-подів і зберігаються при їх масштабуванні, але заміна пода
**самої БД** видалить дані. Для тривалого використання створіть PVC та задайте
`postgres.existingClaim`, або підключіть керовану БД. StatefulSet сам по собі
не робить `emptyDir` постійним. Установлення CSI/storage не входить у це ДЗ.

## 4. Доступ та перевірка

```bash
kubectl get deployment,service,hpa,configmap,pods -n lesson-7
kubectl get configmap notes-django-app -n lesson-7 -o yaml
kubectl describe hpa notes-django-app -n lesson-7
aws ecr describe-images --repository-name lesson-7-django --region "$AWS_REGION"
lb=$(kubectl get service notes-django-app -n lesson-7 -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
echo "http://$lb"
curl --fail "http://$lb/health/"
python3 ../scripts/smoke_test.py --url "http://$lb"
```

Дочекайтеся непорожнього `lb` та оновлення DNS. Відкрийте URL, додайте нотатку,
оновіть сторінку. Smoke test перевіряє форму, CSRF, запис у PostgreSQL, `/health/`
та статичний CSS через публічний балансувальник.

AWS повертає **публічне DNS-ім'я**, яке резолвиться у public IP; фіксованої IP
для Classic Load Balancer немає. У полі EXTERNAL-IP kubectl зазвичай показує
саме це ім'я. Використано [legacy AWS Service Controller](https://docs.aws.amazon.com/eks/latest/best-practices/load-balancing.html)
для навчального Classic Load Balancer. Це не EKS Auto Mode і не AWS Load Balancer Controller;
параметр `loadBalancerClass` навмисно не заданий.

## 5. Реальна перевірка HPA

```bash
kubectl top pods -n lesson-7 --containers
python3 scripts/check-hpa.py
kubectl get hpa -n lesson-7
```

HPA використовує `autoscaling/v2`, CPU target **70%** від суми CPU requests
контейнерів pod (Django 100m + Nginx 25m). `resources.requests.cpu` задано обом
контейнерам. Скрипт створює обмежене в часі CPU-навантаження в двох Django
контейнерах, спостерігає збільшення фактичної кількості реплік та повернення
до двох після завершення навантаження. Він зберігає `hpa-observations.json`.
Максимум 6 — межа, а фактичне число визначає HPA за метриками.
Масштабування web-подів не змінює кількість EC2 nodes; Cluster Autoscaler тут не встановлено.

## Перевірки без AWS

```bash
terraform fmt -check -recursive
terraform init -backend=false -input=false
terraform validate
terraform test
helm lint charts/django-app --set image.repository=example/django --set-string image.tag=test
python3 -m pip install PyYAML==6.0.3
python3 scripts/check-chart.py
```

Для offline init використовуйте чисту копію без уже ініціалізованого S3 backend.
Ці перевірки також запускає [GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/workflows/helm.yml).
Mock-тести не створюють AWS-ресурсів і не замінюють реальне розгортання.

## Бонус: Ingress + TLS

Шаблон вимкнений за замовчуванням; для нього потрібні власний домен,
встановлений Ingress controller, cert-manager і готовий ClusterIssuer.
Версію та спосіб установлення controller вибирайте за його поточною документацією.
[Установлення cert-manager через Helm](https://cert-manager.io/docs/installation/helm/).

```bash
helm upgrade notes charts/django-app -n lesson-7 --reuse-values \
  --set service.type=ClusterIP \
  --set ingress.enabled=true --set ingress.className=nginx \
  --set ingress.host=notes.example.com --set ingress.tls=true \
  --set ingress.clusterIssuer=letsencrypt-prod \
  --set-string config.DJANGO_ALLOWED_HOSTS=notes.example.com \
  --set-string config.DJANGO_CSRF_TRUSTED_ORIGINS=https://notes.example.com \
  --set-string config.DJANGO_TRUST_PROXY=1 --wait
```

DNS має вказувати на публічний балансувальник Ingress controller. Налаштуйте
HTTP-01 solver ClusterIssuer на той самий ingressClassName. Анотація
`cert-manager.io/cluster-issuer` та TLS Secret генеруються шаблоном.
HTTPS-бонус без домену не позначається як перевірений.

## Очищення

Спочатку видаліть Helm Service і дочекайтеся зникнення AWS LoadBalancer,
поки EKS controller ще працює. Не видаляйте кластер раніше за Service.

```bash
helm uninstall notes -n lesson-7 --wait --timeout 10m
aws elb describe-load-balancers --region "$AWS_REGION" \
  --query 'LoadBalancerDescriptions[].{Name:LoadBalancerName,DNS:DNSName}'
# Переконайтеся, що балансувальника цього Service вже немає.
kubectl delete namespace lesson-7
# Видаліть лише образи lesson-7-django (репозиторій захищений від видалення з образами):
# Спочатку теги / manifest lists; потім решта untagged manifests (OCI attestations).
tags=$(aws ecr list-images --repository-name lesson-7-django --filter tagStatus=TAGGED \
  --query 'imageIds[].{imageTag:imageTag}' --output json)
if [ "$tags" != '[]' ]; then
  aws ecr batch-delete-image --repository-name lesson-7-django --image-ids "$tags"
fi
images=$(aws ecr list-images --repository-name lesson-7-django --query imageIds --output json)
if [ "$images" != '[]' ]; then
  aws ecr batch-delete-image --repository-name lesson-7-django --image-ids "$images"
fi
terraform plan -destroy
terraform destroy
# Лише після успішного destroy основного стека:
terraform -chdir=bootstrap destroy
# Якщо bootstrap відновлював VPC, замість попередньої команди:
# terraform -chdir=bootstrap destroy -var=restore_network=true
```

Видалення bootstrap знищує всі версії об'єктів його S3 backend; основний стек
до того часу має бути порожнім. Якщо використано наявну VPC з ДЗ5, bootstrap
не керує нею й не видаляє її. Для відновленої мережі дочекайтеся видалення NAT
і звільнення Elastic IP. Залишайте локальні стейти до перевірки очищення,
не додавайте їх до репозиторію чи ZIP.

## Здача

- Гілка: https://github.com/dezzlly/linux-administration-homework/tree/lesson-7
- Архів: `ДЗ7_Осипенко.zip` без `.git`, `.terraform`, стейтів, планів і секретів.
- Додайте ZIP та посилання у LMS. У полі здачі вкажіть власний вибір підходу
  до оцінювання (перша прохідна оцінка або доопрацювання за фідбеком).
