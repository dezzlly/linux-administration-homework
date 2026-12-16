resource "aws_db_instance" "this" {
  count                           = var.use_aurora ? 0 : 1
  identifier                      = var.name
  engine                          = local.aws_engine
  engine_version                  = data.aws_rds_engine_version.selected.version
  instance_class                  = local.instance_class
  db_name                         = var.database_name
  username                        = var.master_username
  manage_master_user_password     = true
  port                            = local.port
  allocated_storage               = var.allocated_storage
  max_allocated_storage           = var.max_allocated_storage
  storage_type                    = "gp3"
  storage_encrypted               = true
  kms_key_id                      = var.kms_key_id
  multi_az                        = var.multi_az
  publicly_accessible             = false
  db_subnet_group_name            = aws_db_subnet_group.this.name
  vpc_security_group_ids          = [aws_security_group.this.id]
  parameter_group_name            = aws_db_parameter_group.this.name
  backup_retention_period         = var.backup_retention_period
  backup_window                   = var.backup_window
  maintenance_window              = var.maintenance_window
  deletion_protection             = var.deletion_protection
  skip_final_snapshot             = var.skip_final_snapshot
  final_snapshot_identifier       = var.final_snapshot_identifier
  copy_tags_to_snapshot           = true
  apply_immediately               = var.apply_immediately
  auto_minor_version_upgrade      = true
  allow_major_version_upgrade     = false
  enabled_cloudwatch_logs_exports = var.engine == "postgres" ? ["postgresql", "upgrade"] : ["error", "slowquery"]
  tags                            = var.tags
}
