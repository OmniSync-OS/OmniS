terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 5.100.0"
    }
  }
}

module "identity" {
  source = "../../.."

  name_prefix        = "omnisync-qa"
  service_name       = "identity-service"
  vpc_id             = "vpc-test"
  private_subnet_ids = ["subnet-a", "subnet-b"]
  allowed_listener_security_groups = {
    demo    = "sg-demo"
    catalog = module.catalog.instance_security_group_id
  }
  listener_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/test"
  solution_stack_name      = "64bit Amazon Linux 2023 v0.0.0 running Docker"
  instance_profile_name    = "example-instance-profile"
  secret_arn               = "arn:aws:secretsmanager:us-east-1:123456789012:secret:omnisync-qa-identity-example"
  service_role_name        = "example-service-role"
  instance_type            = "t3.small"
  min_instances            = 1
  max_instances            = 1
  version_label            = "example-version"
  bundle_bucket            = "example-bucket"
  bundle_key               = "identity/example.zip"
}

module "catalog" {
  source = "../../.."

  name_prefix                      = "omnisync-qa"
  service_name                     = "catalog-service"
  vpc_id                           = "vpc-test"
  private_subnet_ids               = ["subnet-a", "subnet-b"]
  allowed_listener_security_groups = { demo = "sg-demo" }
  listener_certificate_arn         = "arn:aws:acm:us-east-1:123456789012:certificate/test"
  solution_stack_name              = "64bit Amazon Linux 2023 v0.0.0 running Docker"
  instance_profile_name            = "example-instance-profile"
  secret_arn                       = "arn:aws:secretsmanager:us-east-1:123456789012:secret:omnisync-qa-catalog-example"
  service_role_name                = "example-service-role"
  instance_type                    = "t3.small"
  min_instances                    = 1
  max_instances                    = 1
  version_label                    = "example-version"
  bundle_bucket                    = "example-bucket"
  bundle_key                       = "catalog/example.zip"
}

output "identity_listener_sources" {
  value = module.identity.listener_source_security_group_ids
}

output "catalog_listener_sources" {
  value = module.catalog.listener_source_security_group_ids
}

output "catalog_instance_security_group_id" {
  value = module.catalog.instance_security_group_id
}
