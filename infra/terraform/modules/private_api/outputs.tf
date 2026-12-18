output "vpc_link_security_group_id" {
  description = "Allow this security group to reach the private listeners on TCP 443 (80 with the HTTP backend)."
  value       = aws_security_group.vpc_link.id
}

output "jwt_issuer" {
  description = "Issuer URL the JWT authorizers and the services must use."
  value       = local.jwt_issuer
}

output "api_url" {
  description = "API URL; custom domain DNS must be configured separately when used."
  value       = var.use_execute_api_endpoint ? aws_apigatewayv2_api.this.api_endpoint : try("https://${var.api_domain}", null)
}

output "regional_domain_name" {
  description = "API Gateway regional target for custom domain DNS, or null when using the AWS endpoint."
  value       = try(aws_apigatewayv2_domain_name.this[0].domain_name_configuration[0].target_domain_name, null)
}

output "regional_hosted_zone_id" {
  description = "Hosted zone ID for an optional Route 53 alias, or null when using the AWS endpoint."
  value       = try(aws_apigatewayv2_domain_name.this[0].domain_name_configuration[0].hosted_zone_id, null)
}
