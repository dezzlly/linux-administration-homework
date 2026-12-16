terraform {
  required_version = "~> 1.14.0"
  required_providers {
    helm = { source = "hashicorp/helm", version = "~> 2.17.0" }
  }
}
variable "kubeconfig_path" {
  type = string
}
variable "ecr_repository_url" {
  type = string
}
provider "helm" {
  kubernetes {
    config_path = var.kubeconfig_path
  }
}
module "jenkins" {
  source              = "../modules/jenkins"
  agent_role_arn      = ""
  ecr_repository_url  = var.ecr_repository_url
  gitops_repo_url     = "https://github.com/dezzlly/lesson-8-9-gitops.git"
  source_repo_url     = "https://github.com/dezzlly/linux-administration-homework.git"
  aws_region          = "us-west-2"
  persistence_enabled = false
}
module "argo_cd" {
  source          = "../modules/argo_cd"
  gitops_repo_url = "https://github.com/dezzlly/lesson-8-9-gitops.git"
}
