locals {
  cloudwatch_log_types = var.engine == "postgres" ? (var.use_aurora ? ["postgresql"] : ["postgresql", "upgrade"]) : ["error", "slowquery"]
}

# Create groups before enabling exports and remove them after the database.
resource "aws_cloudwatch_log_group" "database" {
  for_each          = toset(local.cloudwatch_log_types)
  name              = "/aws/rds/${var.use_aurora ? "cluster" : "instance"}/${var.name}/${each.value}"
  retention_in_days = 7
  tags              = var.tags
}
