output "endpoint" {
  value       = module.rds.endpoint
  description = "DNS для запису, без порту."
}
output "reader_endpoint" {
  value       = module.rds.reader_endpoint
  description = "Aurora reader DNS; без reader веде на writer."
}
output "port" {
  value       = module.rds.port
  description = "Порт бази даних."
}
output "engine" {
  value       = module.rds.engine
  description = "Фактичний AWS engine."
}
output "engine_version" {
  value       = module.rds.engine_version
  description = "Версія, обрана AWS data source."
}
output "database_name" {
  value       = module.rds.database_name
  description = "Початкова база."
}
output "security_group_id" {
  value       = module.rds.security_group_id
  description = "SG для бази даних."
}
output "subnet_group_name" {
  value       = module.rds.subnet_group_name
  description = "DB subnet group."
}
output "parameter_group_name" {
  value       = module.rds.parameter_group_name
  description = "Instance parameter group."
}
output "cluster_parameter_group_name" {
  value       = module.rds.cluster_parameter_group_name
  description = "Aurora cluster parameter group, інакше null."
}
output "db_instance_id" {
  value       = module.rds.db_instance_id
  description = "RDS DBInstanceIdentifier для AWS API, інакше null."
}
output "cluster_id" {
  value       = module.rds.cluster_id
  description = "Aurora cluster ID, інакше null."
}
output "master_user_secret_arn" {
  value       = module.rds.master_user_secret_arn
  description = "ARN Secrets Manager; пароль не передається Terraform."
}
output "vpc_id" { value = module.vpc.vpc_id }
