# Домашнє завдання №3 — Linux адміністрування

Гілка для здачі: [`lesson-3`](https://github.com/dezzlly/linux-administration-homework/tree/lesson-3).

`install_dev_tools.sh` автоматично встановлює Docker Engine, Docker Compose,
Python 3.9+ та Django через pip. Перед установленням скрипт перевіряє наявність
інструментів, а наприкінці виводить їхні версії та перевіряє доступність Docker daemon.

## Запуск

Потрібні Ubuntu / Debian, доступ до інтернету та користувач із правами sudo
(або root). Рекомендовано Ubuntu 22.04 / 24.04 або Debian 12 / 13.
Для старіших систем стандартний Python у репозиторіях має бути не нижче 3.9.

```bash
git clone --branch lesson-3 https://github.com/dezzlly/linux-administration-homework.git
cd linux-administration-homework
chmod u+x install_dev_tools.sh
./install_dev_tools.sh
```

Запускайте скрипт від свого звичайного користувача: sudo запитується лише
для системних операцій. Від root запуск також підтримується; Django тоді буде
встановлено в домашній каталог root.

Docker і Compose встановлюються через офіційний APT-репозиторій Docker.
Наявний Docker не перевстановлюється. Якщо Docker встановлено пакетом `docker.io`,
відсутній Compose додається з репозиторію дистрибутива (`docker-compose-v2`
або `docker-compose`). Підтримуються команди `docker compose` і `docker-compose`.
Конфліктні пакети скрипт автоматично не видаляє.

Якщо Django вже доступний у `python3`, його встановлення пропускається.
Інакше використовується окреме віртуальне середовище `~/.venvs/dev-tools`.
Це дозволяє встановити Django через pip без зміни системних Python-пакетів.
pip обирає актуальну сумісну з установленим Python версію Django.

```bash
source ~/.venvs/dev-tools/bin/activate
python -m django --version
django-admin --version
```

За потреби шлях до середовища можна змінити:

```bash
DEV_TOOLS_VENV="$HOME/my-dev-tools" ./install_dev_tools.sh
```

## Перевірка

```bash
sudo docker version
sudo docker run --rm hello-world
docker compose version  # або docker-compose --version
python3 --version
~/.venvs/dev-tools/bin/python -m pip --version
~/.venvs/dev-tools/bin/python -m django --version
./install_dev_tools.sh  # повторний запуск пропускає встановлені інструменти
```

Якщо використовується наявний системний Django, перевіряйте його командою
`python3 -m django --version` замість шляху до віртуального середовища.
Скрипт не додає користувача до групи `docker`; для доступу до daemon використовуйте sudo.

GitHub Actions (`.github/workflows/verify.yml`) перевіряє синтаксис Bash,
ShellCheck, виконуваний біт, реальне встановлення у чистих Ubuntu 24.04 і Debian 12,
запуск контейнера `hello-world` та повторний запуск без змін списків APT/pip-пакетів.
Результати: [Actions](https://github.com/dezzlly/linux-administration-homework/actions).

## Джерела

- [Docker Engine: Ubuntu](https://docs.docker.com/engine/install/ubuntu/)
- [Docker Engine: Debian](https://docs.docker.com/engine/install/debian/)
- [Docker Compose plugin](https://docs.docker.com/compose/install/linux/)
- [Django: встановлення](https://docs.djangoproject.com/en/stable/intro/install/)

## Здача

До LMS потрібно прикріпити архів `ДЗ3_Осипенко.zip` і посилання на гілку `lesson-3`.
