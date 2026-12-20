variable "aws_region" {
  type    = string
  default = "us-west-2"
}
variable "cluster_name" {
  type    = string
  default = "final-project"
}
variable "source_repo_url" {
  type    = string
  default = "https://github.com/dezzlly/linux-administration-homework.git"
}
variable "gitops_repo_url" {
  type    = string
  default = "https://github.com/dezzlly/linux-administration-homework.git"
}

variable "ecr_token_auth" {
  type    = bool
  default = false
}
variable "database_host" {
  type = string
}
