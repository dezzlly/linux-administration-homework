terraform {
  required_version = "~> 1.14.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}
provider "aws" {
  region = var.aws_region
  default_tags {
    tags = { Project = "final-project", ManagedBy = "Terraform", Owner = "dezzlly" }
  }
}
module "vpc" {
  source             = "./modules/vpc"
  vpc_name           = "${var.cluster_name}-vpc"
  vpc_cidr_block     = "10.90.0.0/16"
  public_subnets     = ["10.90.1.0/24", "10.90.2.0/24", "10.90.3.0/24"]
  private_subnets    = ["10.90.4.0/24", "10.90.5.0/24", "10.90.6.0/24"]
  availability_zones = ["${var.aws_region}a", "${var.aws_region}b", "${var.aws_region}c"]
}
module "ecr" {
  source = "./modules/ecr"
  name   = "${var.cluster_name}-django"
}
module "eks" {
  source                    = "./modules/eks"
  cluster_name              = var.cluster_name
  kubernetes_version        = var.kubernetes_version
  vpc_id                    = module.vpc.vpc_id
  private_subnet_ids        = module.vpc.private_subnet_ids
  public_access_cidrs       = var.public_access_cidrs
  instance_types            = var.instance_types
  existing_cluster_role_arn = var.existing_cluster_role_arn
  existing_node_role_arn    = var.existing_node_role_arn
  ecr_repository_arn        = module.ecr.repository_arn
  existing_ebs_role_arn     = var.existing_ebs_role_arn
  ecr_token_auth            = var.ecr_token_auth
  node_count                = var.node_count
}

module "rds" {
  source                     = "./modules/rds"
  name                       = "${var.cluster_name}-db"
  engine                     = "postgres"
  use_aurora                 = var.use_aurora
  engine_version             = var.db_engine_version
  instance_class             = var.db_instance_class
  database_name              = "djangoappdb"
  master_username            = "dbadmin"
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  allowed_security_group_ids = [module.eks.node_security_group_id]
  multi_az                   = var.db_multi_az
  deletion_protection        = var.db_deletion_protection
  skip_final_snapshot        = var.db_skip_final_snapshot
  final_snapshot_identifier  = var.db_final_snapshot_identifier
  tags                       = { Project = var.cluster_name }
}
