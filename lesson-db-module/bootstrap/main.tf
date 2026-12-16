terraform {
  required_version = ">= 1.9.0, < 2.0.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.42" }
  }
}
provider "aws" { region = var.aws_region }
variable "aws_region" { default = "us-west-2" }
variable "bucket_name" { type = string }
variable "dynamodb_table_name" { default = "lesson-db-module-locks" }
module "backend" {
  source      = "../modules/s3-backend"
  bucket_name = var.bucket_name
  table_name  = var.dynamodb_table_name
}
output "bucket_name" { value = module.backend.bucket_name }
