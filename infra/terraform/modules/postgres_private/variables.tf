variable "name_prefix" {
  description = "Prefix for the RDS instance and its networking resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC containing the database subnets and client security groups."
  type        = string
}

variable "private_subnet_ids" {
  description = "At least two private subnet IDs in different availability zones."
  type        = list(string)

  validation {
    condition     = length(distinct(var.private_subnet_ids)) >= 2
    error_message = "Provide at least two distinct private subnets in different availability zones."
  }
}

variable "allowed_source_security_groups" {
  description = "Named security groups allowed to connect to PostgreSQL. Keys must be known during planning."
  type        = map(string)
  default     = {}
}

variable "master_username" {
  description = "RDS master username; the password is generated and managed by RDS."
  type        = string
}

variable "final_snapshot_identifier" {
  description = "Unique identifier to use for the final snapshot if the database is eventually deleted."
  type        = string

  validation {
    condition = (
      length(var.final_snapshot_identifier) <= 255 &&
      can(regex("^[a-z][a-z0-9-]*[a-z0-9]$", var.final_snapshot_identifier)) &&
      !strcontains(var.final_snapshot_identifier, "--")
    )
    error_message = "Use a lowercase RDS snapshot identifier starting with a letter, ending in a letter or digit, and without consecutive hyphens."
  }
}

variable "instance_class" {
  description = "RDS instance class; verify availability and pricing in the target Learner Lab."
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  description = "Allocated encrypted gp3 storage in GiB."
  type        = number
  default     = 20
}

variable "deletion_protection" {
  description = "Keep enabled until a deliberate, reviewed deletion is required."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Common tags for the database and networking resources."
  type        = map(string)
  default     = {}
}
