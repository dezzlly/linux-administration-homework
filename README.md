# Фінальний проєкт DevOps на AWS — Осипенко

Проєкт: **[Project/README.md](Project/README.md)**.

Terraform об'єднує VPC, EKS, ECR, RDS/Aurora PostgreSQL, Jenkins, Argo CD,
Prometheus та Grafana. Jenkins тестує і збирає Django, публікує образ у ECR
та оновлює GitOps-гілку; Argo CD доставляє його до EKS. HPA масштабує застосунок.

- Гілка здачі: [final-project](https://github.com/dezzlly/linux-administration-homework/tree/final-project).
- GitOps: [final-gitops](https://github.com/dezzlly/linux-administration-homework/tree/final-gitops).
- [Запуск, перевірка, демонстрація та очищення](Project/README.md).
- [Фактичний статус перевірок](Project/VERIFICATION.md).
- [GitHub Actions](https://github.com/dezzlly/linux-administration-homework/actions/workflows/final.yml).
- Архів для LMS: `final_DevOps_Осипенко.zip`.

Назва гілки записана через дефіс: Git не підтримує пробіли в `final project`.

Попередні ДЗ збережені в каталогах `lesson-5`, `lesson-7`, `lesson-8-9`,
`lesson-db-module` і відповідних гілках. Код фінального застосунку самодостатній
у `Project/Django`; файли попередніх робіт для його запуску не потрібні.

Поточний фінальний стенд AWS ще не розгорнуто: потрібна чинна авторизація AWS.
Локальні перевірки й результати попередніх ДЗ описані окремо у звіті перевірок.
