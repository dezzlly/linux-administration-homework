variable "name" {
  type        = string
  description = "Префікс ресурсів, 1–40 символів: малі латинські літери, цифри, одиночні дефіси."
  default     = "osypenko-db"
  validation {
    condition     = can(regex("^[a-z]([a-z0-9]|-[a-z0-9]){0,39}$", var.name)) && length(var.name) <= 40
    error_message = "Invalid name; див. опис змінної в README."
  }
}

variable "use_aurora" {
  type        = bool
  description = "true — Aurora cluster; false — звичайна RDS instance."
  default     = false
}

variable "engine" {
  type        = string
  description = "Сімейство postgres або mysql. Aurora engine обирається автоматично."
  default     = "postgres"
  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "Invalid engine; див. опис змінної в README."
  }
}

variable "engine_version" {
  type        = string
  description = "Точна версія AWS; null — поточна default version у регіоні. Для відтворюваності задайте явно."
  default     = null
}

variable "instance_class" {
  type        = string
  description = "Клас RDS / кожного Aurora instance. Aurora зазвичай потребує db.t4g.medium або більше."
  default     = "db.t4g.micro"
  validation {
    condition     = startswith(var.instance_class, "db.")
    error_message = "Invalid instance_class; див. опис змінної в README."
  }
}

variable "multi_az" {
  type        = bool
  description = "RDS: синхронний standby. Aurora: додає reader у відмінній від writer AZ."
  default     = false
}

variable "database_name" {
  type        = string
  description = "Початкова база даних: 1–63 латинські літери/цифри, перший символ — літера."
  default     = "appdb"
  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9]{0,62}$", var.database_name))
    error_message = "Invalid database_name; див. опис змінної в README."
  }
}

variable "master_username" {
  type        = string
  description = "Ім’я адміністратора, 1–16 літер/цифр; не зарезервоване AWS/движком."
  default     = "dbadmin"
  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9]{0,15}$", var.master_username)) && !contains(["admin", "root", "postgres", "rdsadmin", "mysql"], lower(var.master_username))
    error_message = "Invalid master_username; див. опис змінної в README."
  }
}

variable "allocated_storage" {
  type        = number
  description = "Початковий обсяг gp3 у GiB, тільки RDS."
  default     = 20
  validation {
    condition     = var.allocated_storage >= 20 && floor(var.allocated_storage) == var.allocated_storage
    error_message = "Invalid allocated_storage; див. опис змінної в README."
  }
}

variable "max_allocated_storage" {
  type        = number
  description = "Межа RDS storage autoscaling, GiB; 0 вимикає autoscaling."
  default     = 100
  validation {
    condition     = var.max_allocated_storage == 0 || var.max_allocated_storage >= var.allocated_storage
    error_message = "Invalid max_allocated_storage; див. опис змінної в README."
  }
}

variable "backup_retention_period" {
  type        = number
  description = "Строк зберігання backup: RDS 0–35, Aurora 1–35 днів."
  default     = 7
  validation {
    condition     = floor(var.backup_retention_period) == var.backup_retention_period && var.backup_retention_period >= (var.use_aurora ? 1 : 0) && var.backup_retention_period <= 35
    error_message = "Invalid backup_retention_period; див. опис змінної в README."
  }
}

variable "backup_window" {
  type        = string
  description = "Щоденне UTC-вікно backup; не перетинається з maintenance."
  default     = "02:00-03:00"
}

variable "maintenance_window" {
  type        = string
  description = "Щотижневе UTC-вікно обслуговування."
  default     = "sun:04:00-sun:05:00"
}

variable "deletion_protection" {
  type        = bool
  description = "Захист від видалення. Перед destroy окремо застосуйте false."
  default     = true
}

variable "skip_final_snapshot" {
  type        = bool
  description = "false — зберегти фінальний snapshot при видаленні."
  default     = false
}

variable "final_snapshot_identifier" {
  type        = string
  description = "Унікальна назва snapshot, обов’язкова при skip_final_snapshot=false."
  default     = null
  validation {
    condition     = var.skip_final_snapshot || (var.final_snapshot_identifier != null && can(regex("^[a-z][a-z0-9-]{0,253}[a-z0-9]$", var.final_snapshot_identifier)))
    error_message = "Invalid final_snapshot_identifier; див. опис змінної в README."
  }
}

variable "apply_immediately" {
  type        = bool
  description = "Негайне застосування змін; може спричинити переривання."
  default     = false
}

variable "kms_key_id" {
  type        = string
  description = "KMS ARN/key для storage; null використовує AWS managed key."
  default     = null
}

variable "allowed_cidr_blocks" {
  type        = list(string)
  description = "IPv4 CIDR клієнтів; за замовчуванням доступ не відкрито."
  default     = []
  validation {
    condition     = alltrue([for cidr in var.allowed_cidr_blocks : can(cidrnetmask(cidr)) && cidr != "0.0.0.0/0"])
    error_message = "Invalid allowed_cidr_blocks; див. опис змінної в README."
  }
}

variable "allowed_security_group_ids" {
  type        = set(string)
  description = "Security Group ID застосунків у тій самій VPC."
  default     = []
}

variable "parameters" {
  type        = map(object({ value = string, apply_method = optional(string, "pending-reboot") }))
  description = "Перевизначення/додавання instance parameters; merge із базовими значеннями."
  default     = {}
  validation {
    condition     = alltrue([for p in values(var.parameters) : contains(["immediate", "pending-reboot"], p.apply_method)])
    error_message = "Invalid parameters; див. опис змінної в README."
  }
}

variable "cluster_parameters" {
  type        = map(object({ value = string, apply_method = optional(string, "pending-reboot") }))
  description = "Лише Aurora: cluster parameters для відповідного family."
  default     = {}
  validation {
    condition     = alltrue([for p in values(var.cluster_parameters) : contains(["immediate", "pending-reboot"], p.apply_method)])
    error_message = "Invalid cluster_parameters; див. опис змінної в README."
  }
}

variable "tags" {
  type        = map(string)
  description = "Додаткові теги ресурсів."
  default     = {}
}

variable "vpc_id" {
  type        = string
  description = "VPC для бази та Security Group."
}
variable "subnet_ids" {
  type        = list(string)
  description = "Щонайменше дві приватні підмережі з різних AZ у vpc_id."
  validation {
    condition     = length(distinct(var.subnet_ids)) >= 2
    error_message = "Потрібні щонайменше дві різні підмережі."
  }
}
