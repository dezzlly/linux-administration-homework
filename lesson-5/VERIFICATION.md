# Результати перевірки ДЗ5

Дата: 16 грудня 2026 року.

| Перевірка | Результат |
| --- | --- |
| Terraform CLI | 1.14.9, Windows amd64; SHA256 архіву перевірено за офіційним SHA256SUMS |
| AWS provider | hashicorp/aws 6.75.0, підпис HashiCorp, версія зафіксована у `.terraform.lock.hcl` |
| `terraform init -backend=false` | Успішно |
| `terraform fmt -check -recursive` | Успішно |
| `terraform validate` | `Success! The configuration is valid.` |
| `terraform test` | `Success! 4 passed, 0 failed.` |
| Backend security | Пройдено: versioning, Block Public Access, AES256, HTTPS policy, DynamoDB LockID |
| Network routing | Пройдено: 3+3 підмережі, три AZ, приватні IP, IGW/NAT, асоціації маршрутів |
| ECR | Пройдено: scan on push, immutable tags, доступ поточного account |
| Root integration | Пройдено: планування кореневої конфігурації з mock provider |
| Реальний доступ AWS | `aws sts get-caller-identity`: `InvalidClientTokenId` для поточного default profile |
| Реальний `terraform apply` / remote state / `destroy` | **Не виконано**: потрібна чинна авторизація в навчальному AWS account |

Тести використовували Terraform `mock_provider`; AWS-ресурси не створювалися.
Успішні mock-тести не підтверджують реальне розгортання. Критерій завдання
«Terraform створює ресурси в AWS» залишиться непідтвердженим до успішного
bootstrap, міграції стейту в S3, повного apply і перевірки в AWS.

Інструкції реального запуску й повного очищення наведено в [README](README.md).
Не публікуйте стейти, плани та облікові дані; вони виключені через `.gitignore`.
