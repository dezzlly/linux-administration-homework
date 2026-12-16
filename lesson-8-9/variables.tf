variable "aws_region" {
  type    = string
  default = "us-west-2"
}
variable "cluster_name" {
  type    = string
  default = "lesson-8-9"
}
variable "kubernetes_version" {
  type    = string
  default = "1.35"
}
variable "public_access_cidrs" {
  type = list(string)
  validation {
    condition = length(var.public_access_cidrs) > 0 && alltrue([
      for cidr in var.public_access_cidrs : can(cidrnetmask(cidr)) && cidr != "0.0.0.0/0"
    ])
    error_message = "Provide trusted IPv4 CIDRs, such as your public IP/32."
  }
}
variable "instance_types" {
  type    = list(string)
  default = ["t3.large"]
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
