variable "name_prefix" {
  description = "Lowercase namespace for the environment."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.name_prefix))
    error_message = "Use a lowercase prefix with letters, digits and hyphens."
  }
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "deletion_protection" {
  description = "Refuse to delete the table. Disable only to tear the environment down."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Common tags for the table."
  type        = map(string)
  default     = {}
}
