output "attachments_bucket_name" {
  value = data.aws_s3_bucket.attachments.id
}

output "attachments_bucket_arn" {
  value = data.aws_s3_bucket.attachments.arn
}

output "backups_bucket_name" {
  value = data.aws_s3_bucket.backups.id
}

output "backups_bucket_arn" {
  value = data.aws_s3_bucket.backups.arn
}