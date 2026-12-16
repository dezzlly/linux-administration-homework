mock_provider "aws" {
  mock_data "aws_rds_engine_version" {
    defaults = {
      version                = "16.9"
      parameter_group_family = "postgres16"
    }
  }
}
override_data {
  target = data.aws_subnet.selected[0]
  values = { vpc_id = "vpc-test", availability_zone = "us-west-2a" }
}
override_data {
  target = data.aws_subnet.selected[1]
  values = { vpc_id = "vpc-test", availability_zone = "us-west-2b" }
}
variables {
  name                = "test-db"
  vpc_id              = "vpc-test"
  subnet_ids          = ["subnet-a", "subnet-b"]
  skip_final_snapshot = true
  allowed_cidr_blocks = ["10.60.10.0/24"]
}

run "rds_postgres" {
  command = plan
  module { source = "./modules/rds" }
  assert {
    condition     = length(aws_db_instance.this) == 1 && length(aws_rds_cluster.this) == 0 && length(aws_rds_cluster_instance.writer) == 0
    error_message = "RDS must create one instance and no Aurora resources."
  }
  assert {
    condition     = aws_db_instance.this[0].instance_class == "db.t4g.micro" && aws_db_instance.this[0].engine == "postgres" && aws_db_instance.this[0].port == 5432 && aws_db_instance.this[0].storage_encrypted && !aws_db_instance.this[0].publicly_accessible && aws_db_instance.this[0].manage_master_user_password
    error_message = "RDS must use encrypted private PostgreSQL and managed credentials."
  }
  assert {
    condition     = toset([for p in aws_db_parameter_group.this.parameter : p.name]) == toset(["max_connections", "log_statement", "work_mem"])
    error_message = "PostgreSQL defaults must contain all three required parameters."
  }
  assert {
    condition     = output.db_instance_id == var.name && output.cluster_id == null && output.reader_endpoint == null && aws_db_subnet_group.this.subnet_ids == toset(var.subnet_ids)
    error_message = "Mode-specific outputs and subnet group must follow RDS mode."
  }
}
run "rds_mysql_multi_az" {
  command = plan
  module { source = "./modules/rds" }
  variables {
    engine                     = "mysql"
    allowed_security_group_ids = ["sg-application"]
    multi_az                   = true
    instance_class             = "db.t4g.small"
  }
  override_data {
    target = data.aws_rds_engine_version.selected
    values = { version = "8.0.43", parameter_group_family = "mysql8.0" }
  }
  assert {
    condition     = aws_db_instance.this[0].engine == "mysql" && aws_db_instance.this[0].multi_az && aws_db_instance.this[0].instance_class == "db.t4g.small" && output.port == 3306 && aws_db_parameter_group.this.family == "mysql8.0"
    error_message = "MySQL engine, family, class, port and Multi-AZ must follow inputs."
  }
  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.client) == 1 && aws_vpc_security_group_ingress_rule.client[0].referenced_security_group_id == "sg-application" && aws_vpc_security_group_ingress_rule.client[0].from_port == 3306
    error_message = "Application SG must be allowed only on the selected engine port."
  }
  assert {
    condition     = !contains([for p in aws_db_parameter_group.this.parameter : p.name], "work_mem") && !contains([for p in aws_db_parameter_group.this.parameter : p.name], "log_statement")
    error_message = "PostgreSQL-only parameters must never reach MySQL."
  }
}
run "aurora_postgres_writer" {
  command = plan
  module { source = "./modules/rds" }
  variables {
    use_aurora         = true
    parameters         = { max_connections = { value = "250" } }
    cluster_parameters = { log_min_duration_statement = { value = "1000" } }
  }
  override_data {
    target = data.aws_rds_engine_version.selected
    values = { version = "16.9", parameter_group_family = "aurora-postgresql16" }
  }
  assert {
    condition     = length(aws_db_instance.this) == 0 && length(aws_rds_cluster.this) == 1 && length(aws_rds_cluster_instance.writer) == 1 && length(aws_rds_cluster_instance.reader) == 0 && aws_rds_cluster.this[0].engine == "aurora-postgresql" && aws_rds_cluster_instance.writer[0].instance_class == "db.t4g.medium"
    error_message = "Aurora must create a cluster and one initial writer, without RDS."
  }
  assert {
    condition     = aws_db_parameter_group.this.family == "aurora-postgresql16" && aws_rds_cluster_parameter_group.this[0].family == "aurora-postgresql16" && one([for p in aws_db_parameter_group.this.parameter : p.value if p.name == "max_connections"]) == "250" && length(aws_rds_cluster_parameter_group.this[0].parameter) == 1
    error_message = "Both groups must use Aurora family and accept parameter overrides."
  }
  assert {
    condition     = aws_rds_cluster.this[0].storage_encrypted && aws_rds_cluster.this[0].manage_master_user_password && !aws_rds_cluster_instance.writer[0].publicly_accessible && output.db_instance_id == null
    error_message = "Aurora must retain encryption, managed credentials and private networking."
  }
}
run "aurora_mysql_multi_az" {
  command = plan
  module { source = "./modules/rds" }
  variables {
    use_aurora     = true
    engine         = "mysql"
    multi_az       = true
    instance_class = "db.t4g.medium"
  }
  override_data {
    target = data.aws_rds_engine_version.selected
    values = { version = "8.0.mysql_aurora.3.10.0", parameter_group_family = "aurora-mysql8.0" }
  }
  assert {
    condition     = aws_rds_cluster.this[0].engine == "aurora-mysql" && length(aws_rds_cluster_instance.reader) == 1 && aws_rds_cluster_instance.reader[0].availability_zone != aws_rds_cluster_instance.writer[0].availability_zone && output.port == 3306
    error_message = "Aurora Multi-AZ needs a reader in a different AZ and MySQL engine."
  }
}
run "reject_unsupported_engine" {
  command = plan
  module { source = "./modules/rds" }
  variables {
    engine = "oracle"
  }
  expect_failures = [var.engine]
}
run "reject_single_subnet" {
  command = plan
  module { source = "./modules/rds" }
  variables { subnet_ids = ["subnet-a"] }
  expect_failures = [var.subnet_ids]
}
run "reject_public_access" {
  command = plan
  module { source = "./modules/rds" }
  variables { allowed_cidr_blocks = ["0.0.0.0/0"] }
  expect_failures = [var.allowed_cidr_blocks]
}
run "reject_missing_snapshot_name" {
  command = plan
  module { source = "./modules/rds" }
  variables { skip_final_snapshot = false }
  expect_failures = [var.final_snapshot_identifier]
}
run "reject_wrong_vpc" {
  command = plan
  module { source = "./modules/rds" }
  override_data {
    target = data.aws_subnet.selected[1]
    values = { vpc_id = "vpc-other", availability_zone = "us-west-2b" }
  }
  expect_failures = [aws_db_subnet_group.this]
}
run "reject_same_az" {
  command = plan
  module { source = "./modules/rds" }
  override_data {
    target = data.aws_subnet.selected[1]
    values = { vpc_id = "vpc-test", availability_zone = "us-west-2a" }
  }
  expect_failures = [aws_db_subnet_group.this]
}
