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

variable "config_bundle_key" {
  description = "S3 key of the Config bundle."
  type        = string
}

variable "config_version_label" {
  description = "Unique Elastic Beanstalk version label for Config."
  type        = string
}

variable "inventory_bundle_key" {
  description = "S3 key of the Inventory bundle."
  type        = string
}

variable "inventory_version_label" {
  description = "Unique Elastic Beanstalk version label for Inventory."
  type        = string
}

variable "enable_jwt_authorizers" {
  description = "Enable protected service routes after the Keycloak realm has been bootstrapped."
  type        = bool
  default     = false
}

variable "keycloak_public_base_url" {
  description = "Public API HTTPS origin Keycloak uses for issuer and JWKS URLs."
  type        = string
  default     = null

  validation {
    condition     = var.keycloak_public_base_url == null || startswith(var.keycloak_public_base_url, "https://")
    error_message = "The Keycloak public base URL must use HTTPS."
  }
}

variable "tags" {
  type    = map(string)
  default = { Environment = "qa", Project = "omnisync" }
}
