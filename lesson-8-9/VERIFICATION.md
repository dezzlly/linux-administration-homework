# Перевірка Jenkins + Argo CD

Реальний запуск у AWS `us-west-2`, 16.12.2026, через AWS CloudShell.

Перший успішний повний цикл: Jenkins build **4**, source commit
`42a086a28540`, ECR tag `42a086a28540-4`, GitOps commit
`fba1c0e5e9c600e17e3ac323c3e73a6b443b2d68`.

Підтверджено Jenkins SUCCESS, автоматичну синхронізацію Argo CD до
**Synced / Healthy**, збіг digest ECR з опублікованим образом, дві доступні
репліки Django, HTTP smoke test (PostgreSQL / CSRF / нотатки / статика)
та Jenkins gp3 PVC 8 GiB у стані Bound.

Стенд використовує готові ролі кластера/nodes з попереднього ДЗ та готову
роль EBS CSI через Pod Identity. Спільні IAM-ролі не змінювалися. Для push
у власний ECR застосовано 12-годинний ECR login із чинної CloudShell-сесії:
навчальний користувач не має `iam:CreateRole`, а готова Jenkins-роль обмежена
іншим репозиторієм. Основна Terraform-конфігурація окремої Jenkins IAM-ролі
збережена як стандартний режим; цей режим не позначається як перевірений у цьому account.

## Два повних цикли

| Перевірка | Перший цикл | Повторний цикл |
| --- | --- | --- |
| Jenkins build | 4, SUCCESS | 5, SUCCESS |
| Source commit | `42a086a28540` | `1bd202d90e1a` |
| ECR tag | `42a086a28540-4` | `1bd202d90e1a-5` |
| GitOps commit | `fba1c0e5e9c600e17e3ac323c3e73a6b443b2d68` | `4260002fd1ecefd2658bc0c26dd2003bfa79d031` |
| Argo CD | Synced / Healthy | Synced / Healthy |
| HTTP smoke test | PASS | PASS |

Build 5 запустився **автоматично після push source commit**, без Build Now.
Jenkins API підтвердив причину `SCMTriggerCause`. В обох циклах перевірено
відповідність digest ECR, GitOps revision та фактичного Deployment. Argo CD
синхронізував зміни без ручного sync і без виклику CLI Argo CD із Jenkins.

## Інфраструктура і конфігурація

- Два приватні EKS nodes, Kubernetes 1.35, обидва Ready.
- Terraform встановив Jenkins chart 5.15.12 та Argo CD chart 10.20.12.
- Jenkins controller: 0 executors; Git/Python/Kaniko працюють в окремому pod.
- EBS CSI і Pod Identity працюють; Jenkins gp3 PVC 8 GiB — Bound.
- Дві репліки Django, спільний PostgreSQL, ConfigMap, зовнішній Secret та HPA 2–6.
- Публічний AWS LoadBalancer: HTTP, форма з CSRF, нотатки у PostgreSQL та static CSS — PASS.
- Повторні Terraform plans основного стека та платформи завершилися з exit code 0, **No changes**.

Теги пошуку ELB остаточно керуються самим `aws_subnet`. Дублювання цих тегів
через окремі `aws_ec2_tag` прибрано; під час переходу з Terraform state вилучено
лише шість дубльованих записів тегів, самі підмережі й AWS-теги збережено.
Повторний plan перевірив відсутність змін після переходу.

Перед успішними циклами виправлено requests CPU агента для навчальних nodes
та команду утримання контейнера Kaniko (`/busybox/cat` + TTY). Скасовані під час
налагодження builds не позначаються як успішні; докази стосуються builds 4 і 5.

## Межі перевірки

Основний режим Jenkins IAM role / Pod Identity перевірено Terraform mock-тестами,
але не реальним push у цьому account через обмеження `iam:CreateRole`.
Реальний push виконувався з тимчасовим ECR login (12 годин), переданим окремим
Kubernetes Secret. Постійних AWS access keys у Jenkins немає. Секрети не входять
до Terraform values, Git, evidence чи ZIP. Після перевірки стенд повністю видалено.

ECR спочатку створено через AWS API під час перевірки доступу, потім імпортовано
в ресурс `module.ecr.aws_ecr_repository.this`. Подальше керування та видалення
виконує Terraform. Чистий запуск з README створює ECR без імпорту.

PostgreSQL використовує emptyDir для короткочасного стенда: це не перевірка
довготривалого зберігання даних БД. Окреме повторне навантажувальне тестування HPA
у цьому ДЗ не проводилося; реальний цикл HPA 2 → 6 → 2 збережений у ДЗ7.

## Докази

- [Готовність EKS](evidence/eks-ready.png).
- [Перший успішний цикл](evidence/first-success.png).
- [Автоматичний повторний цикл](evidence/second-success.png).
- [Звіт AWS та очищення](evidence/aws-verification.json).
- [Підсумки Terraform apply / destroy](evidence/terraform-run-summary.txt).
- [Перший цикл: JSON](evidence/first/pipeline-verification.json), [Jenkins log](evidence/first/jenkins-build-4.log), [HTTP smoke](evidence/first/http-smoke-4.txt).
- [Автоматичний цикл: JSON](evidence/second/pipeline-verification.json), [Jenkins log](evidence/second/jenkins-build-5.log), [HTTP smoke](evidence/second/http-smoke-5.txt).
- [Підтвердження очищення](evidence/cleanup.png).

Offline-перевірки пройшли локально та у [GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/runs/49811443207):
Terraform fmt/validate для трьох стеків, два mock-тести, lint двох Helm charts
та перевірка GitOps/values updater. Lock-файли містять hashes для Windows і Linux.

## Очищення

Виконано повне очищення у порядку Application → LoadBalancer → Helm releases →
PVC/EBS → EKS/VPC/ECR → S3/DynamoDB backend. Terraform destroy застосовано через
збережені destroy plans; перед застосуванням перевірено адреси ресурсів стенда.
Видалено 40 ресурсів Terraform: 4 у platform, 30 в основному стеку, 6 у bootstrap.

AWS API підтвердив видалення кластера, VPC, ECR, Jenkins EBS volume,
балансувальника, S3-бакета та DynamoDB-таблиці, відсутність активного NAT
і звільнення Elastic IP. Стейти `platform`, основного стека і `bootstrap` порожні.
Попередньо підготовлені спільні IAM-ролі не входили до state та не видалялися.
У фінальному JSON `success=true`; усі перевірки очищення — `true`.
