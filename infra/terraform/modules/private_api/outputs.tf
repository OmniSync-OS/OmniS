output "vpc_link_security_group_id" {
  description = "Allow this security group to reach the private listeners on TCP 443."
  value       = aws_security_group.vpc_link.id
}

output "api_url" {
  description = "Custom API URL; DNS must be configured separately."
  value       = "https://${var.api_domain}"
}

output "regional_domain_name" {
  description = "API Gateway regional target for the custom domain DNS configuration."
  value       = aws_apigatewayv2_domain_name.this.domain_name_configuration[0].target_domain_name
}

output "regional_hosted_zone_id" {
  description = "Hosted zone ID for an optional Route 53 alias."
  value       = aws_apigatewayv2_domain_name.this.domain_name_configuration[0].hosted_zone_id
}
