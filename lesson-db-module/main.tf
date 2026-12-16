module "vpc" {
  source = "./modules/vpc"
  name   = var.name
  cidr   = var.vpc_cidr
}

module "rds" {
  source                     = "./modules/rds"
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  name                       = var.name
  use_aurora                 = var.use_aurora
  engine                     = var.engine
  engine_version             = var.engine_version
  instance_class             = var.instance_class
  multi_az                   = var.multi_az
  database_name              = var.database_name
  master_username            = var.master_username
  allocated_storage          = var.allocated_storage
  max_allocated_storage      = var.max_allocated_storage
  backup_retention_period    = var.backup_retention_period
  backup_window              = var.backup_window
  maintenance_window         = var.maintenance_window
  deletion_protection        = var.deletion_protection
  skip_final_snapshot        = var.skip_final_snapshot
  final_snapshot_identifier  = var.final_snapshot_identifier
  apply_immediately          = var.apply_immediately
  kms_key_id                 = var.kms_key_id
  allowed_cidr_blocks        = var.allowed_cidr_blocks
  allowed_security_group_ids = var.allowed_security_group_ids
  parameters                 = var.parameters
  cluster_parameters         = var.cluster_parameters
  tags                       = var.tags
}
