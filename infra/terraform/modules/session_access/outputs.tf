output "instance_id" {
  description = "Instance ID to use as the Systems Manager session target."
  value       = aws_instance.access.id
}

output "security_group_id" {
  description = "Allow this group to reach the intended private resources."
  value       = aws_security_group.access.id
}
