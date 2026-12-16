variable "chart_version" {
  type    = string
  default = "5.15.12"
}
variable "agent_role_arn" {
  type = string
}
variable "ecr_repository_url" {
  type = string
}
variable "gitops_repo_url" {
  type = string
}
variable "source_repo_url" {
  type = string
}
variable "aws_region" {
  type = string
}
variable "persistence_enabled" {
  type    = bool
  default = true
}
