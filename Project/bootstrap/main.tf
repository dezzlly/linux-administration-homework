terraform {
  required_version = "~> 1.14.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}
variable "aws_region" {
  type    = string
  default = "us-west-2"
}
provider "aws" {
  region = var.aws_region
  default_tags {
    tags = { Project = "final-project-bootstrap", ManagedBy = "Terraform" }
  }
}
data "aws_caller_identity" "current" {}
module "s3_backend" {
  source      = "../modules/s3-backend"
  bucket_name = "dezzlly-final-project-state-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
  table_name  = "final-project-terraform-locks"
}
output "backend_config" {
  value = <<-EOT
    bucket         = "${module.s3_backend.bucket_name}"
    key            = "final-project/infrastructure.tfstate"
    region         = "${var.aws_region}"
    dynamodb_table = "${module.s3_backend.dynamodb_table_name}"
    encrypt        = true
  EOT
}
