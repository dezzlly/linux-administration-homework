# Перевірка виконання — 16.12.2026

Автор: Осипенко. Регіон AWS: **us-west-2**.
Перевірено реальне створення чотирьох режимів модуля у спільній disposable VPC.
Стенд повністю видалено після перевірки.

## Локальна та CI-перевірка

- Terraform **1.14.9**, AWS provider **6.75.0**.
- `terraform fmt -check -recursive` — PASS.
- `terraform validate` — PASS для root, bootstrap та verification fixture.
- `terraform test` — **11 passed, 0 failed**, AWS credentials не потрібні.
- Lock-файли містять перевірені хеші для Linux amd64 і Windows amd64.
- [GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/workflows/database.yml) перевіряє кожен push у lesson-db-module.

Тести охоплюють RDS PostgreSQL, RDS MySQL Multi-AZ, Aurora PostgreSQL,
Aurora MySQL з reader у другій AZ; правильний порт/family/параметри,
автоматичний вибір класу й перевизначення параметрів.
Окремий regression test планує DB разом із новою application SG, ID якої ще невідомий.
Негативні тести: engine поза postgres/mysql, одна підмережа, публічний CIDR,
відсутня назва final snapshot, чужа VPC, дві підмережі в одній AZ.

## Реальна перевірка AWS

| Режим | AWS engine | Версія | Клас | Підтверджений статус |
| --- | --- | --- | --- | --- |
| rds_postgres | postgres | 18.3 | db.t4g.micro | available |
| rds_mysql | mysql | 8.4.13 | db.t4g.micro | available |
| aurora_postgres | aurora-postgresql | 17.9 | db.t4g.medium | available |
| aurora_mysql | aurora-mysql | 8.0.mysql_aurora.3.10.3 | db.t4g.medium | available |

Підтверджено через AWS API для кожної БД:

- Instance `available`; Aurora має один початковий writer у cluster.
- Storage encryption увімкнено, `PubliclyAccessible=false`.
- DB subnet group належить створеній VPC; SG без публічного ingress.
- RDS-managed master secret має статус `active`; пароль не виводився.
- Користувацькі parameters: PostgreSQL `max_connections=150`, `log_statement=ddl`,
  `work_mem=4096`; MySQL `max_connections=150`, `slow_query_log=1`.
- Повторний `terraform plan -detailed-exitcode` завершився **exit 0**.

Створення виконувалося з remote state у versioned encrypted S3 bucket,
із DynamoDB та S3 lockfile. Bootstrap зберігав власний local state.
SQL-запити не виконувалися: fixture ізольований, не має зовнішнього доступу.
Збережені параметри підтверджено API; runtime tuning під навантаженням не перевірявся.
Реальні deployment виконувалися з multi_az=false, а топологію multi_az=true
перевірено mock-планами. Production-конфігурація потребує власного tuning та backup policy.
У disposable fixture retention RDS дорівнює 0, Aurora — 1; default модуля — 7 днів.

## Очищення

Основний fixture видалено перед backend. Обидва Terraform state порожні.
AWS API підтвердив відсутність усіх чотирьох DB deployment та їхньої VPC,
S3 bucket і DynamoDB table. CloudWatch log groups стенда також видалено.
Додаткова API-перевірка підтвердила видалення managed secrets та відсутність snapshots.
Final snapshots у disposable fixture явно вимкнено.

## Докази

- [Структурований AWS-звіт](evidence/aws-verification.json)
- [Результати Terraform команд](evidence/terraform-run-summary.txt)
- [Підтверджені результати AWS API](evidence/verified.png)
- [AWS Console під час очищення](evidence/databases.png)
- [Підтвердження очищення](evidence/cleanup.png)

Інфраструктурна ревізія: `3c92bbefefa858b0577daa51d5cbf6ea8c2c6a39`.
Фінальна ревізія додає документацію, regression test та результати перевірок.
Архів не містить state, локального backend.hcl, .terraform або паролів.
