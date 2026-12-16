locals {
  instance_class     = coalesce(var.instance_class, var.use_aurora ? "db.t4g.medium" : "db.t4g.micro")
  aws_engine         = var.use_aurora ? (var.engine == "postgres" ? "aurora-postgresql" : "aurora-mysql") : var.engine
  port               = var.engine == "postgres" ? 5432 : 3306
  availability_zones = sort(distinct(data.aws_subnet.selected[*].availability_zone))
  base_parameters = var.engine == "postgres" ? {
    max_connections = { value = "150", apply_method = "pending-reboot" }
    log_statement   = { value = "ddl", apply_method = "immediate" }
    work_mem        = { value = "4096", apply_method = "immediate" }
    } : {
    max_connections = { value = "150", apply_method = "pending-reboot" }
    slow_query_log  = { value = "1", apply_method = "immediate" }
  }
  parameters = merge(local.base_parameters, var.parameters)
}
data "aws_rds_engine_version" "selected" {
  engine  = local.aws_engine
  version = var.engine_version
}
data "aws_subnet" "selected" {
  count = length(var.subnet_ids)
  id    = var.subnet_ids[count.index]
}
resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-db"
  subnet_ids = var.subnet_ids
  tags       = merge(var.tags, { Name = "${var.name}-db" })
  lifecycle {
    precondition {
      condition     = length(local.availability_zones) >= 2 && alltrue([for s in data.aws_subnet.selected : s.vpc_id == var.vpc_id])
      error_message = "Підмережі мають належати vpc_id та охоплювати щонайменше дві AZ."
    }
  }
}
resource "aws_security_group" "this" {
  name_prefix = "${var.name}-db-"
  description = "Private database clients only"
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.name}-db" })
  lifecycle { create_before_destroy = true }
}
resource "aws_vpc_security_group_ingress_rule" "cidr" {
  for_each          = toset(var.allowed_cidr_blocks)
  security_group_id = aws_security_group.this.id
  cidr_ipv4         = each.value
  from_port         = local.port
  to_port           = local.port
  ip_protocol       = "tcp"
  description       = "Database client subnet"
}
resource "aws_vpc_security_group_ingress_rule" "client" {
  count                        = length(var.allowed_security_group_ids)
  security_group_id            = aws_security_group.this.id
  referenced_security_group_id = var.allowed_security_group_ids[count.index]
  from_port                    = local.port
  to_port                      = local.port
  ip_protocol                  = "tcp"
  description                  = "Application security group"
}
# Instance parameters for both RDS and Aurora; family always follows AWS engine/version.
resource "aws_db_parameter_group" "this" {
  name_prefix = "${var.name}-instance-"
  family      = data.aws_rds_engine_version.selected.parameter_group_family
  description = "${var.name} ${local.aws_engine} instance parameters"
  dynamic "parameter" {
    for_each = local.parameters
    content {
      name         = parameter.key
      value        = parameter.value.value
      apply_method = parameter.value.apply_method
    }
  }
  tags = var.tags
  lifecycle { create_before_destroy = true }
}
resource "aws_rds_cluster_parameter_group" "this" {
  count       = var.use_aurora ? 1 : 0
  name_prefix = "${var.name}-cluster-"
  family      = data.aws_rds_engine_version.selected.parameter_group_family
  description = "${var.name} cluster parameters"
  dynamic "parameter" {
    for_each = var.cluster_parameters
    content {
      name         = parameter.key
      value        = parameter.value.value
      apply_method = parameter.value.apply_method
    }
  }
  tags = var.tags
  lifecycle { create_before_destroy = true }
}
