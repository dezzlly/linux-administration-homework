# Домашнє завдання — Terraform-модуль баз даних

Поточна робота: **[lesson-db-module/](lesson-db-module/README.md)**.
Універсальний модуль RDS PostgreSQL / MySQL та Aurora, окремі subnet/security/
parameter groups, Secrets Manager, приклади запуску та тести.

Перевірено в AWS 16.12.2026: усі чотири режими створені, повторний plan без змін.
Стенд повністю видалено. Terraform tests: 11/11; GitHub Actions — PASS.

- [Код та інструкції](lesson-db-module/README.md)
- [Перевірка](lesson-db-module/VERIFICATION.md)
- [Гілка lesson-db-module](https://github.com/dezzlly/linux-administration-homework/tree/lesson-db-module)

---

# Домашнє завдання №8–9 — Jenkins + Argo CD

Поточна робота: **[lesson-8-9/](lesson-8-9/README.md)**.
Terraform встановлює Jenkins та Argo CD через Helm. Jenkins збирає Django
через Kaniko, публікує ECR image та оновлює окремий GitOps repo; Argo CD автоматично
синхронізує Helm chart у кластері.

Перевірено в AWS 16.12.2026: два успішні цикли, зокрема автоматичний запуск
після source commit; Argo CD **Synced / Healthy**, публічний HTTP smoke test — PASS.
Стенд повністю видалено. Режим авторизації навчального account описано у звіті.

- [Інструкції запуску та очищення](lesson-8-9/README.md)
- [Перевірка виконання](lesson-8-9/VERIFICATION.md)
- [Гілка lesson-8-9](https://github.com/dezzlly/linux-administration-homework/tree/lesson-8-9)
- [GitOps repo / main](https://github.com/dezzlly/lesson-8-9-gitops/tree/main)

Попередні роботи збережені у каталогах `lesson-5/`, `lesson-7/` та відповідних Git-гілках.

---

# Домашнє завдання №7 — Вивчення Helm

Поточна робота: **[lesson-7/](lesson-7/README.md)** — EKS у мережі ДЗ5,
ECR з Django-образом, Helm-чарт із Deployment, LoadBalancer, ConfigMap та HPA 2–6 / CPU 70%.

Перевірено в AWS 16.12.2026: HPA **2 → 6 → 2**, публічний HTTP smoke test успішний.
Після перевірки всі 45 ресурсів стенда видалено; результати та скриншоти збережено.

- [Документація та команди](lesson-7/README.md)
- [Результати перевірки](lesson-7/VERIFICATION.md)
- [Гілка для здачі lesson-7](https://github.com/dezzlly/linux-administration-homework/tree/lesson-7)

---
# Домашнє завдання №5 — IaC (Terraform)

Поточна робота знаходиться в **[lesson-5/](lesson-5/README.md)**:
S3 + DynamoDB backend, VPC з публічними/приватними підмережами та NAT, ECR.

- [Код і документація ДЗ5](lesson-5/README.md)
- [Гілка для здачі lesson-5](https://github.com/dezzlly/linux-administration-homework/tree/lesson-5)
- Попередні роботи: [lesson-4](https://github.com/dezzlly/linux-administration-homework/tree/lesson-4), [lesson-3](https://github.com/dezzlly/linux-administration-homework/tree/lesson-3).

Файли попередніх завдань збережено нижче та в репозиторії.

---

# Домашнє завдання №4 — Docker 🐳

Гілка для здачі: [`lesson-4`](https://github.com/dezzlly/linux-administration-homework/tree/lesson-4).

**Docker Notes** — Django-застосунок для збереження нотаток у PostgreSQL.
Усі три сервіси запускаються через Docker Compose; запити приймає Nginx.

```text
http://localhost:80 → nginx:80 → web:8000 (Django / Gunicorn) → db:5432 (PostgreSQL)
```

## Склад проєкту

| Файл / каталог | Призначення |
| --- | --- |
| `Dockerfile` | Python 3.12, залежності з requirements.txt, Gunicorn від окремого користувача |
| `docker-compose.yml` | Сервіси `web`, `db`, `nginx`, healthcheck, мережа й постійні томи |
| `nginx/nginx.conf` | Проксіювання запитів до Django та видача статичних файлів |
| `entrypoint.sh` | Міграції, збір статичних файлів і запуск сервера |
| `config/` | Налаштування Django, PostgreSQL та маршрути |
| `notes/` | Модель, міграція, форма нотаток, шаблон і тести |
| `.env.example` | Приклад необов'язкових локальних налаштувань |
| `scripts/smoke_test.py` | HTTP-перевірка Nginx, бази, форми з CSRF і статичних файлів |
| `.github/workflows/docker.yml` | Перевірка всього стека в GitHub Actions |

`web` має мережевий псевдонім `django`, тому `proxy_pass http://django:8000`
працює, як у прикладі завдання. Nginx передає Host та заголовки IP клієнта.
Для Host використано `$http_host`, щоб також зберігати порт при зміні `HTTP_PORT`.
На комп'ютер опубліковано лише порт Nginx, прив'язаний до `127.0.0.1`.
PostgreSQL і Gunicorn доступні всередині мережі Compose.

## Запуск

Потрібні Git і Docker Engine з Docker Compose v2+ або Docker Desktop
у режимі Linux containers. Локально встановлювати Python чи PostgreSQL не потрібно.

```bash
git clone --branch lesson-4 https://github.com/dezzlly/linux-administration-homework.git
cd linux-administration-homework
docker-compose up -d --build
```

Сучасний запис тієї самої команди:

```bash
docker compose up -d --build
docker compose ps
```

Перший запуск потребує завантаження образів і залежностей.
Compose спочатку очікує готовності PostgreSQL, потім Django, далі запускає Nginx.
Міграції й `collectstatic` виконуються автоматично.

Відкрийте **[http://localhost](http://localhost)**, введіть нотатку й натисніть
«Зберегти нотатку». Після перезавантаження сторінки вона залишиться у списку.
Статус бази: **[http://localhost/health/](http://localhost/health/)**:

```json
{"status": "ok", "database": "postgresql"}
```

Цей маршрут виконує `SELECT 1` у PostgreSQL; якщо база недоступна, повертає HTTP 503.

За бажанням скопіюйте `.env.example` у `.env`. Без цього запуск також працює:
Compose містить локальні навчальні значення за замовчуванням.
Якщо порт 80 зайнятий, задайте `HTTP_PORT=8080` у `.env`, повторіть `docker compose up -d`
і відкрийте `http://localhost:8080`. Ключ і пароль у прикладі призначені для локального ДЗ;
перед зовнішнім розгортанням задайте власні секрети. `.env` виключено з Git та образу.
Параметри `POSTGRES_*` ініціалізують базу на порожньому томі; зміна `.env`
не змінює пароль уже створеного користувача PostgreSQL.

## Перевірка

```bash
docker compose up -d --wait
docker compose exec nginx nginx -t
docker compose exec web python manage.py check
docker compose exec web python manage.py makemigrations --check --dry-run
docker compose exec web python manage.py test --verbosity 2
docker compose exec db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT version();"'
```

Шість тестів перевіряють збереження й відображення нотатки, відхилення порожнього
та задовгого тексту, екранування HTML, CSRF і відповіді health endpoint при
доступній та недоступній базі. Тести використовують PostgreSQL.

Додаткова перевірка з комп'ютера з Python 3.9+ (лише стандартна бібліотека):

```bash
python scripts/smoke_test.py
# Для іншого порту:
python scripts/smoke_test.py --url http://localhost:8080
```

Вона надсилає запит через Nginx, перевіряє `/health/`, отримує CSRF cookie,
зберігає унікальну нотатку через форму та перевіряє статичний CSS адмінпанелі.

Для перевірки постійного зберігання додайте нотатку та перевідкрийте сторінку після:

```bash
docker compose down
docker-compose up -d
```

Нотатка збережеться в іменованому томі `postgres_data`.
Звичайний `down` видаляє контейнери й мережу, але залишає томи.
`docker compose down --volumes` також **видаляє дані бази**.

Логи та зупинка:

```bash
docker compose logs --tail 100 web db nginx
docker compose down
```

За потреби створіть адміністратора:

```bash
docker compose exec web python manage.py createsuperuser
```

Адмінпанель: [http://localhost/admin/](http://localhost/admin/).

## Автоматична перевірка

[GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/workflows/docker.yml)
збирає образ і запускає три сервіси на Ubuntu, виконує тести Django та HTTP-перевірку.
Окремо перевіряє, що запис у PostgreSQL зберігся після `down` і повторного `up`.

## Здача

- Посилання: https://github.com/dezzlly/linux-administration-homework/tree/lesson-4
- Архів робочих файлів: `ДЗ4_Осипенко.zip` (без `.git`, `.env`, кешів і даних БД).
- Додайте посилання та ZIP у LMS і відправте на перевірку.

Попереднє ДЗ доступне у [гілці lesson-3](https://github.com/dezzlly/linux-administration-homework/tree/lesson-3).
Скрипт `install_dev_tools.sh` збережено з попереднього завдання; для запуску цього
проєкту за наявності Docker його виконувати не потрібно.

## Документація

- [Django: PostgreSQL](https://docs.djangoproject.com/en/5.2/ref/databases/#postgresql-notes)
- [Docker Compose: порядок запуску та healthcheck](https://docs.docker.com/compose/how-tos/startup-order/)
- [PostgreSQL: офіційний Docker-образ](https://hub.docker.com/_/postgres)
