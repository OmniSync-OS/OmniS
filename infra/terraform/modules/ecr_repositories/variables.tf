variable "name_prefix" {
  description = "Lowercase ECR repository namespace for the environment."
  type        = string

  validation {
    condition     = length(var.name_prefix) <= 230 && can(regex("^[a-z0-9]+([._-][a-z0-9]+)*$", var.name_prefix))
    error_message = "Use a lowercase namespace of at most 230 characters with letters, digits, and single separators (., _, -)."
  }
}

variable "tags" {
  description = "Common tags for the repositories."
  type        = map(string)
  default     = {}
}
