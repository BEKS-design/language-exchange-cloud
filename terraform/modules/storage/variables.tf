variable "resource_prefix" {
  type = string
}

variable "backup_retention_days" {
  type    = number
  default = 30
}
variable "attachments_bucket_name" {
  type = string
}

variable "backups_bucket_name" {
  type = string
}