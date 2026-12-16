variable "aws_region" {
  type    = string
  default = "us-west-2"
}

variable "existing_vpc_name" {
  description = "Name tag of the existing lesson-5 VPC; this stack never creates a second VPC."
  type        = string
  default     = "lesson-5-vpc"
}

variable "cluster_name" {
  type    = string
  default = "lesson-7"
}

variable "kubernetes_version" {
  type    = string
  default = "1.35"
}

variable "public_access_cidrs" {
  description = "Trusted client IPv4 CIDRs for kubectl (for example your public IP/32)."
  type        = list(string)
  validation {
    condition     = length(var.public_access_cidrs) > 0 && alltrue([for cidr in var.public_access_cidrs : can(cidrnetmask(cidr)) && cidr != "0.0.0.0/0"])
    error_message = "Provide at least one trusted IPv4 CIDR; do not expose the API to 0.0.0.0/0."
  }
}

variable "instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}
variable "existing_cluster_role_arn" {
  description = "Optional pre-provisioned role trusted by eks.amazonaws.com; Terraform does not modify it."
  type        = string
  default     = null
}
variable "existing_node_role_arn" {
  description = "Optional pre-provisioned EC2 node role with worker, CNI and ECR pull permissions."
  type        = string
  default     = null
}
