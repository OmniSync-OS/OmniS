output "table_name" {
  description = "Value for CONFIG_TABLE_NAME in the config-service secret."
  value       = aws_dynamodb_table.config.name
}

output "table_arn" {
  value = aws_dynamodb_table.config.arn
}
