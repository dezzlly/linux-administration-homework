resource "aws_rds_cluster" "this" {
  count                           = var.use_aurora ? 1 : 0
  cluster_identifier              = var.name
  engine                          = local.aws_engine
  engine_version                  = data.aws_rds_engine_version.selected.version
  database_name                   = var.database_name
  master_username                 = var.master_username
  manage_master_user_password     = true
  port                            = local.port
  storage_encrypted               = true
  kms_key_id                      = var.kms_key_id
  db_subnet_group_name            = aws_db_subnet_group.this.name
  vpc_security_group_ids          = [aws_security_group.this.id]
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.this[0].name
  backup_retention_period         = var.backup_retention_period
  preferred_backup_window         = var.backup_window
  preferred_maintenance_window    = var.maintenance_window
  deletion_protection             = var.deletion_protection
  skip_final_snapshot             = var.skip_final_snapshot
  final_snapshot_identifier       = var.final_snapshot_identifier
  copy_tags_to_snapshot           = true
  apply_immediately               = var.apply_immediately
  enabled_cloudwatch_logs_exports = local.cloudwatch_log_types
  tags                            = var.tags
  depends_on                      = [aws_cloudwatch_log_group.database]
}
# AWS makes the first cluster instance the initial writer. Failover may later change roles.
resource "aws_rds_cluster_instance" "writer" {
  count                      = var.use_aurora ? 1 : 0
  identifier                 = "${var.name}-writer"
  cluster_identifier         = aws_rds_cluster.this[0].id
  engine                     = aws_rds_cluster.this[0].engine
  engine_version             = aws_rds_cluster.this[0].engine_version
  instance_class             = local.instance_class
  db_subnet_group_name       = aws_db_subnet_group.this.name
  db_parameter_group_name    = aws_db_parameter_group.this.name
  availability_zone          = local.availability_zones[0]
  publicly_accessible        = false
  promotion_tier             = 0
  apply_immediately          = var.apply_immediately
  auto_minor_version_upgrade = true
  tags                       = var.tags
}
resource "aws_rds_cluster_instance" "reader" {
  count                      = var.use_aurora && var.multi_az ? 1 : 0
  identifier                 = "${var.name}-reader"
  cluster_identifier         = aws_rds_cluster.this[0].id
  engine                     = aws_rds_cluster.this[0].engine
  engine_version             = aws_rds_cluster.this[0].engine_version
  instance_class             = local.instance_class
  db_subnet_group_name       = aws_db_subnet_group.this.name
  db_parameter_group_name    = aws_db_parameter_group.this.name
  availability_zone          = local.availability_zones[1]
  publicly_accessible        = false
  promotion_tier             = 1
  apply_immediately          = var.apply_immediately
  auto_minor_version_upgrade = true
  tags                       = var.tags
  depends_on                 = [aws_rds_cluster_instance.writer]
}
