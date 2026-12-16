output "s3_bucket_url" {
  description = "Private S3 bucket URI for Terraform state."
  value       = module.s3_backend.bucket_url
}

output "dynamodb_table_name" {
  description = "DynamoDB state lock table."
  value       = module.s3_backend.dynamodb_table_name
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "nat_gateway_id" {
  value = module.vpc.nat_gateway_id
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "backend_config" {
  description = "Non-secret backend settings; save as backend.hcl before migration."
  value       = <<-EOT
    bucket         = "${module.s3_backend.bucket_name}"
    key            = "lesson-5/terraform.tfstate"
    region         = "${var.aws_region}"
    dynamodb_table = "${module.s3_backend.dynamodb_table_name}"
    encrypt        = true
  EOT
}
