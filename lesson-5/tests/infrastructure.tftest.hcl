# Mocked provider tests never contact AWS or create billable infrastructure.
mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
      arn        = "arn:aws:iam::123456789012:user/test"
      user_id    = "test"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::lesson-5-test-state"
    }
  }
}

run "backend_security" {
  command = apply
  module {
    source = "./modules/s3-backend"
  }
  variables {
    bucket_name = "lesson-5-test-state"
    table_name  = "lesson-5-test-locks"
  }
  assert {
    condition     = aws_s3_bucket_versioning.state.versioning_configuration[0].status == "Enabled"
    error_message = "State bucket must retain historical versions."
  }
  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.state.block_public_acls,
      aws_s3_bucket_public_access_block.state.block_public_policy,
      aws_s3_bucket_public_access_block.state.ignore_public_acls,
      aws_s3_bucket_public_access_block.state.restrict_public_buckets
    ])
    error_message = "All S3 public access protections must be enabled."
  }
  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.state.rule).apply_server_side_encryption_by_default[0].sse_algorithm == "AES256"
    error_message = "State bucket must encrypt objects."
  }
  assert {
    condition     = jsondecode(aws_s3_bucket_policy.state.policy).Statement[0].Condition.Bool["aws:SecureTransport"] == "false"
    error_message = "Bucket policy must reject unencrypted HTTP transport."
  }
  assert {
    condition     = aws_dynamodb_table.locks.hash_key == "LockID" && one(aws_dynamodb_table.locks.attribute).type == "S" && aws_dynamodb_table.locks.billing_mode == "PAY_PER_REQUEST"
    error_message = "S3 backend requires a string LockID partition key."
  }
}

run "network_routing" {
  command = apply
  module {
    source = "./modules/vpc"
  }
  variables {
    vpc_name           = "lesson-5-test"
    vpc_cidr_block     = "10.0.0.0/16"
    public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
    private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
    availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
  }
  assert {
    condition     = length(aws_subnet.public) == 3 && length(aws_subnet.private) == 3 && length(distinct(aws_subnet.private[*].availability_zone)) == 3
    error_message = "Create three public and three private subnets across three AZs."
  }
  assert {
    condition     = alltrue([for subnet in aws_subnet.private : !subnet.map_public_ip_on_launch])
    error_message = "Private subnets must not assign public IPv4 addresses."
  }
  assert {
    condition     = aws_route.public_internet.gateway_id == aws_internet_gateway.this.id && aws_route.public_internet.destination_cidr_block == "0.0.0.0/0" && aws_route.private_internet.nat_gateway_id == aws_nat_gateway.this.id && aws_route.private_internet.destination_cidr_block == "0.0.0.0/0" && aws_nat_gateway.this.subnet_id == aws_subnet.public[0].id
    error_message = "Public traffic must use IGW; private traffic must use NAT in a public subnet."
  }
  assert {
    condition     = alltrue([for i, assoc in aws_route_table_association.public : assoc.subnet_id == aws_subnet.public[i].id && assoc.route_table_id == aws_route_table.public.id]) && alltrue([for i, assoc in aws_route_table_association.private : assoc.subnet_id == aws_subnet.private[i].id && assoc.route_table_id == aws_route_table.private.id])
    error_message = "Every subnet must be associated with the correct route table."
  }
}

run "ecr_access_and_scanning" {
  command = apply
  module {
    source = "./modules/ecr"
  }
  variables {
    ecr_name           = "lesson-5-test-ecr"
    allowed_account_id = "123456789012"
  }
  assert {
    condition     = aws_ecr_repository.this.image_scanning_configuration[0].scan_on_push && aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE"
    error_message = "Images must be scanned on push and tags must be immutable."
  }
  assert {
    condition     = jsondecode(aws_ecr_repository_policy.this.policy).Statement[0].Principal.AWS == "arn:aws:iam::123456789012:root"
    error_message = "Image access must be limited to the configured AWS account."
  }
}

run "root_integration" {
  command = plan
  assert {
    condition     = output.dynamodb_table_name == "lesson-5-terraform-locks"
    error_message = "Root outputs must expose the configured lock table."
  }
}
