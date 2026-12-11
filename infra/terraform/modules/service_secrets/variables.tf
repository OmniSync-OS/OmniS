variable "name_prefix" {
  description = "Environment-specific namespace for the service secrets."
  type        = string

  validation {
    condition     = length(var.name_prefix) <= 495 && can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.name_prefix))
    error_message = "Use a lowercase namespace of at most 495 characters containing letters, digits and single hyphens."
  }
}

variable "include_keycloak" {
  description = "Create separate secret metadata for Keycloak."
  type        = bool
  default     = false
}

variable "recovery_window_in_days" {
  description = "Secret deletion recovery window; zero permanently deletes the secret."
  type        = number
  default     = 7

  validation {
    condition = (
      var.recovery_window_in_days == 0 ||
      (var.recovery_window_in_days >= 7 && var.recovery_window_in_days <= 30 && floor(var.recovery_window_in_days) == var.recovery_window_in_days)
    )
    error_message = "Use zero for irreversible deletion, or an integer recovery window from 7 to 30 days."
  }
}

variable "tags" {
  description = "Common tags for the service secrets."
  type        = map(string)
  default     = {}
}
