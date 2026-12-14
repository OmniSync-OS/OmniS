variable "name_prefix" {
  description = "Namespace shared with the already deployed QA modules."
  type        = string
  default     = "omnisync-qa"
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "instance_profile_name" {
  description = "Learner Lab instance profile."
  type        = string
  default     = "LabInstanceProfile"
}

variable "service_role_name" {
  description = "Learner Lab role used by Elastic Beanstalk."
  type        = string
  default     = "LabRole"
}

variable "beanstalk_instance_type" {
  type    = string
  default = "t3.small"
}

variable "bundle_bucket" {
  description = "S3 bucket containing the Elastic Beanstalk source bundles."
  type        = string
}

variable "identity_bundle_key" {
  description = "S3 key of the Identity bundle."
  type        = string
}

variable "catalog_bundle_key" {
  description = "S3 key of the Catalog bundle."
  type        = string
}

variable "identity_version_label" {
  description = "Unique Elastic Beanstalk version label for Identity."
  type        = string
}

variable "catalog_version_label" {
  description = "Unique Elastic Beanstalk version label for Catalog."
  type        = string
}

variable "tags" {
  type    = map(string)
  default = { Environment = "qa", Project = "omnisync" }
}
