terraform {
  required_version = "~> 1.14.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}
provider "aws" {
  region = var.aws_region
  default_tags {
    tags = { Project = "lesson-8-9", ManagedBy = "Terraform", Owner = "dezzlly" }
  }
}
module "vpc" {
  source             = "./modules/vpc"
  vpc_name           = "${var.cluster_name}-vpc"
  vpc_cidr_block     = "10.89.0.0/16"
  public_subnets     = ["10.89.1.0/24", "10.89.2.0/24", "10.89.3.0/24"]
  private_subnets    = ["10.89.4.0/24", "10.89.5.0/24", "10.89.6.0/24"]
  availability_zones = ["${var.aws_region}a", "${var.aws_region}b", "${var.aws_region}c"]
}
resource "aws_ec2_tag" "public_elb" {
  for_each    = { for i, id in module.vpc.public_subnet_ids : tostring(i) => id }
  resource_id = each.value
  key         = "kubernetes.io/role/elb"
  value       = "1"
}
resource "aws_ec2_tag" "private_elb" {
  for_each    = { for i, id in module.vpc.private_subnet_ids : tostring(i) => id }
  resource_id = each.value
  key         = "kubernetes.io/role/internal-elb"
  value       = "1"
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
}
