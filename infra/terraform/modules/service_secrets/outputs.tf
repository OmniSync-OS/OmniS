output "secret_arns" {
  description = "ARNs of the service secrets; values must be provisioned separately."
  value = {
    for service, secret in aws_secretsmanager_secret.service : service => secret.arn
  }
}
