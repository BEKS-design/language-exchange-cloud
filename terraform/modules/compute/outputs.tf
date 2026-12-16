output "k3s_server_id" {
  value = aws_instance.k3s_server.id
}

output "k3s_server_private_ip" {
  value = aws_instance.k3s_server.private_ip
}

output "postgres_primary_id" {
  value = aws_instance.postgres_primary.id
}

output "postgres_primary_private_ip" {
  value = aws_instance.postgres_primary.private_ip
}

output "postgres_replica_id" {
  value = aws_instance.postgres_replica.id
}

output "postgres_replica_private_ip" {
  value = aws_instance.postgres_replica.private_ip
}

output "k3s_agents_asg_name" {
  value = aws_autoscaling_group.k3s_agents.name
}