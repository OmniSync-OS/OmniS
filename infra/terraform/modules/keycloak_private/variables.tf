variable "name_prefix" {
  description = "Environment namespace for Keycloak resources."
  type        = string

  validation {
    condition     = length(var.name_prefix) <= 20 && can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.name_prefix))
    error_message = "Use a lowercase prefix of at most 20 characters with letters, digits and single hyphens."
  }
}

variable "region" {
  description = "AWS region used by the instance to read its secret."
  type        = string
  default     = "us-east-1"
}

variable "vpc_id" {
  description = "VPC containing Keycloak."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets in at least two availability zones; the instance uses the first."
  type        = list(string)

  validation {
    condition     = length(distinct(var.private_subnet_ids)) >= 2
    error_message = "Provide at least two distinct private subnets."
  }
}

variable "instance_profile_name" {
  description = "Existing instance profile allowed to read the Keycloak secret."
  type        = string
}

variable "secret_arn" {
  description = "ARN of the Keycloak secret (database and bootstrap admin credentials), not its value."
  type        = string

  validation {
    condition     = can(regex("^arn:aws[a-z-]*:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:.+$", var.secret_arn))
    error_message = "Provide a Secrets Manager secret ARN, not a secret value."
  }
}

variable "database_security_group_id" {
  description = "Security group of the PostgreSQL instance; the caller must allow Keycloak's security group on it."
  type        = string
}

variable "allowed_listener_security_groups" {
  description = "Named security groups allowed to reach the private HTTP listener on TCP 80."
  type        = map(string)
  default     = {}
}

variable "instance_type" {
  description = "EC2 instance type; Keycloak needs at least 2 GiB of memory."
  type        = string
  default     = "t3.small"
}

variable "keycloak_image" {
  description = "Keycloak container image."
  type        = string
  default     = "quay.io/keycloak/keycloak:26.0.7"
}

variable "public_base_url" {
  description = "Optional public HTTPS base URL Keycloak uses for issuer and JWKS links."
  type        = string
  default     = null

  validation {
    condition     = var.public_base_url == null || can(regex("^https://[A-Za-z0-9.-]+$", var.public_base_url))
    error_message = "The public base URL must be an HTTPS origin without a path or query."
  }
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}
