output "load_balancer_security_group_id" {
  description = "Security group ID for the private ALB."
  value       = aws_security_group.load_balancer.id
}

output "instance_security_group_id" {
  description = "Security group ID for the service instances."
  value       = aws_security_group.instance.id
}

output "listener_source_security_group_ids" {
  description = "Named security groups permitted to connect to the private listener."
  value = {
    for name, rule in aws_vpc_security_group_ingress_rule.listener : name => rule.referenced_security_group_id
  }
}

output "https_listener_arn" {
  description = "HTTPS listener ARN for the API Gateway VPC Link integration."
  value       = data.aws_lb_listener.https.arn
}

output "load_balancer_dns_name" {
  description = "Private ALB DNS name; configure an internal DNS name covered by its certificate."
  value       = data.aws_lb.service.dns_name
}
