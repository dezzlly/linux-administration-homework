terraform {
  required_version = "~> 1.14.0"
  required_providers {
    aws        = { source = "hashicorp/aws", version = "~> 6.0" }
    helm       = { source = "hashicorp/helm", version = "~> 2.17.0" }
    kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.38.0" }
  }
  backend "s3" {}
}
provider "aws" {
  region = var.aws_region
}
data "aws_eks_cluster" "this" {
  name = var.cluster_name
}
data "aws_ecr_repository" "this" {
  name = "${var.cluster_name}-django"
}
provider "kubernetes" {
  host                   = data.aws_eks_cluster.this.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)
  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", var.cluster_name, "--region", var.aws_region]
  }
}
provider "helm" {
  kubernetes {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)
    exec {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", var.cluster_name, "--region", var.aws_region]
    }
  }
}
resource "kubernetes_storage_class_v1" "gp3" {
  metadata { name = "gp3" }
  storage_provisioner    = "ebs.csi.aws.com"
  reclaim_policy         = "Delete"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true
  parameters             = { type = "gp3", encrypted = "true" }
}
module "jenkins" {
  source             = "../modules/jenkins"
  ecr_repository_url = data.aws_ecr_repository.this.repository_url
  gitops_repo_url    = var.gitops_repo_url
  source_repo_url    = var.source_repo_url
  aws_region         = var.aws_region
  depends_on         = [kubernetes_storage_class_v1.gp3]
}
module "argo_cd" {
  source             = "../modules/argo_cd"
  gitops_repo_url    = var.gitops_repo_url
  database_host      = var.database_host
  ecr_repository_url = data.aws_ecr_repository.this.repository_url
  depends_on         = [module.monitoring]
}
module "monitoring" {
  source     = "../modules/monitoring"
  depends_on = [kubernetes_storage_class_v1.gp3]
}
output "jenkins_access" {
  value = module.jenkins.access
}
output "argocd_access" {
  value = module.argo_cd.access
}
output "monitoring_access" {
  value = module.monitoring.access
}
