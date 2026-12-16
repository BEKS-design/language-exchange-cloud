resource "aws_secretsmanager_secret" "k3s_token" {
  name                    = "${var.resource_prefix}/k3s/token"
  description             = "K3s agent registration token"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret" "postgres_credentials" {
  name                    = "${var.resource_prefix}/postgres/credentials"
  description             = "PostgreSQL database credentials"
  recovery_window_in_days = 7
}
resource "aws_secretsmanager_secret" "app_secret" {
  name                    = "${var.resource_prefix}/app/secret"
  description             = "Language Exchange application secret key"
  recovery_window_in_days = 7
}