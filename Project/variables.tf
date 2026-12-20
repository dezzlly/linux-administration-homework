variable "aws_region" {
  type    = string
  default = "us-west-2"
}
variable "cluster_name" {
  type    = string
  default = "final-project"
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

variable "node_count" {
  type    = number
  default = 3
  validation {
    condition     = var.node_count >= 2 && var.node_count <= 6 && floor(var.node_count) == var.node_count
    error_message = "Use 2 to 6 worker nodes."
  }
}
variable "use_aurora" {
  type    = bool
  default = false
}
variable "db_engine_version" {
  type    = string
  default = null
}
variable "db_instance_class" {
  type    = string
  default = null
}
variable "db_multi_az" {
  type    = bool
  default = false
}
variable "db_deletion_protection" {
  type    = bool
  default = false
}
variable "db_skip_final_snapshot" {
  description = "Disposable training database only; set false to retain a final snapshot."
  type        = bool
  default     = true
}
variable "db_final_snapshot_identifier" {
  type    = string
  default = null
}
