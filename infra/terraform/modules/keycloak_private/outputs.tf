output "listener_arn" {
  description = "HTTP listener ARN for the API Gateway VPC Link integration."
  value       = aws_lb_listener.http.arn
}

output "load_balancer_security_group_id" {
  description = "Allow the API VPC link on this group via the module's allowed_listener_security_groups."
  value       = aws_security_group.load_balancer.id
}

output "instance_security_group_id" {
  description = "Allow this group on the PostgreSQL security group (TCP 5432)."
  value       = aws_security_group.instance.id
}

output "load_balancer_dns_name" {
  description = "Private ALB DNS name, reachable only inside the VPC."
  value       = aws_lb.keycloak.dns_name
}

output "instance_id" {
  description = "Instance ID, for Systems Manager access."
  value       = aws_instance.keycloak.id
}
