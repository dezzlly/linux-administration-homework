variable "aws_region" {
  type    = string
  default = "us-west-2"
}
variable "cluster_name" {
  type    = string
  default = "lesson-8-9"
}
variable "source_repo_url" {
  type    = string
  default = "https://github.com/dezzlly/linux-administration-homework.git"
}
variable "gitops_repo_url" {
  type    = string
  default = "https://github.com/dezzlly/lesson-8-9-gitops.git"
}

variable "ecr_token_auth" {
  type    = bool
  default = false
}
