output "cluster_name" {
  value = aws_eks_cluster.this.name
}
output "cluster_endpoint" {
  value = aws_eks_cluster.this.endpoint
}
output "jenkins_agent_role_arn" {
  value = var.ecr_token_auth ? "" : aws_iam_role.jenkins_agent[0].arn
}
