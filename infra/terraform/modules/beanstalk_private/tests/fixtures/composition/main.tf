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

  name_prefix                      = "omnisync-qa"
  service_name                     = "identity-service"
  vpc_id                           = "vpc-test"
  private_subnet_ids               = ["subnet-a", "subnet-b"]
  allowed_listener_security_groups = { api = module.api.vpc_link_security_group_id }
  listener_certificate_arn         = "arn:aws:acm:us-east-1:123456789012:certificate/test"
  solution_stack_name              = "64bit Amazon Linux 2023 v0.0.0 running Docker"
  instance_profile_name            = "example-instance-profile"
  secret_arn                       = "arn:aws:secretsmanager:us-east-1:123456789012:secret:omnisync-qa-identity-example"
  service_role_name                = "example-service-role"
  instance_type                    = "t3.small"
  min_instances                    = 1
  max_instances                    = 2
  version_label                    = "example-version"
  bundle_bucket                    = "example-bucket"
  bundle_key                       = "identity/example.zip"
}

module "catalog" {
  source = "../../.."

  name_prefix                      = "omnisync-qa"
  service_name                     = "catalog-service"
  vpc_id                           = "vpc-test"
  private_subnet_ids               = ["subnet-a", "subnet-b"]
  allowed_listener_security_groups = { api = module.api.vpc_link_security_group_id }
  listener_certificate_arn         = "arn:aws:acm:us-east-1:123456789012:certificate/test"
  solution_stack_name              = "64bit Amazon Linux 2023 v0.0.0 running Docker"
  instance_profile_name            = "example-instance-profile"
  secret_arn                       = "arn:aws:secretsmanager:us-east-1:123456789012:secret:omnisync-qa-catalog-example"
  service_role_name                = "example-service-role"
  instance_type                    = "t3.small"
  min_instances                    = 1
  max_instances                    = 2
  version_label                    = "example-version"
  bundle_bucket                    = "example-bucket"
  bundle_key                       = "catalog/example.zip"
}

module "api" {
  source = "../../../../private_api"

  name_prefix         = "omnisync-qa"
  vpc_id              = "vpc-test"
  private_subnet_ids  = ["subnet-a", "subnet-b"]
  api_domain          = "api.example.test"
  api_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/test"
  jwt_issuer          = "https://auth.example.test/realms/omnisync"
  services = {
    identity = {
      listener_arn      = module.identity.https_listener_arn
      security_group_id = module.identity.load_balancer_security_group_id
      tls_server_name   = "identity.example.test"
      audience          = "omnisync-identity"
    }
    catalog = {
      listener_arn      = module.catalog.https_listener_arn
      security_group_id = module.catalog.load_balancer_security_group_id
      tls_server_name   = "catalog.example.test"
      audience          = "omnisync-catalog"
    }
  }
}

output "service_count" {
  value = length([module.identity.https_listener_arn, module.catalog.https_listener_arn])
}
