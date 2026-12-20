output "endpoint" {
  value       = var.use_aurora ? aws_rds_cluster.this[0].endpoint : aws_db_instance.this[0].address
  description = "DNS для запису, без порту."
}
output "reader_endpoint" {
  value       = var.use_aurora ? aws_rds_cluster.this[0].reader_endpoint : null
  description = "Aurora reader DNS; без reader веде на writer."
}
output "port" {
  value       = local.port
  description = "Порт бази даних."
}
output "engine" {
  value       = local.aws_engine
  description = "Фактичний AWS engine."
}
output "engine_version" {
  value       = data.aws_rds_engine_version.selected.version
  description = "Версія, обрана AWS data source."
}
output "database_name" {
  value       = var.database_name
  description = "Початкова база."
}
output "security_group_id" {
  value       = aws_security_group.this.id
  description = "SG для бази даних."
}
output "subnet_group_name" {
  value       = aws_db_subnet_group.this.name
  description = "DB subnet group."
}
output "parameter_group_name" {
  value       = aws_db_parameter_group.this.name
  description = "Instance parameter group."
}
output "cluster_parameter_group_name" {
  value       = var.use_aurora ? aws_rds_cluster_parameter_group.this[0].name : null
  description = "Aurora cluster parameter group, інакше null."
}
output "db_instance_id" {
  value       = var.use_aurora ? null : aws_db_instance.this[0].identifier
  description = "RDS DBInstanceIdentifier для AWS API, інакше null."
}
output "cluster_id" {
  value       = var.use_aurora ? aws_rds_cluster.this[0].cluster_identifier : null
  description = "Aurora cluster ID, інакше null."
}
output "master_user_secret_arn" {
  value       = var.use_aurora ? aws_rds_cluster.this[0].master_user_secret[0].secret_arn : aws_db_instance.this[0].master_user_secret[0].secret_arn
  description = "ARN Secrets Manager; пароль не передається Terraform."
}
