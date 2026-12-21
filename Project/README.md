# Фінальний проєкт: розгортання інфраструктури DevOps на AWS

Автор: **Осипенко**. Гілка: [`final-project`](https://github.com/dezzlly/linux-administration-homework/tree/final-project).
Архів: `final_DevOps_Осипенко.zip`.

**Статус:** реально розгорнуто й перевірено в AWS 21.12.2026, після демонстрації
стенд повністю видалено. Підтверджено CI/CD, RDS, Prometheus/Grafana та HPA 2 → 6 → 2.
Докази й навчальний IAM-режим: [VERIFICATION.md](VERIFICATION.md).

## Архітектура

```mermaid
flowchart LR
  S[GitHub: final-project] --> J[Jenkins: tests + Kaniko]
  J --> E[Amazon ECR]
  J --> G[GitHub: final-gitops]
  G --> A[Argo CD]
  A --> D[Django + Nginx / EKS]
  E --> D
  D --> R[Private RDS / Aurora PostgreSQL]
  H[Metrics Server + HPA 2–6] --> D
  D --> P[Prometheus / ServiceMonitor]
  K[Kubelet + kube-state-metrics + node-exporter] --> P
  P --> F[Grafana]
```

VPC `10.90.0.0/16`: три public subnet з IGW і три private subnet у різних AZ.
Приватні вузли отримують outbound-доступ через NAT Gateway. EKS API має приватний
endpoint та публічний endpoint лише для `public_access_cidrs` оператора.
RDS не має public endpoint; SG дозволяє PostgreSQL тільки з SG вузлів EKS.

EKS managed node group за замовчуванням містить **3 × t3.large**, Kubernetes 1.35,
AL2023. Установлено Metrics Server, EBS CSI, Pod Identity Agent, CoreDNS, VPC CNI,
kube-proxy. Pod Identity надає Jenkins право push лише до свого ECR, EBS CSI —
керування томами. Control-plane logs мають retention 7 днів і керуються Terraform.

RDS або Aurora PostgreSQL: encrypted storage, Secrets Manager для master password,
backup retention 7 днів. CloudWatch log groups також керуються Terraform з retention
7 днів та видаляються після бази. Django працює під окремим `djangoapp` без superuser/CREATEDB;
SQL-міграції належать цьому користувачу. DB-з'єднання використовують TLS (`require`).
Для production додайте перевірку сертифіката `verify-full` із RDS CA bundle.
Master password не потрапляє в Terraform state: оператор зчитує його лише для
тимчасового bootstrap pod, який видаляється разом із temporary Secret.

Jenkins, Prometheus, Alertmanager і Grafana використовують gp3 PVC. Сервіси за
замовчуванням мають тип ClusterIP і відкриваються оператору через port-forward.
Argo CD використовує TLS; його self-signed сертифікат потрібно довірити локально
або замінити власним. Паролі створюються поза Terraform; в Git їх немає.

**Це платний навчальний стенд.** Один NAT і single-AZ RDS зменшують вартість,
але не дають повної стійкості до відмов AZ. HPA масштабує **pods**, а не EC2-вузли:
node group має межі 2–6, автоматичний Cluster Autoscaler/Karpenter не встановлено.
Навчальні defaults дозволяють видалення RDS **без фінального snapshot** та ECR
разом із images. Після демонстрації виконайте очищення нижче.

## Структура

```text
Project/
  main.tf, variables.tf, outputs.tf, backend.tf, .terraform.lock.hcl
  terraform.tfvars.example
  bootstrap/                 # S3 + DynamoDB; незалежний локальний state
  platform/                  # Helm/Kubernetes providers; окремий remote state
  modules/
    s3-backend/               # encrypted/versioned S3 + DynamoDB LockID
    vpc/                     # subnets, IGW, NAT, routes
    ecr/                     # immutable tags, scan-on-push
    eks/                     # cluster, nodes, IAM, addons, EBS CSI
    rds/                     # rds.tf + aurora.tf + shared resources
    jenkins/                 # Helm, JCasC, Kubernetes build agents
    argo_cd/                 # Helm + Application/repository chart
    monitoring/              # kube-prometheus-stack
  charts/django-app/         # Deployment, Service, ConfigMap, HPA, metrics, dashboard
  Django/                    # app, Dockerfile, Jenkinsfile, docker-compose.yaml
  scripts/                   # bootstrap secrets, checks, credentials
  tests/                     # mock Terraform regression tests; AWS не створюють
  evidence/                  # фактичні результати перевірок без secrets/state
```

Terraform має три незалежні root-модулі: `bootstrap`, `Project`, `platform`.
Kubernetes/Helm providers ініціалізуються після готовності EKS. Backend не може
створити сам себе в тому самому init, тому S3/DynamoDB bootstrap виконується першим.
У кожному етапі розгортання ресурсів виконується звичайний `terraform apply`.

## Передумови

AWS CLI v2 з чинною сесією, Terraform **1.14.9**, kubectl, Helm 3.17.3+, Python 3.10+,
Git. Docker потрібен лише для локального Compose; Jenkins збирає через Kaniko.
Python `PyYAML==6.0.3` потрібен для локальних перевірок чартів.

AWS principal потребує дозволів для VPC, EC2, EKS, IAM/PassRole, ECR, RDS,
Secrets Manager, CloudWatch, S3 та DynamoDB. Для Secret bootstrap потрібні
`secretsmanager:GetSecretValue` і доступ kubectl адміністратора цього кластера.
Квоти: EKS, EC2 On-Demand vCPU, NAT/EIP та DB instances. Обирайте Kubernetes
версію зі standard support у вашому регіоні; [офіційний календар EKS](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html).

```bash
git clone --branch final-project https://github.com/dezzlly/linux-administration-homework.git
cd linux-administration-homework/Project
aws sts get-caller-identity
terraform version
kubectl version --client
helm version
```

`InvalidClientTokenId`/`ExpiredToken` означає, що потрібно оновити власну AWS сесію.
Не додавайте AWS access keys або GitHub tokens до файлів репозиторію.

## 1. Змінні та backend

Скопіюйте `terraform.tfvars.example` у `terraform.tfvars`. Замініть тестовий
`203.0.113.10/32` власним public IP/32 (дізнатися: `https://checkip.amazonaws.com`).
Це IP клієнта, де запускаються Terraform platform і kubectl. Для CloudShell
використовуйте IP саме CloudShell. `0.0.0.0/0` відхиляється validation.
Якщо IP зміниться, оновіть allowlist через інфраструктурний apply.

Регіон у bootstrap та основному `terraform.tfvars` має збігатися.

```bash
terraform -chdir=bootstrap init
terraform -chdir=bootstrap apply -var="aws_region=us-west-2"
python scripts/initialize-backend.py
terraform init -backend-config=backend.hcl
terraform fmt -check -recursive
terraform validate
terraform plan
terraform apply
```

Bucket має унікальну назву з account ID і регіоном. DynamoDB забезпечує locking
згідно з вимогами завдання. Lock-файли provider містять контрольні суми для Linux
і Windows. Backend files, tfvars, plans і states виключено з Git.
Bootstrap state залишається локально в `bootstrap/`: збережіть його до очищення.

Для Aurora задайте `use_aurora=true` **до першого apply**; `db_multi_az=true`
додає reader в іншій AZ. Перемикання вже заповненої RDS на Aurora не переносить дані.
Для збереження даних задайте `db_deletion_protection=true`,
`db_skip_final_snapshot=false`, унікальний `db_final_snapshot_identifier`.

## 2. Секрети та Kubernetes-сервіси

```bash
aws eks update-kubeconfig --region us-west-2 --name final-project
kubectl get nodes
python scripts/create-secret.py
python scripts/create-jenkins-secret.py
python scripts/create-monitoring-secret.py
python scripts/configure-platform.py
terraform -chdir=platform init -backend-config=backend.hcl
terraform -chdir=platform plan
terraform -chdir=platform apply
```

`create-secret.py` отримує endpoint/Secrets Manager ARN з Terraform outputs,
створює `django-secrets` один раз, через тимчасовий postgres pod налаштовує
неадміністративну DB role та завжди видаляє bootstrap pod і master Secret.
Повторний запуск зберігає ключ Django та пароль. Користувач `djangoapp` володіє
створеними ним міграціями; додаткової доступності бази з Інтернету не потрібно.

`create-jenkins-secret.py` запитує username і fine-grained GitHub token через
приховане введення. Token має `Contents: Read and write` тільки для цього repo;
він потрібен Jenkins для commit до `final-gitops`. Kubernetes Secret
`jenkins-github` передається JCasC через env; token не записується в Git/state.
Якщо token змінено після старту Jenkins, перезапустіть controller pod.

GitOps-гілка `final-gitops` має вже існувати. Для власного fork створіть її
від своєї `final-project`, задайте `source_repo_url`/`gitops_repo_url` в
`platform/terraform.tfvars.json` і відповідні URL у GitOps chart values.
`configure-platform.py` повторно генерує цей локальний JSON, тому власні URL
додавайте після його запуску. Той самий repo використовується у двох різних гілках.

Jenkins chart 5.15.12, Argo CD chart 10.20.12, kube-prometheus-stack chart 96.9.1
зафіксовано змінними відповідних модулів. Моніторинг установлюється перед Argo CD
Application, тому CRD ServiceMonitor уже існує при першій GitOps-синхронізації.

Навчальний account без IAM CreateRole може використати `existing_*_role_arn` та
`ecr_token_auth=true` з tfvars example. Ролі мають бути заздалегідь налаштовані
адміністратором; Terraform їх не редагує. Після створення namespace jenkins
виконайте `python scripts/create-ecr-secret.py`: цей fallback ECR token живе 12 годин.
Звичайний режим використовує Pod Identity і не потребує ECR Secret.

## 3. Port-forward та готовність

```bash
kubectl get all -n jenkins
kubectl get all -n argocd
kubectl get all -n monitoring
kubectl get all -n final-project
kubectl get pvc -A
kubectl top nodes
kubectl top pods -n final-project
```

У різних терміналах залиште запущеними:

```bash
kubectl port-forward svc/jenkins 8080:8080 -n jenkins
kubectl port-forward svc/argocd-server 8081:443 -n argocd
kubectl port-forward svc/grafana 3000:80 -n monitoring
kubectl port-forward svc/monitoring-kube-prometheus-prometheus 9090:9090 -n monitoring
kubectl port-forward svc/notes-django-app 8082:80 -n final-project
```

| Сервіс | Адреса | Користувач / пароль |
| --- | --- | --- |
| Jenkins | http://localhost:8080 | admin; `python scripts/show-password.py jenkins` |
| Argo CD | https://localhost:8081 | admin; `python scripts/show-password.py argocd` |
| Grafana | http://localhost:3000 | admin; `python scripts/show-password.py grafana` |
| Prometheus | http://localhost:9090 | локальний port-forward |
| Django | http://localhost:8082 | публічна форма нотаток |

Сервіси не публікуються через public LB. Port-forward слухає localhost.
У довіреному локальному середовищі встановіть довіру до self-signed Argo CD
сертифіката або встановіть власний сертифікат. Не вимикайте TLS у production.

## 4. Демонстрація Jenkins → ECR → GitOps → Argo CD

1. У Jenkins відкрийте job **django-cicd** → **Build Now**.
2. Дочекайтеся stages: Checkout Django → Test Django (PostgreSQL sidecar, 8 tests)
   → Build and push ECR → Update GitOps final-gitops.
3. Перевірте `SUCCESS`, artifacts `image-digest.txt` і `gitops-commit.txt`.
4. У `final-gitops` зміниться **лише image repository/tag** у
   `Project/charts/django-app/values.yaml`. Tag: `<source SHA12>-<build number>`.
5. Argo CD Application **django-notes** має перейти у **Synced / Healthy**.
   До першої успішної збірки в новому ECR GitOps tag або placeholder `awaiting-ci`
   може ще не мати образу; нова збірка опублікує image та оновить tag.
6. Перевірте фактичний image та доступність форми:

```bash
kubectl -n argocd get application django-notes
kubectl -n final-project rollout status deployment/notes-django-app --timeout=600s
kubectl -n final-project get deployment notes-django-app -o jsonpath='{.spec.template.spec.containers[0].image}'
python scripts/smoke_test.py --url http://127.0.0.1:8082
```

Для другого циклу змініть видимий текст у `Project/Django/notes/templates/notes/home.html`,
зробіть commit/push до `final-project`. SCM polling (`H/2 * * * *`) запускає Jenkins
автоматично приблизно протягом двох хвилин. Дочекайтеся другого SUCCESS, нового
GitOps commit та Healthy нового образу. Збережіть build number, source/GitOps SHA,
image tag/digest і скриншоти без паролів.

Jenkins не виконує `kubectl apply`: доставкою керує Argo CD. Його `prune/selfHeal`
увімкнено. `/spec/replicas` ігнорується з `RespectIgnoreDifferences=true`, щоб GitOps
не скасовував рішення HPA. Міграції серіалізовано PostgreSQL advisory lock.
Один Gunicorn worker на pod забезпечує коректні process-local Prometheus counters;
продуктивність збільшується через кількість pods.

## 5. Prometheus, Grafana та HPA

У Prometheus → **Status / Targets** перевірте target
`serviceMonitor/final-project/notes-django-app/0` зі станом UP.
Приклади PromQL:

```promql
up{namespace="final-project"}
sum(rate(django_http_requests_total{namespace="final-project"}[2m]))
histogram_quantile(0.95, sum by (le) (rate(django_http_request_duration_seconds_bucket{namespace="final-project"}[2m])))
kube_deployment_status_replicas_available{namespace="final-project"}
```

Створіть кілька нотаток/HTTP-запитів, зачекайте 30–120 секунд для rate-вікна.
У Grafana відкрийте **Django DevOps Final**: HTTP RPS, p95 latency, replica count,
pod memory. Datasource Prometheus налаштовано автоматично. Стандартні Kubernetes
Compute Resources dashboards показують CPU, memory та node metrics.
EKS-managed etcd/scheduler/controller-manager scrape вимкнено, бо їх endpoints
не доступні клієнтам; опис налаштувань є в [upstream chart](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack).

```bash
kubectl get hpa -n final-project
kubectl describe hpa notes-django-app -n final-project
python scripts/check-hpa.py
```

`check-hpa.py` створює обмежене у часі CPU-навантаження у двох поточних Django pods,
спостерігає scale-up понад 2 і повернення до 2, зберігає `hpa-observations.json`.
Це перевірка **реального кластера** на 5–15 хвилин; локальні mock тести її не замінюють.
Requests задані для обох контейнерів; HPA CPU target 70%, min=2, max=6.
Якщо pods Pending, перевірте node capacity; `max_size=6` самостійно вузли не додає.

## 6. Локальна перевірка та CI

З кореня репозиторію:

```bash
docker compose -p final-devops -f Project/Django/docker-compose.yaml up -d --build --wait
docker compose -p final-devops -f Project/Django/docker-compose.yaml exec -T web python manage.py test --verbosity 2
python Project/scripts/smoke_test.py
```

Compose використовує локальний PostgreSQL замість RDS; за замовчуванням порт 80.
Якщо він зайнятий, задайте `HTTP_PORT=8088` у середовищі та використайте
`--url http://127.0.0.1:8088` для smoke test. У PowerShell: `$env:HTTP_PORT="8088"`.

З `Project/`:

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
terraform test
terraform -chdir=bootstrap init
terraform -chdir=bootstrap validate
terraform -chdir=platform init -backend=false
terraform -chdir=platform validate
python -m pip install PyYAML==6.0.3
helm lint charts/django-app
helm lint modules/argo_cd/charts
python scripts/check-charts.py
python scripts/check-monitoring.py
```

GitHub Actions [final.yml](../.github/workflows/final.yml) повторює ці перевірки
на Ubuntu, збирає Docker image, запускає PostgreSQL/Nginx/Django та тести.
CI не має AWS credentials і не виконує реальний AWS apply.

## 7. Очищення

Завершіть port-forward і збережіть лише несекретні докази. Якщо DB deletion
protection увімкнено, спочатку змініть його на false й виконайте окремий apply.
Команди нижче видаляють дані навчального стенда; backup/snapshot потрібний,
якщо дані слід зберегти.

Поки EKS працює, видаліть Argo CD Application з його finalizer і дочекайтеся
видалення Django resources. Це також запобігає залишенню зовнішніх LB при
зміні service.type у власному fork.

```bash
kubectl -n argocd delete application django-notes --wait=true --timeout=300s
kubectl -n monitoring delete prometheus monitoring-kube-prometheus-prometheus --ignore-not-found --wait=true --timeout=300s
kubectl -n monitoring delete alertmanager monitoring-kube-prometheus-alertmanager --ignore-not-found --wait=true --timeout=300s
terraform -chdir=platform destroy
kubectl delete namespace final-project jenkins argocd monitoring --ignore-not-found --wait=true --timeout=300s
kubectl get pv
terraform destroy
terraform -chdir=bootstrap destroy -var="aws_region=us-west-2"
```

Порядок важливий: **platform → AWS infrastructure → backend**.
Prometheus та Alertmanager CR спочатку видаляються при працюючому операторі:
він має зняти `monitoring.coreos.com/status-cleanup` до Helm uninstall.
Після namespace deletion переконайтеся, що gp3 PV із policy Delete і відповідні
EBS volumes видалено, **перш ніж** знищувати EKS/EBS CSI. Якщо volume ще terminating,
зачекайте завершення або виправте помилку CSI; не видаляйте довільні диски account.
Не видаляйте backend, поки remote states ще потрібні для destroy.
Bootstrap використовує локальний state, тому мігрувати remote states назад
для його видалення не потрібно. Після destroy infrastructure/platform state
має бути порожнім, а bootstrap останнім видалить S3 версії та DynamoDB.

Окремо перевірте AWS Console/API: немає final-project EKS, RDS/Aurora,
NAT Gateway/EIP, EBS volumes, ECR, log group, VPC, state bucket та lock table.
Ручні snapshots/retained backups, якщо ви їх увімкнули, видаляються окремо
після рішення про збереження даних. Не змінюйте ресурси попередніх ДЗ або чужі ресурси.

Локальне очищення Compose (видаляє його навчальні дані):

```bash
docker compose -p final-devops -f Project/Django/docker-compose.yaml down --volumes
```

## Відповідність критеріям здачі

| Критерій | Реалізація | Доказ для демонстрації |
| --- | --- | --- |
| Архітектура, 20 | Terraform modules VPC/EKS/RDS/ECR/services | apply + AWS resource status |
| Безпека, 20 | private nodes/DB, SG, CIDR allowlist, IAM Pod Identity, external secrets | SG/IAM/API checks |
| CI/CD, 30 | Jenkins tests/build/push → GitOps branch → Argo auto-sync | два SUCCESS, SHA/digest, Synced/Healthy, smoke |
| Моніторинг/масштабування, 20 | Prometheus, Grafana, ServiceMonitor, HPA | dashboard, target UP, real scale-up/down |
| Документація, 10 | структура, запуск, port-forward, cleanup, verification | README та evidence |

До LMS додайте посилання на `final-project` і ZIP `final_DevOps_Осипенко.zip`.
Не додавайте `.terraform`, AWS/GitHub credentials, tfvars, states/plans, `.env`
або скриншоти з паролями. Результати реального AWS запуску та демонстраційні докази
додано у VERIFICATION.md та evidence/.
