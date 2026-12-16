variable "ecr_name" {
  type = string
}

variable "scan_on_push" {
  type    = bool
  default = true
}

variable "allowed_account_id" {
  description = "AWS account allowed to pull and push images through IAM delegation."
  type        = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.allowed_account_id))
    error_message = "AWS account ID must contain exactly 12 digits."
  }
}
