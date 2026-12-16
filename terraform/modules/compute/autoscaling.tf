resource "aws_launch_template" "k3s_agent" {
  name_prefix   = "${var.resource_prefix}-k3s-agent-"
  image_id      = var.ami_id
  instance_type = var.k3s_instance_type
  key_name      = var.key_name
  user_data = base64encode(templatefile("${path.module}/scripts/k3s-agent.sh", {
    aws_region            = var.aws_region
    k3s_token_secret_name = var.k3s_token_secret_name
    k3s_server_ip         = aws_instance.k3s_server.private_ip
  }))

  iam_instance_profile {
    name = var.iam_instance_profile
  }

  network_interfaces {
    associate_public_ip_address = false
    security_groups             = [var.app_security_group_id]
  }

  block_device_mappings {
    device_name = "/dev/sda1"

    ebs {
      volume_type           = "gp3"
      volume_size           = 20
      encrypted             = true
      delete_on_termination = true
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  credit_specification {
    cpu_credits = "standard"
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "${var.resource_prefix}-k3s-agent"
      Role = "k3s-agent"
    }
  }
}

resource "aws_autoscaling_group" "k3s_agents" {
  name                = "${var.resource_prefix}-k3s-agents"
  min_size            = 2
  desired_capacity    = 2
  max_size            = 3
  vpc_zone_identifier = var.app_subnet_ids

  health_check_type         = "EC2"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.k3s_agent.id
    version = "$Latest"
  }

  tag {
    key                 = "Project"
    value               = var.resource_prefix
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = "production"
    propagate_at_launch = true
  }

  tag {
    key                 = "ManagedBy"
    value               = "Terraform"
    propagate_at_launch = true
  }
}
resource "aws_autoscaling_policy" "k3s_cpu" {
  name                   = "${var.resource_prefix}-cpu-scaling"
  autoscaling_group_name = aws_autoscaling_group.k3s_agents.name
  policy_type            = "TargetTrackingScaling"

  estimated_instance_warmup = 300

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 60.0
  }
}
resource "aws_autoscaling_policy" "agents_cpu" {
  name                      = "${var.resource_prefix}-agents-cpu-scaling"
  autoscaling_group_name    = aws_autoscaling_group.k3s_agents.name
  policy_type               = "TargetTrackingScaling"
  estimated_instance_warmup = 300

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 60.0
  }
}