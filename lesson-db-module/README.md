# Гнучкий Terraform-модуль RDS / Aurora

Автор: **Осипенко**. Гілка: [lesson-db-module](https://github.com/dezzlly/linux-administration-homework/tree/lesson-db-module).

Один модуль створює PostgreSQL або MySQL: `use_aurora=false` — одну
`aws_db_instance`; `true` — `aws_rds_cluster` та початковий writer.
В обох режимах є DB subnet group, окрема SG та instance parameter group.
Aurora також має cluster parameter group. Family визначається за engine/version
через AWS API, тому PostgreSQL-параметри не потрапляють до MySQL.

## Структура

```text
lesson-db-module/
  main.tf, variables.tf, outputs.tf, versions.tf, backend.tf
  backend.hcl.example
  bootstrap/main.tf              # окремий local state: S3 + DynamoDB
  modules/s3-backend/             # backend з ДЗ8–9
  modules/vpc/                    # дві приватні AZ, без NAT/Internet Gateway
  modules/rds/                    # rds.tf, aurora.tf, shared.tf, variables.tf, outputs.tf
  examples/                      # чотири набори tfvars
  tests/                         # mock-перевірки планів і помилок
  VERIFICATION.md, evidence/
```

ECR, EKS, Jenkins, Argo CD та Helm-чарти попереднього ДЗ залишено в
`../lesson-8-9/`. Запуск цього ДЗ створює тільки DB-стенд; EKS для нього не потрібний.

## Запуск

Потрібні Terraform >=1.9 (<2), AWS CLI та IAM-дозволи на VPC, RDS,
Secrets Manager, KMS, CloudWatch Logs, S3 і DynamoDB. Провайдер зафіксовано lock-файлами.
Перед запуском перевірте identity: `aws sts get-caller-identity`.

```bash
git clone --branch lesson-db-module https://github.com/dezzlly/linux-administration-homework.git
cd linux-administration-homework/lesson-db-module
export TF_VAR_bucket_name="YOUR-GLOBALLY-UNIQUE-STATE-BUCKET"
terraform -chdir=bootstrap init
terraform -chdir=bootstrap apply
cp backend.hcl.example backend.hcl
# У backend.hcl вкажіть той самий bucket, region і DynamoDB table з bootstrap.
terraform init -backend-config=backend.hcl
terraform plan -var-file=examples/rds-postgres.tfvars -out=tfplan
terraform apply tfplan
terraform output
```

У PowerShell замість `export` використовуйте `$env:TF_VAR_bucket_name="..."`.
Виберіть один tfvars для state і використовуйте його також для destroy.
`terraform init -backend=false` дозволяє локальну validate/test перевірку,
але не є ініціалізацією backend для реального plan/apply.

За замовчуванням root `name=osypenko-db`, region `us-west-2`, VPC `10.60.0.0/16`.
Модуль мережі створює дві /24 підмережі в різних AZ, приватну route table та associations.
Він не відкриває доступ з CloudShell/інтернету. Для SQL використовуйте клієнт
усередині VPC (наприклад, EKS pod/EC2 через SSM/VPN), дозволивши його SG або CIDR.

## Приклад використання у власній VPC

```hcl
module "rds" {
  source         = "./modules/rds"
  name           = "orders-prod"
  vpc_id         = module.vpc.vpc_id
  subnet_ids     = module.vpc.private_subnet_ids
  use_aurora     = false
  engine         = "postgres"
  engine_version = "16.9" # перевірте доступність у своєму регіоні
  instance_class = "db.t4g.small"
  multi_az       = true
  allowed_security_group_ids = [aws_security_group.application.id]
  final_snapshot_identifier  = "orders-prod-final-20261216"
  parameters = {
    max_connections = { value = "200", apply_method = "pending-reboot" }
    work_mem        = { value = "8192", apply_method = "immediate" }
  }
  tags = { Environment = "production" }
}
```

Три базові PostgreSQL parameters: `max_connections=150`, `log_statement=ddl`,
`work_mem=4096` (KiB). MySQL має `max_connections=150`, `slow_query_log=1`.
`parameters` додає значення або перевизначає базові. `cluster_parameters`
налаштовує лише Aurora cluster group. Перевіряйте допустимі параметри та apply_method
для конкретного family: static потребують `pending-reboot` і перезапуску.
Ці навчальні значення треба налаштувати відповідно до пам’яті та навантаження.

## Зміна типу та розміру

| Режим | use_aurora | engine | Типовий навчальний instance_class |
| --- | --- | --- | --- |
| RDS PostgreSQL | false | postgres | db.t4g.micro |
| RDS MySQL | false | mysql | db.t4g.micro |
| Aurora PostgreSQL | true | postgres | db.t4g.medium |
| Aurora MySQL | true | mysql | db.t4g.medium |

Для Aurora AWS engine автоматично стає `aurora-postgresql` або `aurora-mysql`.
`engine_version` — версія відповідного AWS engine, не довільний PostgreSQL/MySQL tag.
`null` вибирає default регіону; для стабільних розгортань зафіксуйте версію:

```bash
aws rds describe-db-engine-versions --engine aurora-postgresql --default-only --region us-west-2
aws rds describe-orderable-db-instance-options --engine aurora-postgresql --engine-version VERSION --db-instance-class db.t4g.medium --region us-west-2
```

`multi_az=true` у RDS вмикає standby. В Aurora створює writer і один reader
у різних AZ; storage Aurora вже розподілений між AZ навіть з одним writer.
Назва Terraform `writer` означає початкову роль: після failover ролі можуть змінитися,
тому застосунок використовує cluster endpoint. `multi_az=false` залишає один writer.

Зміна `use_aurora` або engine є перебудовою БД, а не міграцією даних.
Для наявних даних створіть паралельний модуль з іншим name/state, перенесіть дані
(dump/restore або DMS), перевірте та переключіть застосунок. Після цього видаліть стару БД.
Оновлення major version не дозволяється автоматично. Class/version перевіряються AWS
на сумісність; apply може перезапустити DB, особливо з apply_immediately=true.

## Усі вхідні змінні modules/rds

| Змінна | Тип | Default | Призначення |
| --- | --- | --- | --- |
| `vpc_id` | `string` | обов’язкова | VPC бази й SG. |
| `subnet_ids` | `list(string)` | обов’язкова | Не менше двох приватних підмереж, різні AZ, одна VPC. |
| `name` | `string` | `"osypenko-db"` | Префікс ресурсів, 1–40 символів: малі латинські літери, цифри, одиночні дефіси. |
| `use_aurora` | `bool` | `false` | true — Aurora cluster; false — звичайна RDS instance. |
| `engine` | `string` | `"postgres"` | Сімейство postgres або mysql. Aurora engine обирається автоматично. |
| `engine_version` | `string` | `null` | Точна версія AWS; null — поточна default version у регіоні. Для відтворюваності задайте явно. |
| `instance_class` | `string` | `null` | Автоматично db.t4g.micro для RDS, db.t4g.medium для Aurora; можна задати власний клас. |
| `multi_az` | `bool` | `false` | RDS: синхронний standby. Aurora: додає reader у відмінній від writer AZ. |
| `database_name` | `string` | `"appdb"` | Початкова база даних: 1–63 латинські літери/цифри, перший символ — літера. |
| `master_username` | `string` | `"dbadmin"` | Ім’я адміністратора, 1–16 літер/цифр; не зарезервоване AWS/движком. |
| `allocated_storage` | `number` | `20` | Початковий обсяг gp3 у GiB, тільки RDS. |
| `max_allocated_storage` | `number` | `100` | Межа RDS storage autoscaling, GiB; 0 вимикає autoscaling. |
| `backup_retention_period` | `number` | `7` | Строк зберігання backup: RDS 0–35, Aurora 1–35 днів. |
| `backup_window` | `string` | `"02:00-03:00"` | Щоденне UTC-вікно backup; не перетинається з maintenance. |
| `maintenance_window` | `string` | `"sun:04:00-sun:05:00"` | Щотижневе UTC-вікно обслуговування. |
| `deletion_protection` | `bool` | `true` | Захист від видалення. Перед destroy окремо застосуйте false. |
| `skip_final_snapshot` | `bool` | `false` | false — зберегти фінальний snapshot при видаленні. |
| `final_snapshot_identifier` | `string` | `null` | Унікальна назва snapshot, обов’язкова при skip_final_snapshot=false. |
| `apply_immediately` | `bool` | `false` | Негайне застосування змін; може спричинити переривання. |
| `kms_key_id` | `string` | `null` | KMS ARN/key для storage; null використовує AWS managed key. |
| `allowed_cidr_blocks` | `list(string)` | `[]` | IPv4 CIDR клієнтів; за замовчуванням доступ не відкрито. |
| `allowed_security_group_ids` | `list(string)` | `[]` | Security Group ID застосунків у тій самій VPC; підтримує ID, невідомі до apply. |
| `parameters` | `map(object({ value = string, apply_method = optional(string, "pending-reboot") }))` | `{}` | Перевизначення/додавання instance parameters; merge із базовими значеннями. |
| `cluster_parameters` | `map(object({ value = string, apply_method = optional(string, "pending-reboot") }))` | `{}` | Лише Aurora: cluster parameters для відповідного family. |
| `tags` | `map(string)` | `{}` | Додаткові теги ресурсів. |

Root додатково приймає `aws_region` (string, `us-west-2`) та `vpc_cidr`
(string, `10.60.0.0/16`). Bootstrap: `bucket_name` (обов’язкова string),
`aws_region` (`us-west-2`), `dynamodb_table_name` (`lesson-db-module-locks`).
Вхід `cluster_parameters` і storage-настройки RDS не використовуються іншим типом БД.

## Виводи та пароль

`endpoint`, `reader_endpoint`, `port`, `engine`, `engine_version`, `database_name`,
`security_group_id`, `subnet_group_name`, `parameter_group_name`,
`cluster_parameter_group_name`, `db_instance_id`, `cluster_id`, `master_user_secret_arn`;
root додатково виводить `vpc_id`. `db_instance_id` містить AWS DBInstanceIdentifier,
`cluster_id` — DBClusterIdentifier; внутрішній RDS resource ID не використовується.
Непридатні поточному режиму ID повертають null.
Aurora endpoint використовуйте після завершення створення writer instance.

Пароль генерує й обертає RDS через Secrets Manager. Terraform не приймає пароль
та не виводить його; ARN не є секретним значенням. Застосунок має отримувати secret
через AWS SDK/Secrets Manager з мінімальними IAM-правами. Storage шифрується;
публічний доступ вимкнено, SG початково не має ingress. CloudWatch exports увімкнено.
Термін зберігання log groups і alarms визначте за політикою середовища.

## Перевірка та видалення

```bash
terraform fmt -check -recursive
terraform init -backend=false -lockfile=readonly
terraform validate
terraform test
```

Каталог `verification/` — додатковий disposable AWS fixture: чотири модулі
одночасно (RDS PostgreSQL/MySQL та Aurora PostgreSQL/MySQL) у спільній окремій VPC.
Він має власний state key і явно вимкнені deletion protection та final snapshots.
Це створює реальні платні DB instances; запускайте лише на час перевірки.

```bash
terraform -chdir=verification init -backend-config=../backend.hcl -backend-config=key=lesson-db-module/verification.tfstate
terraform -chdir=verification apply
terraform -chdir=verification output
terraform -chdir=verification plan -detailed-exitcode  # очікується exit 0
terraform -chdir=verification destroy
```

CI перевіряє fmt, validate та mock tests без AWS credentials і не запускає цей fixture.

Для disposable прикладів захист і final snapshot вимкнено явно. Для production
спочатку додайте `deletion_protection=false`, застосуйте цю зміну та перевірте
унікальний final_snapshot_identifier. Збережіть потрібні backup перед видаленням.

```bash
terraform destroy -var-file=examples/rds-postgres.tfvars
# Переконайтеся: terraform state list — порожній.
# Backend видаляється ОСТАННІМ, після основного стека:
terraform -chdir=bootstrap destroy
```

Bootstrap має власний local state, тому збережіть його до завершення cleanup.
S3 module має force_destroy=true для навчальної очистки всіх версій state:
не використовуйте цей bootstrap bucket для інших проєктів.
DynamoDB locking залишено для відповідності ДЗ; сучасний S3 backend підтримує
`use_lockfile=true`. Bucket versioning, encryption, блокування public access та TLS policy увімкнено.
Якщо bucket/table видалені, перед новим запуском спочатку повторіть bootstrap.
Фінальні snapshots та CloudWatch log groups можуть пережити destroy; видаляйте
тільки непотрібні ресурси цього стенда. Див. [звіт перевірки](VERIFICATION.md).

## Джерела

- [Terraform RDS instance](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance)
- [Terraform Aurora cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/rds_cluster)
- [AWS Aurora architecture](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/Aurora.Overview.html)
