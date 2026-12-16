terraform {
  required_version = ">= 1.9.0, < 2.0.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.42" }
  }
}
provider "aws" {
  region = var.aws_region
  default_tags {
    tags = { Project = var.name, Homework = "lesson-db-module", ManagedBy = "Terraform" }
  }
}
