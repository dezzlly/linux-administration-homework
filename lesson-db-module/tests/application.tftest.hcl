mock_provider "aws" {
  mock_data "aws_rds_engine_version" {
    defaults = {
      version                = "16.9"
      parameter_group_family = "postgres16"
    }
  }
}
override_data {
  target = module.rds.data.aws_subnet.selected[0]
  values = { vpc_id = "vpc-test", availability_zone = "us-west-2a" }
}
override_data {
  target = module.rds.data.aws_subnet.selected[1]
  values = { vpc_id = "vpc-test", availability_zone = "us-west-2b" }
}

# The application SG ID is unknown during plan. A successful plan is the regression
# check: for_each over a set of these IDs fails before any resource can be applied.
run "application_security_group_created_in_same_plan" {
  command = plan
  module { source = "./tests/fixtures/application" }
}
