variable "cluster_name" {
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
