resource "aws_cloudwatch_log_metric_filter" "backup_success" {
  name           = "${var.resource_prefix}-backup-success"
  log_group_name = var.backup_log_group_name
  pattern        = "\"PostgreSQL backup completed\""

  metric_transformation {
    name      = "BackupSuccess"
    namespace = "${var.resource_prefix}/Backup"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "backup_missing" {
  alarm_name          = "${var.resource_prefix}-backup-missing"
  alarm_description   = "No successful PostgreSQL backup within four hours"
  namespace           = "${var.resource_prefix}/Backup"
  metric_name         = "BackupSuccess"
  statistic           = "Sum"
  period              = 3600
  evaluation_periods  = 4
  datapoints_to_alarm = 4

  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
}