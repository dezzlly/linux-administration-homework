# Фактичні результати перевірки фінального проєкту

Дата підготовки: **20 грудня 2026 року**.

**Реальне розгортання поточного фінального стенда AWS ще не виконано.**
Локальний `aws sts get-caller-identity` повернув `InvalidClientTokenId`;
AWS Console також перенаправила на Sign-In. Нових AWS ресурсів у цьому запуску
не створено. Для завершення перевірки потрібна чинна сесія оператора.

## Що перевірено

- Terraform 1.14.9 / AWS provider 6.75.0: init, fmt, validate для інфраструктури,
  bootstrap та platform.
- П'ять Terraform mock tests: підключення модулів, навчальні IAM roles,
  заборона відкритого EKS API, Aurora option, мінімальна кількість вузлів.
  Ці tests не звертаються до AWS і не є доказом AWS apply.
- Helm lint та rendering Django/Argo CD: HPA 2–6 / CPU 70%, HPA ownership,
  RDS config/TLS, external Secret, image updater, ServiceMonitor, dashboard JSON.
- Rendering справжнього upstream kube-prometheus-stack 96.9.1:
  service names/ports, gp3 storage, зовнішній Grafana Secret, Prometheus selectors,
  datasource UID, відключені недоступні EKS control-plane targets.
- Docker image зібрано. У Compose запущено справжні PostgreSQL, Django, Nginx.
- Вісім Django tests: шість tests нотаток/БД/CSRF і два tests metrics endpoint.
- Перевірено відсутність неврахованих міграцій.
- HTTP smoke test через Nginx: health SELECT 1, CSRF form, запис та читання нотатки,
  віддача static files.

Фактичні exit codes та виводи команд:
[local-checks.json](evidence/local-checks.json), [local-checks.txt](evidence/local-checks.txt).

GitHub Actions на Ubuntu також **успішно завершено**:
[run 50649847347](https://github.com/dezzlly/linux-administration-homework/actions/runs/50649847347),
обидва jobs `infrastructure` та `application` мають conclusion `success`.
Перевірений код: commit `6f1e1fce7e0bba14d85cddd0a024f8e2f7119939`.
Подальший commit змінює лише цей звіт, докази й кінцеві порожні рядки.
Машиночитаний підсумок: [github-actions.json](evidence/github-actions.json).
Локальні Compose containers, network і обидва тестові volumes видалено після перевірки.

Відтворення: з кореня repo запустіть Compose з `HTTP_PORT=8088`, потім
`python Project/scripts/verify-local.py --compose`.
Без Compose: `python Project/scripts/verify-local.py`.
Потрібні Terraform/Helm у PATH і Python PyYAML. Для альтернативних шляхів binaries
використовуйте змінні середовища `TERRAFORM` і `HELM`.

## Що ще має бути підтверджено в AWS

| Перевірка | Поточний статус |
| --- | --- |
| Bootstrap apply, S3 state + DynamoDB lock | NOT RUN для фінального стенда |
| EKS nodes, addons, PVC, IAM, private RDS | NOT RUN |
| Jenkins → ECR → GitOps: два цикли, один автоматичний | NOT RUN |
| Argo CD Synced/Healthy, фактичний image digest | NOT RUN |
| DB migrations/нотатки через RDS | NOT RUN |
| Prometheus target UP, Grafana dashboard з даними | NOT RUN |
| Реальні HPA scale-up та scale-down | NOT RUN |
| Terraform no-change plan та повне AWS cleanup | NOT RUN |

Команди та сценарій демонстрації: [README](README.md).
Архів містить підготовлений код; його не слід представляти як повністю
продемонстроване AWS розгортання до завершення цих пунктів.

## Основа з попередніх ДЗ

Використано модулі з `lesson-8-9` та `lesson-db-module`, які мають власні
протоколи реального AWS запуску/очищення від 16.12.2026. Вони збережені у
відповідних каталогах/гілках репозиторію. Ці попередні докази підтверджують
історію модулів, але не підміняють перевірку їх нової спільної конфігурації.
