variable "name_prefix" {
  description = "Prefix for the private Session Manager access node."
  type        = string
}

variable "vpc_id" {
  description = "VPC containing the private subnet and security groups."
  type        = string
}

variable "private_subnet_id" {
  description = "Private subnet with outbound connectivity to Systems Manager."
  type        = string
}

variable "instance_profile_name" {
  description = "Existing EC2 instance profile with Systems Manager permissions."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type selected after reviewing permissions and cost."
  type        = string
  default     = "t3.micro"
}

variable "database_security_groups" {
  description = "Named PostgreSQL security groups that this node may reach on port 5432."
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Common tags for the access node and security group."
  type        = map(string)
  default     = {}
}
