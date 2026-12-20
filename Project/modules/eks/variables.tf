variable "cluster_name" {
  type = string
}
variable "node_count" {
  type    = number
  default = 3
}
variable "ecr_repository_arn" {
  type = string
}
variable "kubernetes_version" {
  type = string
}
variable "vpc_id" {
  type = string
}
variable "private_subnet_ids" {
  type = list(string)
}
variable "public_access_cidrs" {
  type = list(string)
}
variable "instance_types" {
  type = list(string)
}
variable "existing_cluster_role_arn" {
  type    = string
  default = null
}
variable "existing_node_role_arn" {
  type    = string
  default = null
}

variable "existing_ebs_role_arn" {
  type    = string
  default = null
}
variable "ecr_token_auth" {
  description = "Training fallback only: skip Jenkins IAM creation and supply a 12-hour ECR token Secret."
  type        = bool
  default     = false
}
