variable "name" { type = string }
variable "cidr" {
  type = string
  validation {
    condition     = can(cidrsubnet(var.cidr, 8, 1))
    error_message = "CIDR має дозволяти створення двох підмереж із newbits=8."
  }
}
