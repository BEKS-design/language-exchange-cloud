variable "resource_prefix" {
  type = string
}

variable "ami_id" {
  type = string
}

variable "app_subnet_ids" {
  type = list(string)
}

variable "db_subnet_ids" {
  type = list(string)
}

variable "app_security_group_id" {
  type = string
}

variable "db_security_group_id" {
  type = string
}

variable "k3s_instance_type" {
  type    = string
  default = "t3.small"
}

variable "db_instance_type" {
  type    = string
  default = "t3.micro"
}

variable "iam_instance_profile" {
  type    = string
  default = "LabInstanceProfile"
}

variable "key_name" {
  type    = string
  default = "vockey"
}
variable "aws_region" {
  type = string
}

variable "k3s_token_secret_name" {
  type = string
}

variable "postgres_secret_name" {
  type = string
}
variable "vpc_cidr" {
  type = string
}
variable "backups_bucket_name" {
  type = string
}