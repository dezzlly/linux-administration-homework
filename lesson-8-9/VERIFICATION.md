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

Результати повторного автоматичного запуску та очищення буде додано після
завершення перевірки стенда.
