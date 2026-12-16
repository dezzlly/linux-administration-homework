# Домашнє завдання №8–9 — Jenkins + Argo CD

Гілка: [lesson-8-9](https://github.com/dezzlly/linux-administration-homework/tree/lesson-8-9).
Окремий репозиторій доставки: [lesson-8-9-gitops, main](https://github.com/dezzlly/lesson-8-9-gitops).

Jenkins збирає Django Notes з попереднього ДЗ через Kaniko, публікує образ
у приватний Amazon ECR, змінює `image.repository` та `image.tag` в Helm values
**іншого репозиторію** і виконує push у `main`. Argo CD самостійно підхоплює
Git commit та синхронізує застосунок у Kubernetes.

```text
Git: lesson-8-9 → Jenkins Kubernetes Agent (Git + Kaniko + Python)
                          ├── Dockerfile → ECR:<commit>-<build>
                          └── commit values.yaml → GitOps repo / main
                                                      ↓
                                            Argo CD auto-sync
                                                      ↓
                                         Helm manifests → EKS
                                                      ↓
                                         Django + PostgreSQL
```

Фактичні результати та обмеження навчального AWS account: [VERIFICATION.md](VERIFICATION.md).
Jenkins не виконує `helm upgrade` і не викликає `argocd app sync`: доставлення
після commit здійснюється автоматично контролером Argo CD.

## Структура

```text
lesson-8-9/
├── main.tf, backend.tf, variables.tf, outputs.tf   # VPC + ECR + EKS
├── bootstrap/                                    # S3 + DynamoDB, локальний стейт
├── platform/                                     # Jenkins + Argo CD, окремий S3 key
├── modules/
│   ├── s3-backend/                                # Private/versioned/encrypted S3
│   ├── vpc/                                       # 3 public + 3 private, NAT
│   ├── ecr/                                       # Immutable tags, scanning
│   ├── eks/                                       # Nodes, add-ons, EBS CSI, Pod Identity
│   ├── jenkins/                                   # Terraform helm_release + JCasC
│   └── argo_cd/
│       ├── argo_cd.tf, values.yaml, ...            # Terraform helm_release
│       └── charts/                                # Application + repository Secret
├── charts/django-app/                             # Початковий chart для GitOps repo
├── Jenkinsfile
├── scripts/                                      # Секрети, values updater, перевірки
├── tests/infrastructure.tftest.hcl
└── README.md
```

У прикладі умови `argo_cd/jenkins.tf` описував Jenkins помилково: тут файл
названо `argo_cd.tf`. Конфігурації Kubernetes/Helm provider розміщено у корені
`platform`, дочірні модулі лише оголошують `required_providers`.

## Передумови

- Bash, Git, Python 3.10+, Terraform 1.14.9, Helm 3.17.3, kubectl 1.35.x, AWS CLI v2.
- AWS account із доступом до EKS, EC2, IAM, ECR, S3 та DynamoDB; регіон `us-west-2`.
- Два `t3.large` у приватних підмережах: Jenkins, Argo CD і build agent потребують пам'яті.
- Власний **публічний** GitOps repo із chart у `charts/django-app` та гілкою `main`.
- GitHub token з `Contents: Read and write` для цього repo. Публічний код читається
  без токена; Jenkins використовує credential `gitops-github` тільки для push.

Наведені команди — **Bash** (Linux / WSL / CloudShell).
Локальні стейти, плани, `.terraform`, токени й `backend.hcl` виключені з Git/ZIP.

```bash
git clone --branch lesson-8-9 https://github.com/dezzlly/linux-administration-homework.git
cd linux-administration-homework/lesson-8-9
export AWS_REGION=us-west-2 AWS_DEFAULT_REGION=us-west-2 AWS_PAGER=""
aws sts get-caller-identity
```

Перевірте account. Якщо використовується AWS-профіль, задайте `AWS_PROFILE` перед
викликами AWS/Terraform. CloudShell використовує чинний вхід у AWS Console.

## 1. Створення backend

```bash
terraform -chdir=bootstrap init
terraform -chdir=bootstrap plan
terraform -chdir=bootstrap apply
terraform -chdir=bootstrap output -raw backend_config > backend.hcl
```

Bootstrap має власний локальний стейт. Основний стек використовує
`lesson-8-9/infrastructure.tfstate`, платформа — `lesson-8-9/platform.tfstate`.
S3 і DynamoDB існують до init основних стеків та видаляються останніми.
Не запускайте bootstrap з порожнім стейтом поверх уже створеного backend.
Зберігайте його `terraform.tfstate` до завершення очищення.

За умовою використано DynamoDB locking. У сучасному Terraform цей спосіб
[позначено deprecated](https://developer.hashicorp.com/terraform/language/backend/s3);
для нового production-проєкту доступний S3 `use_lockfile`.

## 2. EKS, ECR та EBS CSI

```bash
client_ip=$(curl -fsS https://checkip.amazonaws.com | tr -d '\n')
export TF_VAR_public_access_cidrs="[\"$client_ip/32\"]"
terraform init -backend-config=backend.hcl
terraform plan -out=infrastructure.tfplan
terraform apply infrastructure.tfplan
aws eks update-kubeconfig --name lesson-8-9 --region "$AWS_REGION"
kubectl get nodes
kubectl -n kube-system get pods
```

Terraform створює власну VPC `10.89.0.0/16` (не зачіпає видалений стенд ДЗ5),
приватні nodes, ECR і add-ons: CNI, CoreDNS, kube-proxy, metrics-server,
eks-pod-identity-agent та aws-ebs-csi-driver. Public API дозволяє ваш CIDR,
private API увімкнено. Якщо IP змінився, оновіть CIDR через Terraform.

За замовчуванням Terraform створює окремі IAM-ролі кластера, nodes, EBS CSI
та Jenkins Agent. [EKS Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html)
прив'язує Jenkins-роль до `jenkins/jenkins-agent`, EBS-роль — до
`kube-system/ebs-csi-controller-sa`. Jenkins може отримати ECR login, але push/pull
дозволено лише до репозиторію цього стенда. AWS access keys не зберігаються в Jenkins.

У навчальному account із готовими ролями перед plan можна задавати:

```bash
account=$(aws sts get-caller-identity --query Account --output text)
export TF_VAR_existing_cluster_role_arn="arn:aws:iam::$account:role/focc-eks-cluster-role"
export TF_VAR_existing_node_role_arn="arn:aws:iam::$account:role/focc-eks-managed-node-role"
# Якщо адміністратор надав готову роль EBS з trust pods.eks.amazonaws.com:
# export TF_VAR_existing_ebs_role_arn="arn:aws:iam::$account:role/ROLE_NAME"
```

Готові ролі не імпортуються і не змінюються Terraform. Потрібен `iam:PassRole`.
Ролі з trust тільки для іншого OIDC issuer не підходять для Pod Identity.
Якщо немає прав створювати Jenkins-роль, навчальний запасний режим:

```bash
export TF_VAR_ecr_token_auth=true  # Задати перед infrastructure plan/apply
```

Він пропускає створення Jenkins IAM-ролі. Після створення namespace потрібно
виконати `scripts/create-ecr-secret.py` (див. нижче). ECR login діє **12 годин**;
для тривалого автоматичного конвеєра використовуйте основний режим Pod Identity.
Це обмеження fallback, а не повноцінна заміна автоматичної ротації AWS credentials.

## 3. GitOps repo і секрети

У підготовленому [GitOps repo](https://github.com/dezzlly/lesson-8-9-gitops)
chart вже є. Для власної копії створіть окремий repo, скопіюйте туди каталог
`charts/django-app`, виконайте перший commit і push у `main`. Передайте його
URL через `TF_VAR_gitops_repo_url` під час запуску `platform`.

```bash
python3 scripts/create-secret.py
python3 scripts/create-jenkins-secret.py
# Лише якщо TF_VAR_ecr_token_auth=true:
# python3 scripts/create-ecr-secret.py
```

Перший скрипт створює `django-secrets` із випадковими ключем Django й паролем БД.
Повторний запуск зберігає наявні credentials. Другий запитує GitHub token приховано
та надсилає його у Kubernetes через stdin. Секрети не проходять через Terraform.
Після ротації GitHub token перезапустіть Jenkins, щоб JCasC перечитав environment.

## 4. Jenkins та Argo CD через Helm + Terraform

```bash
sed 's@infrastructure.tfstate@platform.tfstate@' backend.hcl > platform/backend.hcl
terraform -chdir=platform init -backend-config=backend.hcl
terraform -chdir=platform plan -out=platform.tfplan
terraform -chdir=platform apply platform.tfplan
terraform -chdir=platform output
```

Окремий `platform` застосовується **після** готовності EKS та add-ons. Providers
використовують `aws eks get-token` через exec, тому короткий строк життя токена
не обмежує тривалість Terraform apply.

Jenkins Helm chart `5.15.12`, Argo CD chart `10.20.12`; provider versions і
checksums зафіксовано у lock-файлах. JCasC створює Kubernetes cloud, GitHub
credential та Pipeline job `django-cicd`. Controller має 0 executors, домашній
каталог Jenkins зберігається на gp3 PVC 8 GiB. Збирання виконує окремий pod.

Argo CD встановлюється першим Helm release, chart із `Application` — другим,
після реєстрації CRD. Application читає GitOps `main/charts/django-app`,
має `automated.prune=true`, `selfHeal=true`, `CreateNamespace=true`.
Argo CD опитує Git приблизно раз на 60–75 секунд; webhook не потрібний.
Зміни HPA у `/spec/replicas` виключено з drift-порівняння.

## 5. Перевірка Jenkins job

У двох окремих терміналах:

```bash
kubectl -n jenkins port-forward svc/jenkins 8080:8080
kubectl -n argocd port-forward svc/argocd-server 8081:80
```

Паролі (не додавайте в скриншоти/репозиторій):

```bash
kubectl -n jenkins get secret jenkins -o jsonpath='{.data.jenkins-admin-password}' | base64 -d; echo
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

Відкрийте [Jenkins](http://localhost:8080), увійдіть як `admin`, відкрийте
`django-cicd` та натисніть **Build Now** для першого запуску. Далі Jenkins
перевіряє source Git кожні 2 хвилини і реагує на новий commit у `lesson-8-9`.

Очікувані stages:

1. **Checkout Django** — отримано source commit.
2. **Build and push ECR** — Kaniko збирає Dockerfile без Docker socket/privileged
   mode, push з унікальним тегом `<12 символів commit>-<BUILD_NUMBER>`.
3. **Update GitOps main** — змінено лише image values, commit і push у другий repo.

Build artifacts містять `image-digest.txt` та `gitops-commit.txt`. Якщо push
відхилено через сторонній commit, pipeline намагається виконати fetch/rebase;
конфлікт зупиняє build. Force push не використовується. Окремий GitOps repo
не створює циклу Jenkins builds, оскільки job відстежує source repo.

Kaniko `v1.23.2-debug` використано відповідно до вимоги ДЗ. Оригінальний
[проєкт архівовано](https://github.com/GoogleContainerTools/kaniko);
для нового production-конвеєра слід обрати підтримуваний builder та перевірити
його сумісність із механізмом AWS authentication.

## 6. Результат в Argo CD

Відкрийте [Argo CD](http://localhost:8081), увійдіть як `admin` та виберіть
`django-notes`. Після Jenkins build дочекайтеся **Synced / Healthy** і порівняйте
revision із commit у GitOps repo. Sync натискати не потрібно.

```bash
kubectl -n argocd get application django-notes
kubectl -n argocd get application django-notes -o jsonpath='{.status.sync.revision}'; echo
kubectl -n lesson-8-9 get deployment,service,hpa,configmap,pods
kubectl -n lesson-8-9 get deployment notes-django-app \
  -o jsonpath='{.spec.template.spec.containers[0].image}'; echo
aws ecr describe-images --repository-name lesson-8-9-django --region "$AWS_REGION"
lb=$(kubectl -n lesson-8-9 get service notes-django-app \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl --fail "http://$lb/health/"
python3 ../scripts/smoke_test.py --url "http://$lb"
```

До першого успішного Jenkins build `awaiting-ci` є початковим тегом, якого немає
в ECR: Application не буде Healthy. Після push значення замінюється реальним тегом.
Для повторної перевірки зробіть source commit, дочекайтеся нового build та
переконайтеся, що GitOps revision і фактичний image у Deployment змінилися.

Публічний Service — навчальний AWS LoadBalancer. PostgreSQL спільний для web-подів,
але використовує **emptyDir**: видалення пода БД видаляє нотатки. Для постійних
даних задайте `postgres.existingClaim` або використовуйте керовану БД.
ConfigMap містить лише несекретні параметри, Secret підключено через `envFrom`.
Init container серіалізує міграції PostgreSQL advisory lock та збирає статику;
Nginx видає її зі спільного volume. HPA масштабує web від 2 до 6 подів за CPU 70%.

Для збирання машинозчитуваних доказів можна виконати з цього каталогу:

```bash
python3 scripts/verify-live.py --output evidence
# Для перевірки автоматичного запуску після нового source commit:
# python3 scripts/verify-live.py --wait-next PREVIOUS_BUILD_NUMBER --output evidence/second
```

Скрипт використовує поточний kubectl context, тимчасовий localhost port-forward,
порівнює digest ECR, GitOps revision та реальний Deployment, перевіряє PVC Jenkins
і виконує HTTP smoke test. Створює JSON-звіт та Jenkins console log без паролів.

## Перевірки без AWS

У чистому checkout без ініціалізованих remote backends:

```bash
terraform fmt -check -recursive
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
terraform -chdir=bootstrap init -input=false -lockfile=readonly
terraform -chdir=bootstrap validate
terraform -chdir=platform init -backend=false -input=false -lockfile=readonly
terraform -chdir=platform validate
helm lint charts/django-app
helm lint modules/argo_cd/charts
python3 -m pip install PyYAML==6.0.3
python3 scripts/check-charts.py
```

[GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/workflows/cicd.yml)
виконує ці перевірки. Mock apply не звертається до AWS. Він перевіряє обидва
режими ролей, а перевірка chart — source/revision, auto-sync, workloads,
підключення Secret та збереження всіх сторонніх values під час оновлення image.

## Очищення

Не видаляйте EKS раніше застосунків, LoadBalancer та EBS volume Jenkins.
Спочатку збережіть потрібні докази виконання; namespace БД видалить нотатки.

```bash
# Запишіть DNS балансувальника перед видаленням Application:
kubectl -n lesson-8-9 get service notes-django-app
kubectl -n argocd delete application django-notes --wait=true --timeout=10m
kubectl delete namespace lesson-8-9 --wait=true --timeout=5m
# Переконайтеся, що саме цей LoadBalancer зник:
aws elb describe-load-balancers --region "$AWS_REGION"
terraform -chdir=platform plan -destroy
terraform -chdir=platform destroy
kubectl delete namespace jenkins argocd --wait=true --timeout=10m
# Дочекайтеся видалення Jenkins PVC/PV та відповідного AWS EBS volume.
kubectl get pv

images=$(aws ecr list-images --repository-name lesson-8-9-django --query imageIds --output json)
if [ "$images" != '[]' ]; then
  aws ecr batch-delete-image --repository-name lesson-8-9-django --image-ids "$images"
fi
terraform plan -destroy
terraform destroy
# Лише коли обидва основні стейти порожні:
terraform -chdir=bootstrap destroy
```

Передавайте ті самі `TF_VAR_*` / profile / region, що й під час apply.
Перевірте відсутність кластеру `lesson-8-9`, його VPC/NAT/EIP/ECR, EBS volume,
S3 backend та DynamoDB. Готові зовнішні IAM-ролі залишаються адміністратору.
При помилці cleanup збережіть стейти й усуньте причину перед видаленням backend.

## Здача

- Source: https://github.com/dezzlly/linux-administration-homework/tree/lesson-8-9
- GitOps: https://github.com/dezzlly/lesson-8-9-gitops/tree/main
- Архів: `lesson-8-9_Осипенко.zip` (також копія `ДЗ8-9_Осипенко.zip`).
- У ZIP є source-проєкт і каталог `gitops-repository/` зі знімком перевіреного `main` другого repo.
- Додайте source URL і ZIP у LMS. Архів не містить credentials, стейтів, планів чи `.git`.
