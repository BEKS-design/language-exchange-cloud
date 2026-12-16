resource "aws_cloudwatch_log_group" "application" {
  name              = "/${var.resource_prefix}/application"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "k3s" {
  name              = "/${var.resource_prefix}/k3s"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "postgresql" {
  name              = "/${var.resource_prefix}/postgresql"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "backups" {
  name              = "/${var.resource_prefix}/backups"
  retention_in_days = 7
}