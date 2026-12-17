resource "aws_instance" "k3s_server" {
  ami                    = var.ami_id
  instance_type          = var.k3s_instance_type
  subnet_id              = var.app_subnet_ids[0]
  vpc_security_group_ids = [var.app_security_group_id]
  iam_instance_profile   = var.iam_instance_profile
  key_name               = var.key_name

  associate_public_ip_address = false
  user_data = templatefile("${path.module}/scripts/k3s-server.sh", {
    aws_region            = var.aws_region
    k3s_token_secret_name = var.k3s_token_secret_name
    resource_prefix       = var.resource_prefix
    logging_script        = file("${path.module}/scripts/setup-logging.sh")
  })

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 20
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  credit_specification {
    cpu_credits = "standard"
  }

  tags = {
    Name = "${var.resource_prefix}-k3s-server"
    Role = "k3s-server"
  }
}

resource "aws_instance" "postgres_primary" {
  ami                    = var.ami_id
  instance_type          = var.db_instance_type
  subnet_id              = var.db_subnet_ids[0]
  vpc_security_group_ids = [var.db_security_group_id]
  iam_instance_profile   = var.iam_instance_profile
  key_name               = var.key_name

  associate_public_ip_address = false
  user_data = templatefile("${path.module}/scripts/postgres-primary.sh", {
    aws_region            = var.aws_region
    postgres_secret_name  = var.postgres_secret_name
    vpc_cidr              = var.vpc_cidr
    backups_bucket_name   = var.backups_bucket_name
    backup_script         = file("${path.module}/scripts/postgres-backup.sh")
    restore_script        = file("${path.module}/scripts/postgres-restore.sh")
    resource_prefix       = var.resource_prefix
    logging_script        = file("${path.module}/scripts/setup-logging.sh")
    disk_script           = file("${path.module}/scripts/setup-postgres-disk.sh")
    snapshot_script       = file("${path.module}/scripts/postgres-snapshot.sh")
    snapshot_timer_script = file("${path.module}/scripts/setup-snapshot-timer.sh")
  })

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 20
    encrypted             = true
    delete_on_termination = true
  }

  ebs_block_device {
    device_name           = "/dev/sdf"
    volume_type           = "gp3"
    volume_size           = 20
    encrypted             = true
    delete_on_termination = false

    tags = {
      Name    = "${var.resource_prefix}-postgres-primary-data"
      Purpose = "postgres-data"
    }
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  credit_specification {
    cpu_credits = "standard"
  }

  tags = {
    Name = "${var.resource_prefix}-postgres-primary"
    Role = "postgres-primary"
  }
}

resource "aws_instance" "postgres_replica" {
  ami                    = var.ami_id
  instance_type          = var.db_instance_type
  subnet_id              = var.db_subnet_ids[1]
  vpc_security_group_ids = [var.db_security_group_id]
  iam_instance_profile   = var.iam_instance_profile
  key_name               = var.key_name

  associate_public_ip_address = false
  user_data = templatefile("${path.module}/scripts/postgres-replica.sh", {
    aws_region            = var.aws_region
    postgres_secret_name  = var.postgres_secret_name
    primary_ip            = aws_instance.postgres_primary.private_ip
    resource_prefix       = var.resource_prefix
    logging_script        = file("${path.module}/scripts/setup-logging.sh")
    disk_script           = file("${path.module}/scripts/setup-postgres-disk.sh")
    snapshot_script       = file("${path.module}/scripts/postgres-snapshot.sh")
    snapshot_timer_script = file("${path.module}/scripts/setup-snapshot-timer.sh")
  })

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 20
    encrypted             = true
    delete_on_termination = true
  }

  ebs_block_device {
    device_name           = "/dev/sdf"
    volume_type           = "gp3"
    volume_size           = 20
    encrypted             = true
    delete_on_termination = false

    tags = {
      Name    = "${var.resource_prefix}-postgres-replica-data"
      Purpose = "postgres-data"
    }
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  credit_specification {
    cpu_credits = "standard"
  }

  tags = {
    Name = "${var.resource_prefix}-postgres-replica"
    Role = "postgres-replica"
  }
}