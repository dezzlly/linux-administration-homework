# Результати перевірки фінального проєкту

**Фінальний стенд реально розгорнуто в AWS, перевірено та повністю видалено.**

Період: **21.12.2026 09:34–10:31 Asia/Tbilisi (05:34–06:31 UTC)**. Регіон `us-west-2`.
Використано AWS CloudShell із чинною сесією AWS Console; нові довгострокові
AWS access keys не створювалися. Перевірений фінальний код: commit
[`20dbbfd`](https://github.com/dezzlly/linux-administration-homework/commit/20dbbfd94144fbd04c15703119319e9112202196).
Наступні зміни додають документацію, докази й уточнення порядку очищення.

## Фактичний результат AWS

| Перевірка | Результат |
| --- | --- |
| Bootstrap | S3 versioning + AES256 + Block Public Access; DynamoDB LockID; 6 ресурсів |
| Remote state | Infrastructure/platform states реально зберігалися у S3 з AES256 та VersionId |
| Мережа | 3 public + 3 private subnet; NAT; вузли без public IP |
| EKS | 1.35, три Ready managed nodes, AL2023; усі шість addons ACTIVE |
| API access | private endpoint + public allowlist IP/32 клієнта CloudShell |
| База | RDS PostgreSQL 18.3, encrypted, private, backup retention 7 днів |
| DB Security Group | TCP/5432 лише від SG EKS, без CIDR ingress |
| Django → RDS | користувач `djangoapp`, TLS підтверджено `pg_stat_ssl` |
| ECR | immutable tags, scan-on-push, AES256; digest порівняно з Jenkins artifact |
| Томи | чотири Bound gp3 PVC: Jenkins, Grafana, Prometheus, Alertmanager |
| Моніторинг | Django targets UP; node-exporter/kubelet metrics; Grafana datasource health OK |
| Grafana | дашборд Django DevOps Final із реальними HTTP, latency, replicas, memory |
| Argo CD | автоматична синхронізація, Synced/Healthy; TLS port-forward перевірено з довірою до його cert |
| HPA | **2 → 6 → 2**, реальні Metrics Server CPU measurements, без ручного scale |
| Повторні plans | infrastructure і platform: exit code 0, No changes |
| CloudWatch | EKS та RDS log groups керуються Terraform, retention 7 днів |

У навчальному account використано **попередньо створені EKS/node/EBS IAM ролі**.
Jenkins працював через передбачений `ecr_token_auth=true` fallback із 12-годинним
ECR login у Kubernetes Secret. Shared IAM roles не створювалися, не редагувалися
і не видалялися проєктом. Звичайний режим Jenkins Pod Identity реалізовано в коді
та mock tests; саме цей IAM-режим не був режимом даного реального запуску.

## CI/CD: два повні перевірені цикли

| Jenkins | Запуск | ECR tag | GitOps commit | Результат |
| --- | --- | --- | --- | --- |
| #2 | ручний | `8b04f9772192-2` | [`389358e87c49`](https://github.com/dezzlly/linux-administration-homework/commit/389358e87c4948ccc65d9feecdf28aa2e1d84b01) | SUCCESS / Synced / Healthy |
| #4 | автоматичний SCM polling | `20dbbfd94144-4` | [`103f307adfc9`](https://github.com/dezzlly/linux-administration-homework/commit/103f307adfc9d6a11ffeebb68ccd7821033dcc17) | SUCCESS / Synced / Healthy |

Jenkins виконав tests → Kaniko build → ECR push → GitOps commit.
У текстових логах прибрано ANSI-кольори та кінцеві пробіли; timestamps і результати збережено.
Автоматичний цикл має `SCMTriggerCause`; Argo CD самостійно доставив GitOps revision.
В обох перевірках збіглися Jenkins image digest та ECR digest фактичного Deployment.
HTTP smoke test через port-forward перевірив PostgreSQL SELECT 1, CSRF,
збереження/читання нотатки та static files. У фінальній версії сторінки видно
**DevOps Notes — AWS Final**. Адміністративні сервіси залишалися ClusterIP.

- [Перший цикл: JSON](evidence/first/pipeline-verification.json), [Jenkins log](evidence/first/jenkins-build-2.log).
- [Автоматичний цикл: JSON](evidence/second/pipeline-verification.json), [Jenkins log](evidence/second/jenkins-build-4.log).
- [Перевірки моніторингу, RDS TLS та PVC](evidence/observability/verification.json).
- [Повний ряд вимірювань HPA](evidence/hpa-observations.json).

## Очищення

Видалено **49 керованих ресурсів Terraform** у трьох states:
5 platform + 38 infrastructure + 6 bootstrap.
States порожні. Окремі AWS API checks підтвердили видалення EKS, RDS,
ECR з images, VPC, NAT, EIP, EKS/RDS CloudWatch log groups, state bucket та lock table.
Усі чотири PVC EBS volumes видалено **до** EKS; три EC2 root volumes також видалено.
Додатково підтверджено видалення master Secret RDS та відсутність manual snapshots
і retained automated backups; усі **19 перевірок очищення** успішні.

При очищенні враховано `monitoring.coreos.com/status-cleanup` у Prometheus Operator:
у [runbook](README.md#7-очищення) CR видаляються до зупинки оператора.
Ресурси інших проєктів та попередньо створені IAM ролі не видалялися.
Адреси, resource IDs і service URLs у доказах описують уже видалений стенд.

- [AWS checks та підтвердження очищення](evidence/aws-verification.json).
- [Витяги справжніх Terraform apply/plan/destroy](evidence/terraform-run-summary.txt).

## Скриншоти реальних сервісів

![Jenkins: успішні збірки](evidence/jenkins-success.png)
![Grafana: метрики та HPA](evidence/grafana-dashboard-hpa.png)
![Django з RDS після автоматичного оновлення](evidence/django-final.png)

## Локальна перевірка та GitHub Actions

Terraform 1.14.9, AWS provider 6.75.0, Helm provider 2.17.0, Kubernetes provider 2.38.0.
Успішні fmt/init/validate для всіх трьох roots, **5 mock Terraform tests**, Helm lint
та перевірки render contracts. Docker Compose: PostgreSQL/Django/Nginx,
**8 Django tests**, перевірка міграцій та HTTP smoke test.

[GitHub Actions run 50740605969](https://github.com/dezzlly/linux-administration-homework/actions/runs/50740605969)
на коді `20dbbfd`: обидва jobs `infrastructure` та `application` — success.
Цей CI не використовує AWS credentials; реальні AWS-перевірки наведені вище окремо.
Локальні checks від 20.12 і їх `aws_deployed=false` описують попередній локальний
етап, а не поточний підсумок фінального AWS запуску.

- [Локальні exit codes](evidence/local-checks.json), [виводи команд](evidence/local-checks.txt).
- [GitHub Actions metadata](evidence/github-actions.json).

Git/ZIP не містять tfstate, plans, .terraform, персональних tfvars, .env,
AWS keys або GitHub tokens. Для повторного запуску використайте [README](README.md).
