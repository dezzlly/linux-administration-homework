mock_provider "aws" {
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
