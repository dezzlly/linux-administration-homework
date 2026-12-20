mock_provider "aws" {
  mock_resource "aws_rds_cluster" {
    defaults = {
      master_user_secret = [{ secret_arn = "arn:aws:secretsmanager:us-west-2:123456789012:secret:aurora", secret_status = "active", kms_key_id = "test" }]
    }
  }
  mock_resource "aws_db_instance" {
    defaults = {
      master_user_secret = [{ secret_arn = "arn:aws:secretsmanager:us-west-2:123456789012:secret:test", secret_status = "active", kms_key_id = "test" }]
    }
  }
  mock_resource "aws_vpc" {
    defaults = { id = "vpc-0123456789abcdef0" }
  }
  mock_data "aws_rds_engine_version" {
    defaults = { version = "17.7", parameter_group_family = "postgres17" }
  }
  mock_data "aws_subnet" {
    defaults = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-west-2a" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/mock-role" }
  }
  mock_resource "aws_ecr_repository" {
    defaults = { arn = "arn:aws:ecr:us-west-2:123456789012:repository/mock" }
  }
  mock_data "aws_eks_addon_version" {
    defaults = { version = "v1.0.0-eksbuild.1" }
  }
  mock_resource "aws_eks_cluster" {
    defaults = {
      identity = [{ oidc = [{ issuer = "https://oidc.eks.us-west-2.amazonaws.com/id/TEST" }] }]
    }
  }
}
override_data {
  target = module.rds.data.aws_subnet.selected[1]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-west-2b" }
}
override_data {
  target = module.rds.data.aws_subnet.selected[2]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-west-2c" }
}
variables {
  public_access_cidrs = ["203.0.113.10/32"]
}
run "secure_infrastructure" {
  command = apply
  assert {
    condition     = module.eks.jenkins_agent_role_arn != ""
    error_message = "The default configuration must provision a Jenkins identity."
  }
  assert {
    condition     = length(module.vpc.private_subnet_ids) == 3 && length(module.vpc.public_subnet_ids) == 3
    error_message = "The cluster needs private nodes and separately routed public subnets."
  }
  assert {
    condition     = module.rds.engine == "postgres" && module.rds.database_name == "djangoappdb" && module.rds.port == 5432
    error_message = "The Django application must use the PostgreSQL RDS module."
  }
}
run "training_roles" {
  command = apply
  variables {
    existing_cluster_role_arn = "arn:aws:iam::123456789012:role/preprovisioned-cluster"
    existing_node_role_arn    = "arn:aws:iam::123456789012:role/preprovisioned-node"
    existing_ebs_role_arn     = "arn:aws:iam::123456789012:role/preprovisioned-ebs"
    ecr_token_auth            = true
  }
  assert {
    condition     = module.eks.jenkins_agent_role_arn == ""
    error_message = "Token fallback must not create a Jenkins IAM role."
  }
}
run "reject_unrestricted_api" {
  command = plan
  variables {
    public_access_cidrs = ["0.0.0.0/0"]
  }
  expect_failures = [var.public_access_cidrs]
}
run "aurora_option" {
  command = apply
  variables {
    use_aurora = true
  }
  assert {
    condition     = module.rds.engine == "aurora-postgresql" && module.rds.reader_endpoint != null
    error_message = "Aurora must select PostgreSQL and expose a reader endpoint."
  }
}
run "reject_single_node" {
  command = plan
  variables {
    node_count = 1
  }
  expect_failures = [var.node_count]
}
