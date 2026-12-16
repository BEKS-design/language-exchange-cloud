variable "resource_prefix" {
  type = string
}

variable "k3s_server_id" {
  type = string
}

variable "postgres_primary_id" {
  type = string
}

variable "postgres_replica_id" {
  type = string
}

variable "k3s_agents_asg_name" {
  type = string
}

variable "alb_arn_suffix" {
  type = string
}

variable "target_group_arn_suffix" {
  type = string
}

variable "cpu_alarm_threshold" {
  type    = number
  default = 60
}

variable "http_5xx_threshold" {
  type    = number
  default = 5
}
variable "backup_log_group_name" {
  type = string
}