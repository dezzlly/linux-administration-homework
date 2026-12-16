terraform {
  required_version = "~> 1.14.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
variable "aws_region" {
  type    = string
  default = "us-west-2"
}
variable "restore_network" {
  description = "Only true if lesson-5 VPC was previously destroyed. Never enable for an existing VPC."
  type        = bool
  default     = false
}
provider "aws" {
  region = var.aws_region
  default_tags {
    tags = { Project = "lesson-7-bootstrap", ManagedBy = "Terraform", Owner = "dezzlly" }
  }
}
data "aws_caller_identity" "current" {}
module "s3_backend" {
  source      = "../modules/s3-backend"
  bucket_name = "dezzlly-lesson-7-tfstate-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
  table_name  = "lesson-7-terraform-locks"
}
# Reuse exactly the previous homework's network module if that stand was removed.
module "network" {
  count              = var.restore_network ? 1 : 0
  source             = "../../lesson-5/modules/vpc"
  vpc_name           = "lesson-5-vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["${var.aws_region}a", "${var.aws_region}b", "${var.aws_region}c"]
}
output "backend_config" {
  value = <<-EOT
    bucket         = "${module.s3_backend.bucket_name}"
    key            = "lesson-7/terraform.tfstate"
    region         = "${var.aws_region}"
    dynamodb_table = "${module.s3_backend.dynamodb_table_name}"
    encrypt        = true
  EOT
}
