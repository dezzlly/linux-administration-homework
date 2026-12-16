# Перевірка ДЗ7

Дата перевірки: **16 грудня 2026**, часовий пояс Asia/Tbilisi.

## Локальні перевірки

| Перевірка | Результат |
| --- | --- |
| Terraform 1.14.9 / AWS provider 6.75.0: fmt, validate | Успішно |
| Bootstrap: init та validate | Успішно |
| Terraform mock-тести | `Success! 5 passed, 0 failed.` |
| Helm 3.17.3: lint та семантичні перевірки | Успішно: селектори, envFrom, рядкові env, HPA 2–6/70%, Ingress TLS, PVC |
| Docker build linux/amd64 | Успішно |
| Django з PostgreSQL через Docker Compose | Усі 6 тестів пройшли |
| HTTP smoke test через Nginx у Compose | Health, CSRF, запис нотатки та CSS — PASS |
| Helm install у kind v0.27.0 / Kubernetes v1.32.2 | Дві web-репліки `2/2 Running`, PostgreSQL `1/1 Running` |
| HTTP smoke test у kind через Service / port-forward | Health, CSRF, запис нотатки та CSS — PASS |
| Очищення локального стенда | kind `lesson7-check` та Compose `homework7-check` з їхніми томами видалено |
| [GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/runs/49791790501) | Успішно |

Локальна перевірка kind використовувала `service.type=NodePort`; публічний
AWS LoadBalancer і метрики HPA перевіряються окремо в EKS.

## AWS

**Реальне розгортання і функціональні перевірки в AWS виконані успішно.**
Регіон `us-west-2`, Kubernetes **1.35**, два managed nodes Amazon Linux 2023.
Час запуску з очищенням: **15:53–16:35 Asia/Tbilisi** (11:53–12:35 UTC).
Код запуску: [`7838c04`](https://github.com/dezzlly/linux-administration-homework/commit/7838c043de11cb3f43064e4a04d2e1509a17860b).
Наступний commit додає документацію та докази запуску.

| Перевірка | Фактичний результат |
| --- | --- |
| Відновлення мережі ДЗ5 | Той самий модуль, CIDR та AZ; EKS використав уже наявну на момент його створення VPC |
| Backend | Окремий S3 remote state з шифруванням та DynamoDB locking |
| EKS | `ACTIVE`, API доступний через kubectl |
| Nodes | 2 × `Ready`, приватні адреси `10.0.5.55` і `10.0.6.54`, без ExternalIP |
| Add-ons | CoreDNS, VPC CNI, kube-proxy та Metrics Server — `ACTIVE` |
| ECR | Образ `lesson-7-django:7838c043de11` завантажений, digest зафіксований у JSON |
| Helm | Release `notes`, дві web-репліки, Nginx та PostgreSQL працюють |
| ConfigMap | Шість змінних підключено до Django через envFrom; пароль і ключ у Secret |
| LoadBalancer | `internet-facing`, у тій самій VPC; публічний DNS резолвиться у public IP |
| HTTP із CloudShell та локального комп'ютера | Nginx → Django → PostgreSQL: health, CSRF, збереження нотатки та CSS — PASS |
| HPA під CPU-навантаженням | Автоматичне збільшення **2 → 6**; всі шість web-подів `2/2 Running` |
| HPA після навантаження | Автоматичне зменшення **6 → 3 → 2**; межі 2–6, CPU target 70% |
| Після HPA | `/health/` повертає HTTP 200 / PostgreSQL ok |
| Повторний Terraform plan | Exit code 0, `No changes` |

Перший apply виявив заборону `iam:CreateRole` у навчального користувача.
Використано готові `focc-eks-cluster-role` і `focc-eks-managed-node-role` через
параметри модуля; їхні trust policies та прикріплені permissions перевірено.
Жодних змін спільних IAM-ролей або прав користувача не виконувалося.

Навантаження створювалося на 210 секунд окремим Python-процесом у двох
початкових Django-контейнерах. Metrics Server вимірював реальний CPU цих
контейнерів; кількість реплік змінював HPA controller. Це не ручний `kubectl scale`.

Під час перевірки Service мав DNS
`a04050ade69104fecb7fb70175de1988-1269329294.us-west-2.elb.amazonaws.com`.
Після очищення цей URL не є робочим посиланням.

## Очищення AWS

**Усі 45 керованих ресурсів видалено після перевірки:** 19 ресурсів EKS/ECR/тегів
та 26 ресурсів bootstrap (відновлена мережа ДЗ5 і backend).
Спочатку видалено Helm Service та перевірено зникнення LoadBalancer, потім
основний стек і лише після нього bootstrap. Обидва стейти після destroy порожні.

Окремі запити до AWS API підтвердили видалення EKS, ECR, VPC, S3 і DynamoDB,
відсутність активного NAT Gateway та звільнення Elastic IP. Спільні IAM-ролі
й інші ресурси навчального account не змінювалися.

## Докази

- [Результати AWS API, outputs, image digest та очищення](evidence/aws-verification.json).
- [Витяги справжніх виводів Terraform і перевірок](evidence/terraform-run-summary.txt).
- [Часові спостереження HPA та CPU-метрики](evidence/hpa-observations.json).
- [EKS: початкові дві репліки, LoadBalancer та HPA](evidence/eks-baseline.png).
- [EKS: шість готових web-реплік під навантаженням](evidence/eks-hpa-six.png).
- [HPA: повернення до двох реплік](evidence/eks-hpa-down.png).

Скриншоти CloudShell зроблено під час реального запуску. CloudShell працював
у `us-east-1`, а AWS CLI / Terraform створювали ресурси у `us-west-2`.
Стейти, плани, секрети, ключі й токени не включаються до Git або ZIP.
Ingress/TLS-бонус без власного домену не розгортався; його шаблон перевірено локально.
