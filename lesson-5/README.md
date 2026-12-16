# Домашнє завдання №5 — IaC (Terraform)

Гілка: [lesson-5](https://github.com/dezzlly/linux-administration-homework/tree/lesson-5).
Terraform створює в AWS приватний S3-бакет для стейту, таблицю DynamoDB для
блокувань, VPC з 3 публічними та 3 приватними підмережами у трьох зонах
доступності, Internet Gateway, один NAT Gateway та ECR-репозиторій.

**Перевірено в AWS 16.12.2026:** створено всі 28 ресурсів, перевірено
S3 remote state та DynamoDB locking, потім виконано повне очищення.
Докази запуску: [VERIFICATION.md](VERIFICATION.md).

## Структура

```text
lesson-5/
├── main.tf                    # Provider та підключення трьох модулів
├── backend.tf                 # Часткова конфігурація S3 backend
├── backend.hcl.example        # Приклад параметрів backend без ключів AWS
├── variables.tf               # Регіон, за замовчуванням us-west-2
├── outputs.tf                 # URL S3/ECR, DynamoDB, VPC, підмережі, NAT
├── modules/
│   ├── s3-backend/
│   │   ├── s3.tf
│   │   ├── dynamodb.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── vpc/
│   │   ├── vpc.tf
│   │   ├── routes.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── ecr/
│       ├── ecr.tf
│       ├── variables.tf
│       └── outputs.tf
├── tests/infrastructure.tftest.hcl
├── evidence/                  # Звіт AWS API та витяги виводів Terraform
├── VERIFICATION.md            # Результати реального apply та destroy
├── .terraform.lock.hcl         # Зафіксована версія AWS provider
└── README.md
```

## Модулі

**s3-backend.** Ім'я бакета містить AWS account ID та регіон, щоб уникнути
конфліктів глобальних імен. Увімкнено versioning, AES256, усі чотири опції
Block Public Access та заборону HTTP у bucket policy. URI `s3://…` в output
не робить бакет публічним. DynamoDB працює в режимі PAY_PER_REQUEST з ключем
`LockID` типу String та шифруванням. Для навчального очищення бакет має
`force_destroy = true`: видаляються також історичні версії об'єктів.

**vpc.** Мережа `10.0.0.0/16`; публічні CIDR `10.0.1.0/24`–`10.0.3.0/24`,
приватні `10.0.4.0/24`–`10.0.6.0/24`. Публічні підмережі мають маршрут
`0.0.0.0/0 → Internet Gateway`, приватні — `0.0.0.0/0 → NAT Gateway`.
Кожна підмережа явно приєднана до відповідної таблиці маршрутів.
NAT з Elastic IP розташований у першій публічній підмережі. Один NAT зменшує
вартість навчального стенда; це залежність від однієї AZ і можливий міжзонний
трафік. Для production зазвичай потрібен NAT у кожній AZ.

**ecr.** Репозиторій `lesson-5-ecr`, сканування при push, AES256, незмінні теги.
Repository policy делегує push/pull лише поточному AWS account, без публічного
доступу. IAM-користувачам/ролям потрібні власні дозволи; для Docker login окремо
потрібен `ecr:GetAuthorizationToken` в IAM (його не надає repository policy).
Образи це ДЗ не завантажує. Для непорожнього ECR перед destroy видаліть образи.

## Передумови

- Terraform **1.14.x** (перевірка налаштована на 1.14.9), AWS CLI v2.
- Окремий навчальний AWS account / профіль з правами створювати та видаляти
  S3, DynamoDB, VPC, підмережі, маршрути, IGW, NAT, Elastic IP, ECR та їх політики.
- Доступний регіон `us-west-2` і три його AZ; достатні квоти VPC/NAT/EIP.
- Наведені команди виконуються у **PowerShell 7**, із каталогу `lesson-5`.

```powershell
git clone --branch lesson-5 https://github.com/dezzlly/linux-administration-homework.git
cd linux-administration-homework/lesson-5
$env:AWS_PROFILE = "default" # Або власний навчальний профіль
aws sts get-caller-identity
terraform version
```

Зупиніться, якщо `get-caller-identity` повертає помилку або не той account.
Ключі зберігаються в AWS CLI, не у Terraform/Git. Регіон provider та backend
має збігатися. Для іншого регіону перед першим init задайте, наприклад,
`$env:TF_VAR_aws_region = "eu-west-1"`; він має підтримувати AZ a/b/c.

## Перший запуск: створення backend і перенесення стейту

S3 і DynamoDB повинні існувати **до** ініціалізації S3 backend. Тому перший
запуск виконується локально з тимчасово вимкненим `backend.tf`. Не запускайте
цю процедуру поверх уже керованого remote-стейту — для нього див. наступний розділ.

```powershell
Move-Item backend.tf backend.tf.disabled
terraform init
terraform apply -target=module.s3_backend
# Перевірте план: тільки S3, його налаштування та DynamoDB; підтвердьте yes.
# Якщо apply завершився помилкою, виправте її до наступного кроку.
terraform output -raw backend_config | Set-Content -Encoding utf8NoBOM backend.hcl
Move-Item backend.tf.disabled backend.tf
terraform init -migrate-state -backend-config=backend.hcl
# Підтвердьте копіювання локального стейту до S3 словом yes.
terraform plan -out=lesson-5.tfplan
terraform apply lesson-5.tfplan
terraform output
```

`-target` використовується лише під час bootstrap; звичайні запуски охоплюють
усю конфігурацію. Не використовуйте `-reconfigure` замість `-migrate-state`
під час перенесення: потрібно скопіювати наявний стейт, а не почати порожній.
При перерваному bootstrap збережіть локальний стейт і продовжте з невдалого
кроку. Файл `backend.hcl` генерується з output і містить `bucket`, `key`,
`region`, `dynamodb_table`, `encrypt = true`; секретів у ньому немає.

За умовою ДЗ застосовано саме DynamoDB locking. HashiCorp позначає цей механізм
застарілим; сучасна альтернатива — S3 `use_lockfile`. У цьому ДЗ його залишено
для відповідності вимозі: [документація S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3).

## Повторний запуск з наявним backend

Відновіть `backend.hcl` за прикладом, використовуючи той самий account, bucket,
регіон та ключ. Бакет і таблиця вже повинні існувати.

```powershell
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
terraform output
```

## Перевірка

Перевірки без доступу до AWS:

```powershell
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
terraform test
```

Mock-тести перевіряють захист стейту, ключ DynamoDB, кількість і приватність
підмереж, маршрути та асоціації, політику ECR і сканування, підключення модулів.
Вони не створюють AWS-ресурси й не замінюють реальний `apply`.
Ці самі команди виконує [GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/workflows/terraform.yml).

Після реального apply:

```powershell
terraform plan -detailed-exitcode  # 0 = немає змін; 2 = є зміни; 1 = помилка
aws s3api get-bucket-versioning --bucket (terraform output -raw s3_bucket_url).Replace('s3://','') --region us-west-2
aws s3api head-object --bucket (terraform output -raw s3_bucket_url).Replace('s3://','') --key lesson-5/terraform.tfstate --region us-west-2
aws dynamodb describe-table --table-name (terraform output -raw dynamodb_table_name) --region us-west-2
aws ec2 describe-subnets --filters "Name=vpc-id,Values=$(terraform output -raw vpc_id)" --region us-west-2
aws ecr describe-repositories --repository-names lesson-5-ecr --region us-west-2
```

Для іншого регіону замініть `--region`. S3-стейт має бути зашифрований AES256,
таблиця — ACTIVE, підмереж — шість, `scanOnPush` — true.
DynamoDB lock тимчасовий: відсутність lock-рядка після завершення команди нормальна.

### Запуск через AWS CloudShell

За наявності входу в AWS Console можна використати CloudShell з правами
поточного IAM-користувача. Окремі довгострокові ключі для цього не потрібні.
Перевірте account через `aws sts get-caller-identity`; розгортання цього ДЗ
налаштоване на `us-west-2`, навіть якщо саме вікно CloudShell відкрите в іншому регіоні.
Terraform 1.14.9 для Linux amd64 встановлюється окремо з офіційного
[HashiCorp Releases](https://releases.hashicorp.com/terraform/1.14.9/),
із перевіркою SHA256. Робочу директорію та provider доцільно розміщувати в
`/tmp`, щоб не перевищити квоту домашнього каталогу CloudShell.

Порядок bootstrap, перенесення стейту та очищення залишається тим самим.
У Bash замість `Move-Item` використовуйте `mv`, а backend-файл створюйте так:

```bash
terraform output -raw backend_config > backend.hcl
```

Перед видаленням збережіть резервну копію через
`terraform state pull > state-before-destroy.tfstate`, вимкніть `backend.tf`
та виконайте `terraform init -migrate-state` для переходу на локальний стейт.

## Видалення ресурсів

NAT Gateway та Elastic IP тарифікуються, поки існують. Після перевірки
видаліть стенд. Оскільки ця конфігурація сама керує власним backend,
**спочатку перенесіть стейт у локальний файл**, і лише потім запускайте destroy.
Не видаляйте бакет через AWS Console до перенесення стейту.

```powershell
# Виконуйте з того самого каталогу, з ініціалізованим S3 backend.
terraform state pull | Set-Content -Encoding utf8NoBOM state-before-destroy.tfstate
Move-Item backend.tf backend.tf.disabled
terraform init -migrate-state
# Підтвердьте копіювання S3-стейту у локальний backend словом yes.
# Продовжуйте тільки після успішної міграції:
terraform state list
terraform plan -destroy
terraform destroy
# Підтвердьте yes; S3 з усіма версіями та DynamoDB також буде видалено.
# Лише після успішного destroy:
Move-Item backend.tf.disabled backend.tf
```

Це видаляє тільки ресурси цього стейту; інші навчальні роботи не зачіпаються.
Збережіть локальну резервну копію до перевірки очищення, не публікуйте її.
Наступне розгортання після повного destroy знову починається з bootstrap.
Для production backend краще керувати окремим стеком з захистом від видалення.

## Здача

- Гілка: https://github.com/dezzlly/linux-administration-homework/tree/lesson-5
- ZIP: `ДЗ5_Осипенко.zip`, без `.git`, `.terraform`, ключів, стейтів і планів.
- Додайте посилання і ZIP у LMS та вкажіть обраний підхід до оцінювання.
- Фактичні результати перевірки наведено у `VERIFICATION.md`.
