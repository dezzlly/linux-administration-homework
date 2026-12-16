# Результати перевірки ДЗ5

**Реальне розгортання в AWS успішно виконано 16 грудня 2026 року.**
Створено й перевірено 28 ресурсів у `us-west-2`, після перевірки всі вони
видалені через `terraform destroy`. Використано AWS CloudShell з чинною
сесією AWS Console; довгострокові ключі не створювалися.

Час запуску: **15:02–15:09 за Asia/Tbilisi** (11:02–11:09 UTC).
Перевірена конфігурація: commit
[`0c9fdb8`](https://github.com/dezzlly/linux-administration-homework/commit/0c9fdb89f665f707c5618a761f2fe0351a911c69).
Подальші зміни додають документацію та докази перевірки.

## Реальний запуск AWS

| Перевірка | Результат |
| --- | --- |
| Bootstrap з локальним стейтом | `Apply complete! Resources: 6 added, 0 changed, 0 destroyed.` |
| Перенесення стейту до S3 | Успішно; активний backend має тип `s3` |
| VPC та ECR | `Apply complete! Resources: 22 added, 0 changed, 0 destroyed.` |
| S3 | Versioning Enabled, AES256, чотири опції Block Public Access, заборона HTTP |
| Remote state | Об'єкт `lesson-5/terraform.tfstate` існував у S3, мав AES256 і VersionId |
| DynamoDB | ACTIVE, partition key `LockID` типу String |
| Підмережі | 3 публічні + 3 приватні у трьох AZ; приватні не призначають public IPv4 |
| Маршрути | Усі публічні підмережі приєднані до маршруту через IGW, приватні — через NAT |
| NAT Gateway | `available`, розміщений у публічній підмережі |
| ECR | Scan on push, immutable tags, AES256, policy для власного AWS account |
| Повторний план | Exit code 0: `No changes. Your infrastructure matches the configuration.` |
| Кількість керованих ресурсів | У стейті присутні всі 28 очікуваних ресурсів |
| Конкурентне блокування | За зайнятого LockID інший `terraform plan` відхилено з `Error acquiring the state lock` |
| Зняття тестового блокування | Видалено лише власний lock з умовною перевіркою Info; наступний план знову exit code 0 |

Помилка отримання lock у контрольованій конкурентній перевірці — очікуваний
результат, який підтверджує працездатність DynamoDB locking.

## Очищення

Перед видаленням збережено резервну копію стейту та успішно перенесено
стейт з S3 у локальний backend. План видалення містив лише 28 ресурсів цього ДЗ.

```text
Plan: 0 to add, 0 to change, 28 to destroy.
Destroy complete! Resources: 28 destroyed.
```

Після destroy стейт порожній. Окремі запити до AWS API підтвердили:

- S3-бакет видалено, включно з історичними версіями стейту;
- DynamoDB-таблицю та ECR-репозиторій видалено;
- VPC та шість підмереж видалено;
- NAT Gateway має стан `deleted`;
- Elastic IP звільнено.

Інші ресурси AWS account не змінювалися. URL та ID в артефактах нижче
описують перевірений, уже видалений стенд. Для повторного запуску потрібен
bootstrap за [README](README.md).

## Артефакти

- [AWS API checks, outputs та результат очищення](evidence/aws-verification.json).
- [Витяги зі справжніх виводів Terraform](evidence/terraform-run-summary.txt).

Стейти, збережені плани, ключі та токени не включені до репозиторію або ZIP.

## Локальні перевірки та CI

Terraform **1.14.9**, AWS provider **6.75.0**. Контрольні суми provider
зафіксовані для Windows amd64 і Linux amd64 у `.terraform.lock.hcl`.

| Команда | Результат |
| --- | --- |
| `terraform fmt -check -recursive` | Успішно |
| `terraform init -backend=false` | Успішно |
| `terraform validate` | `Success! The configuration is valid.` |
| `terraform test` | `Success! 4 passed, 0 failed.` |
| [GitHub Actions на Ubuntu](https://github.com/dezzlly/linux-administration-homework/actions/runs/49761823556) | Усі кроки успішні |

Mock-тести перевіряють захист стейту, VPC, ECR та підключення модулів.
Наведений вище реальний запуск окремо підтверджує створення ресурсів в AWS.
