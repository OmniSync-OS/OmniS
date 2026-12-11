variable "name_prefix" {
  description = "Prefix for the API and VPC link resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC containing the private load balancers and VPC link."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for the VPC link, in at least two availability zones."
  type        = list(string)

  validation {
    condition     = length(distinct(var.private_subnet_ids)) >= 2
    error_message = "Provide at least two distinct private subnets in different availability zones."
  }
}

variable "api_domain" {
  description = "Custom HTTPS domain for the public API, without a scheme or path."
  type        = string
  default     = null
}

variable "api_certificate_arn" {
  description = "ARN of an ACM certificate in the same region covering the API domain."
  type        = string
  default     = null
}

variable "use_execute_api_endpoint" {
  description = "Temporarily use the public AWS-managed HTTPS endpoint instead of a custom domain."
  type        = bool
  default     = false
}

variable "jwt_issuer" {
  description = "Publicly reachable HTTPS Keycloak issuer URL."
  type        = string

  validation {
    condition     = startswith(var.jwt_issuer, "https://")
    error_message = "The JWT issuer must use HTTPS."
  }
}

variable "services" {
  description = "Private TLS listener, load balancer security group, TLS name and JWT audience for each service."
  type = map(object({
    listener_arn      = string
    security_group_id = string
    tls_server_name   = string
    audience          = string
  }))

  validation {
    condition     = toset(keys(var.services)) == toset(["identity", "catalog"])
    error_message = "Configure exactly the identity and catalog services."
  }
}

variable "throttle_rate_limit" {
  description = "API Gateway steady-state requests per second."
  type        = number
  default     = 50
}

variable "throttle_burst_limit" {
  description = "API Gateway maximum burst."
  type        = number
  default     = 100
}

variable "tags" {
  description = "Common tags for API resources."
  type        = map(string)
  default     = {}
}
