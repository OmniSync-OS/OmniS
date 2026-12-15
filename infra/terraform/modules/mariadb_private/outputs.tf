output "address" {
  description = "Private database hostname."
  value       = aws_db_instance.inventory.address
}

output "port" {
  description = "MariaDB port."
  value       = aws_db_instance.inventory.port
}

output "security_group_id" {
  description = "Security group protecting the database."
  value       = aws_security_group.database.id
}

output "master_secret_arn" {
  description = "ARN of the RDS-managed master secret; not the secret value."
  value       = aws_db_instance.inventory.master_user_secret[0].secret_arn
}
