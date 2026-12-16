output "vpc_id" {
  value = data.aws_vpc.existing.id
}
output "private_subnet_ids" {
  value = sort(data.aws_subnets.private.ids)
  precondition {
    condition     = length(data.aws_subnets.private.ids) >= 2
    error_message = "Restore lesson-5 first: EKS needs private subnets in at least two AZs."
  }
}
