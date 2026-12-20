output "cluster_name" {
  value = aws_eks_cluster.this.name
}
output "cluster_endpoint" {
  value = aws_eks_cluster.this.endpoint
}
output "node_security_group_id" {
  value = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}
output "jenkins_agent_role_arn" {
  value = var.ecr_token_auth ? "" : aws_iam_role.jenkins_agent[0].arn
}
