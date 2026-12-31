variable "name_prefix" {
  description = "Prefix for Elastic Beanstalk and security group names."
  type        = string
  validation {
    condition     = length(var.name_prefix) <= 19 && can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.name_prefix))
    error_message = "Use a lowercase prefix of at most 19 characters with letters, digits and hyphens."
  }
}

variable "service_name" {
  description = "Service deployed by this environment."
  type        = string
  validation {
    condition     = contains(["identity-service", "catalog-service", "config-service", "inventory-service", "order-service"], var.service_name)
    error_message = "The service must be identity-service, catalog-service, config-service, inventory-service or order-service."
  }
}

variable "vpc_id" {
  description = "VPC containing the environment."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private instance and load balancer subnet IDs in different availability zones."
  type        = list(string)
  validation {
    condition     = length(distinct(var.private_subnet_ids)) >= 2
    error_message = "Provide at least two distinct private subnets in different availability zones."
  }
}

variable "allowed_listener_security_groups" {
  description = "Named security groups allowed to reach the private listener on TCP 443."
  type        = map(string)
  default     = {}
}

variable "listener_certificate_arn" {
  description = "ACM certificate ARN for the private HTTPS listener; unused with the HTTP listener."
  type        = string
  default     = null
}

variable "listener_protocol" {
  description = "HTTPS (default) or HTTP. HTTP is only for QA inside the private VPC until a domain certificate exists."
  type        = string
  default     = "HTTPS"
  validation {
    condition     = contains(["HTTP", "HTTPS"], var.listener_protocol)
    error_message = "listener_protocol must be HTTP or HTTPS."
  }
}

variable "solution_stack_name" {
  description = "An available Elastic Beanstalk Docker solution stack based on Amazon Linux 2023."
  type        = string
  validation {
    condition     = strcontains(var.solution_stack_name, "Amazon Linux 2023") && strcontains(var.solution_stack_name, "Docker")
    error_message = "Use an Amazon Linux 2023 Docker solution stack."
  }
}

variable "instance_profile_name" {
  description = "Existing EC2 instance profile with the required application and ECR permissions."
  type        = string
}

variable "secret_arn" {
  description = "ARN of the existing Secrets Manager secret for this service and environment, not its value."
  type        = string
  validation {
    condition     = can(regex("^arn:aws[a-z-]*:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:.+$", var.secret_arn))
    error_message = "Provide a Secrets Manager secret ARN, not a secret value."
  }
}

variable "service_role_name" {
  description = "Existing Elastic Beanstalk service role."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type, selected after checking Learner Lab support and costs."
  type        = string
}

variable "min_instances" {
  description = "Minimum instance count; choose after estimating costs."
  type        = number
  validation {
    condition     = var.min_instances >= 1 && floor(var.min_instances) == var.min_instances
    error_message = "min_instances must be a positive integer."
  }
}

variable "max_instances" {
  description = "Maximum instance count; choose after estimating costs."
  type        = number
  validation {
    condition     = var.max_instances >= 1 && floor(var.max_instances) == var.max_instances && var.max_instances >= var.min_instances
    error_message = "max_instances must be an integer greater than or equal to min_instances."
  }
}

variable "version_label" {
  description = "Unique Elastic Beanstalk application version label."
  type        = string
}

variable "bundle_bucket" {
  description = "S3 bucket containing the already-uploaded application source bundle."
  type        = string
}

variable "bundle_key" {
  description = "S3 object key of the application source bundle."
  type        = string
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}
