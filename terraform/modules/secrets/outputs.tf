output "k3s_token_secret_name" {
  value = aws_secretsmanager_secret.k3s_token.name
}

output "k3s_token_secret_arn" {
  value = aws_secretsmanager_secret.k3s_token.arn
}

output "postgres_secret_name" {
  value = aws_secretsmanager_secret.postgres_credentials.name
}

output "postgres_secret_arn" {
  value = aws_secretsmanager_secret.postgres_credentials.arn
}
output "app_secret_name" {
  value = aws_secretsmanager_secret.app_secret.name
}

output "app_secret_arn" {
  value = aws_secretsmanager_secret.app_secret.arn
}