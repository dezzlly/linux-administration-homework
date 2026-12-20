output "cluster_name" {
  value = module.eks.cluster_name
}
output "aws_region" {
  value = var.aws_region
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
output "database" {
  value = {
    endpoint   = module.rds.endpoint
    port       = module.rds.port
    name       = module.rds.database_name
    secret_arn = module.rds.master_user_secret_arn
    engine     = module.rds.engine
  }
}
