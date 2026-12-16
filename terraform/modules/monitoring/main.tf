resource "aws_cloudwatch_metric_alarm" "instance_cpu" {
  for_each = {
    k3s-server       = var.k3s_server_id
    postgres-primary = var.postgres_primary_id
    postgres-replica = var.postgres_replica_id
  }

  alarm_name          = "${var.resource_prefix}-${each.key}-cpu"
  alarm_description   = "EC2 CPU utilization exceeds 60 percent"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = var.cpu_alarm_threshold
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = each.value
  }
}

resource "aws_cloudwatch_metric_alarm" "agents_cpu" {
  alarm_name          = "${var.resource_prefix}-agents-cpu"
  alarm_description   = "Average worker CPU exceeds 60 percent"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = var.cpu_alarm_threshold
  treat_missing_data  = "missing"

  dimensions = {
    AutoScalingGroupName = var.k3s_agents_asg_name
  }
}

resource "aws_cloudwatch_metric_alarm" "http_5xx" {
  alarm_name          = "${var.resource_prefix}-http-5xx"
  alarm_description   = "More than 5 HTTP 5xx errors per minute"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  threshold           = var.http_5xx_threshold
  treat_missing_data  = "notBreaching"

  metric_query {
    id          = "total_errors"
    expression  = "alb_errors + target_errors"
    label       = "Total HTTP 5xx errors"
    return_data = true
  }

  metric_query {
    id = "alb_errors"

    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_ELB_5XX_Count"
      period      = 60
      stat        = "Sum"

      dimensions = {
        LoadBalancer = var.alb_arn_suffix
      }
    }
  }

  metric_query {
    id = "target_errors"

    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_Target_5XX_Count"
      period      = 60
      stat        = "Sum"

      dimensions = {
        LoadBalancer = var.alb_arn_suffix
        TargetGroup  = var.target_group_arn_suffix
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "unhealthy_targets" {
  alarm_name          = "${var.resource_prefix}-unhealthy-targets"
  alarm_description   = "Application load balancer has unhealthy targets"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  treat_missing_data  = "missing"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
    TargetGroup  = var.target_group_arn_suffix
  }
}