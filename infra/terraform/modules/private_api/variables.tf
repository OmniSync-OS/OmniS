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
  description = "Publicly reachable HTTPS Keycloak issuer URL; when null, the URL of this API plus /realms/<realm> is used."
  type        = string
  default     = null

  validation {
    condition     = var.jwt_issuer == null || startswith(var.jwt_issuer, "https://")
    error_message = "The JWT issuer must use HTTPS."
  }
}

variable "enable_jwt_authorizers" {
  description = "Create JWT authorizers and service routes only after the issuer discovery endpoint exists."
  type        = bool
  default     = true
}

variable "keycloak_realm" {
  description = "Keycloak realm published through this API when identity_provider is set."
  type        = string
  default     = "omnisync"
}

variable "backend_protocol" {
  description = "HTTPS (default, verified TLS) or HTTP. HTTP is only for QA inside the private VPC until a domain certificate exists."
  type        = string
  default     = "HTTPS"

  validation {
    condition     = contains(["HTTP", "HTTPS"], var.backend_protocol)
    error_message = "backend_protocol must be HTTP or HTTPS."
  }
}

variable "identity_provider" {
  description = "Optional private Keycloak listener published under the realm and resources paths only."
  type = object({
    listener_arn      = string
    security_group_id = string
    tls_server_name   = optional(string)
  })
  default = null
}

variable "services" {
  description = "Private listener, load balancer security group, optional TLS name and JWT audience for each service."
  type = map(object({
    listener_arn      = string
    security_group_id = string
    tls_server_name   = optional(string)
    audience          = string
  }))

  validation {
    condition = (
      length(setsubtract(["identity", "catalog"], keys(var.services))) == 0 &&
      length(setsubtract(keys(var.services), ["identity", "catalog", "config", "inventory"])) == 0
    )
    error_message = "Configure the identity and catalog services, optionally with config and inventory."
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
