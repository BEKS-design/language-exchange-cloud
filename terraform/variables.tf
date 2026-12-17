variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "resource_prefix" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "availability_zones" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b"]
}
variable "attachments_bucket_name" {
  type = string
}

variable "backups_bucket_name" {
  type = string
}