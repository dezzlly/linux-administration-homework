terraform {
  required_version = "~> 1.14.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "lesson-5"
      ManagedBy = "Terraform"
      Owner     = "dezzlly"
    }
  }
}

data "aws_caller_identity" "current" {}

module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "dezzlly-lesson-5-tfstate-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
  table_name  = "lesson-5-terraform-locks"
}

module "vpc" {
  source             = "./modules/vpc"
  vpc_name           = "lesson-5-vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["${var.aws_region}a", "${var.aws_region}b", "${var.aws_region}c"]
}

module "ecr" {
  source             = "./modules/ecr"
  ecr_name           = "lesson-5-ecr"
  scan_on_push       = true
  allowed_account_id = data.aws_caller_identity.current.account_id
}
