variable "bucket_name" {
  description = "Globally unique S3 bucket name."
  type        = string
}

variable "table_name" {
  description = "DynamoDB lock table name."
  type        = string
}
