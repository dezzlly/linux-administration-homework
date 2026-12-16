output "cluster_name" {
  value = module.eks.cluster_name
}
output "ecr_repository_url" {
  value = module.ecr.repository_url
}
output "jenkins_agent_role_arn" {
  value = module.eks.jenkins_agent_role_arn
}
output "vpc_id" {
  value = module.vpc.vpc_id
}
