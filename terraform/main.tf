module "network" {
  source = "./modules/network"

  resource_prefix    = var.resource_prefix
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones
}

module "secrets" {
  source = "./modules/secrets"

  resource_prefix = var.resource_prefix
}

module "compute" {
  source   = "./modules/compute"
  vpc_cidr = var.vpc_cidr

  resource_prefix       = var.resource_prefix
  ami_id                = "ami-0a084a1652a5603a3"
  app_subnet_ids        = module.network.app_subnet_ids
  db_subnet_ids         = module.network.db_subnet_ids
  app_security_group_id = module.network.app_security_group_id
  db_security_group_id  = module.network.db_security_group_id

  k3s_instance_type    = "t3.small"
  db_instance_type     = "t3.micro"
  iam_instance_profile = "LabInstanceProfile"
  key_name             = "vockey"

  aws_region            = var.aws_region
  k3s_token_secret_name = module.secrets.k3s_token_secret_name
  postgres_secret_name  = module.secrets.postgres_secret_name
  backups_bucket_name   = module.storage.backups_bucket_name

  depends_on = [
    module.network,
    module.secrets,
    module.storage,
    module.logging
  ]
}
module "alb" {
  source = "./modules/alb"

  resource_prefix       = var.resource_prefix
  vpc_id                = module.network.vpc_id
  public_subnet_ids     = module.network.public_subnet_ids
  alb_security_group_id = module.network.alb_security_group_id
  k3s_agents_asg_name   = module.compute.k3s_agents_asg_name
}

output "application_url" {
  value = "http://${module.alb.alb_dns_name}"
}
module "storage" {
  source = "./modules/storage"

  resource_prefix         = var.resource_prefix
  backup_retention_days   = 30
  attachments_bucket_name = var.attachments_bucket_name
  backups_bucket_name     = var.backups_bucket_name
}
module "ecr" {
  source = "./modules/ecr"

  resource_prefix = var.resource_prefix
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "attachments_bucket_name" {
  value = module.storage.attachments_bucket_name
}

output "backups_bucket_name" {
  value = module.storage.backups_bucket_name
}

output "postgres_primary_private_ip" {
  value = module.compute.postgres_primary_private_ip
}

output "k3s_server_id" {
  value = module.compute.k3s_server_id
}
output "app_secret_name" {
  value = module.secrets.app_secret_name
}

output "postgres_secret_name" {
  value = module.secrets.postgres_secret_name
}
module "monitoring" {
  source = "./modules/monitoring"

  resource_prefix         = var.resource_prefix
  k3s_server_id           = module.compute.k3s_server_id
  postgres_primary_id     = module.compute.postgres_primary_id
  postgres_replica_id     = module.compute.postgres_replica_id
  k3s_agents_asg_name     = module.compute.k3s_agents_asg_name
  alb_arn_suffix          = module.alb.alb_arn_suffix
  target_group_arn_suffix = module.alb.target_group_arn_suffix
  backup_log_group_name   = module.logging.backup_log_group_name

  cpu_alarm_threshold = 60
  http_5xx_threshold  = 5
}
module "logging" {
  source = "./modules/logging"

  resource_prefix = var.resource_prefix
}