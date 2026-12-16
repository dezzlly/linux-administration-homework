terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 6.42.0, < 7.0.0" }
  }
}

resource "aws_security_group" "application" {
  name_prefix = "test-application-"
  vpc_id      = "vpc-test"
}

module "rds" {
  source                     = "../../../modules/rds"
  name                       = "test-unknown-sg"
  vpc_id                     = "vpc-test"
  subnet_ids                 = ["subnet-a", "subnet-b"]
  allowed_security_group_ids = [aws_security_group.application.id]
  skip_final_snapshot        = true
}
