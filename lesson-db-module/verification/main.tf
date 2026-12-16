# Disposable integration fixture: four real databases. Destroy after verification.
terraform {
  required_version = ">= 1.9.0, < 2.0.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.42" }
  }
  backend "s3" {}
}
variable "aws_region" { default = "us-west-2" }
variable "name" { default = "osypenko-db-check" }
provider "aws" {
  region = var.aws_region
  default_tags { tags = { Project = var.name, Homework = "lesson-db-module" } }
}
module "vpc" {
  source = "../modules/vpc"
  name   = var.name
  cidr   = "10.61.0.0/16"
}

module "rds_postgres" {
  source                  = "../modules/rds"
  name                    = "${var.name}-rds-postgres"
  vpc_id                  = module.vpc.vpc_id
  subnet_ids              = module.vpc.private_subnet_ids
  engine                  = "postgres"
  use_aurora              = false
  instance_class          = "db.t4g.micro"
  deletion_protection     = false
  skip_final_snapshot     = true
  backup_retention_period = 0
  apply_immediately       = true
}
output "rds_postgres" { value = module.rds_postgres }

module "aurora_postgres" {
  source                  = "../modules/rds"
  name                    = "${var.name}-aurora-postgres"
  vpc_id                  = module.vpc.vpc_id
  subnet_ids              = module.vpc.private_subnet_ids
  engine                  = "postgres"
  use_aurora              = true
  instance_class          = "db.t4g.medium"
  deletion_protection     = false
  skip_final_snapshot     = true
  backup_retention_period = 0
  apply_immediately       = true
}
output "aurora_postgres" { value = module.aurora_postgres }

module "rds_mysql" {
  source                  = "../modules/rds"
  name                    = "${var.name}-rds-mysql"
  vpc_id                  = module.vpc.vpc_id
  subnet_ids              = module.vpc.private_subnet_ids
  engine                  = "mysql"
  use_aurora              = false
  instance_class          = "db.t4g.micro"
  deletion_protection     = false
  skip_final_snapshot     = true
  backup_retention_period = 1
  apply_immediately       = true
}
output "rds_mysql" { value = module.rds_mysql }

module "aurora_mysql" {
  source                  = "../modules/rds"
  name                    = "${var.name}-aurora-mysql"
  vpc_id                  = module.vpc.vpc_id
  subnet_ids              = module.vpc.private_subnet_ids
  engine                  = "mysql"
  use_aurora              = true
  instance_class          = "db.t4g.medium"
  deletion_protection     = false
  skip_final_snapshot     = true
  backup_retention_period = 1
  apply_immediately       = true
}
output "aurora_mysql" { value = module.aurora_mysql }

output "vpc_id" { value = module.vpc.vpc_id }
