output "cpu_alarm_names" {
  value = [
    for alarm in aws_cloudwatch_metric_alarm.instance_cpu :
    alarm.alarm_name
  ]
}

output "agents_cpu_alarm_name" {
  value = aws_cloudwatch_metric_alarm.agents_cpu.alarm_name
}

output "http_5xx_alarm_name" {
  value = aws_cloudwatch_metric_alarm.http_5xx.alarm_name
}

output "unhealthy_targets_alarm_name" {
  value = aws_cloudwatch_metric_alarm.unhealthy_targets.alarm_name
}