provider "aws" {
  region = var.region
}

# The base modules were applied one by one with local state; read their outputs.
data "terraform_remote_state" "network" {
  backend = "local"
  config  = { path = "${path.module}/../../modules/network/terraform.tfstate" }
}

data "terraform_remote_state" "postgres" {
  backend = "local"
  config  = { path = "${path.module}/../../modules/postgres_private/terraform.tfstate" }
}

data "terraform_remote_state" "mariadb" {
  backend = "local"
  config  = { path = "${path.module}/../../modules/mariadb_private/terraform.tfstate" }
}

data "terraform_remote_state" "session" {
  backend = "local"
  config  = { path = "${path.module}/../../modules/session_access/terraform.tfstate" }
}

data "terraform_remote_state" "secrets" {
  backend = "local"
  config  = { path = "${path.module}/../../modules/service_secrets/terraform.tfstate" }
}

data "aws_elastic_beanstalk_solution_stack" "docker" {
  most_recent = true
  name_regex  = "^64bit Amazon Linux 2023.*running Docker$"
}

locals {
  vpc_id             = data.terraform_remote_state.network.outputs.vpc_id
  private_subnet_ids = data.terraform_remote_state.network.outputs.private_subnet_ids
  database_sg        = data.terraform_remote_state.postgres.outputs.security_group_id
  mariadb_sg         = data.terraform_remote_state.mariadb.outputs.security_group_id
  session_sg         = data.terraform_remote_state.session.outputs.security_group_id
  secret_arns        = data.terraform_remote_state.secrets.outputs.secret_arns
}

module "keycloak" {
  source = "../../modules/keycloak_private"

  name_prefix                = var.name_prefix
  region                     = var.region
  vpc_id                     = local.vpc_id
  private_subnet_ids         = local.private_subnet_ids
  instance_profile_name      = var.instance_profile_name
  secret_arn                 = local.secret_arns["keycloak"]
  database_security_group_id = local.database_sg
  public_base_url            = var.keycloak_public_base_url
  tags                       = var.tags

  allowed_listener_security_groups = {
    api      = module.api.vpc_link_security_group_id
    session  = local.session_sg
    identity = module.identity.instance_security_group_id
  }
}

module "config_table" {
  source = "../../modules/dynamodb_config"

  name_prefix = var.name_prefix
  tags        = var.tags
}

module "identity" {
  source = "../../modules/beanstalk_private"

  name_prefix           = var.name_prefix
  service_name          = "identity-service"
  vpc_id                = local.vpc_id
  private_subnet_ids    = local.private_subnet_ids
  listener_protocol     = "HTTP"
  solution_stack_name   = data.aws_elastic_beanstalk_solution_stack.docker.name
  instance_profile_name = var.instance_profile_name
  service_role_name     = var.service_role_name
  instance_type         = var.beanstalk_instance_type
  min_instances         = 1
  max_instances         = 1
  secret_arn            = local.secret_arns["identity-service"]
  version_label         = var.identity_version_label
  bundle_bucket         = var.bundle_bucket
  bundle_key            = var.identity_bundle_key
  tags                  = var.tags

  allowed_listener_security_groups = {
    api       = module.api.vpc_link_security_group_id
    session   = local.session_sg
    catalog   = module.catalog.instance_security_group_id
    config    = module.config.instance_security_group_id
    inventory = module.inventory.instance_security_group_id
  }
}

module "catalog" {
  source = "../../modules/beanstalk_private"

  name_prefix           = var.name_prefix
  service_name          = "catalog-service"
  vpc_id                = local.vpc_id
  private_subnet_ids    = local.private_subnet_ids
  listener_protocol     = "HTTP"
  solution_stack_name   = data.aws_elastic_beanstalk_solution_stack.docker.name
  instance_profile_name = var.instance_profile_name
  service_role_name     = var.service_role_name
  instance_type         = var.beanstalk_instance_type
  min_instances         = 1
  max_instances         = 1
  secret_arn            = local.secret_arns["catalog-service"]
  version_label         = var.catalog_version_label
  bundle_bucket         = var.bundle_bucket
  bundle_key            = var.catalog_bundle_key
  tags                  = var.tags

  allowed_listener_security_groups = {
    api     = module.api.vpc_link_security_group_id
    session = local.session_sg
  }
}

module "config" {
  source = "../../modules/beanstalk_private"

  name_prefix           = var.name_prefix
  service_name          = "config-service"
  vpc_id                = local.vpc_id
  private_subnet_ids    = local.private_subnet_ids
  listener_protocol     = "HTTP"
  solution_stack_name   = data.aws_elastic_beanstalk_solution_stack.docker.name
  instance_profile_name = var.instance_profile_name
  service_role_name     = var.service_role_name
  instance_type         = var.beanstalk_instance_type
  min_instances         = 1
  max_instances         = 1
  secret_arn            = local.secret_arns["config-service"]
  version_label         = var.config_version_label
  bundle_bucket         = var.bundle_bucket
  bundle_key            = var.config_bundle_key
  tags                  = var.tags

  allowed_listener_security_groups = {
    api     = module.api.vpc_link_security_group_id
    session = local.session_sg
  }
}

module "inventory" {
  source = "../../modules/beanstalk_private"

  name_prefix           = var.name_prefix
  service_name          = "inventory-service"
  vpc_id                = local.vpc_id
  private_subnet_ids    = local.private_subnet_ids
  listener_protocol     = "HTTP"
  solution_stack_name   = data.aws_elastic_beanstalk_solution_stack.docker.name
  instance_profile_name = var.instance_profile_name
  service_role_name     = var.service_role_name
  instance_type         = var.beanstalk_instance_type
  min_instances         = 1
  max_instances         = 1
  secret_arn            = local.secret_arns["inventory-service"]
  version_label         = var.inventory_version_label
  bundle_bucket         = var.bundle_bucket
  bundle_key            = var.inventory_bundle_key
  tags                  = var.tags

  allowed_listener_security_groups = {
    api     = module.api.vpc_link_security_group_id
    session = local.session_sg
  }
}

module "api" {
  source = "../../modules/private_api"

  name_prefix              = var.name_prefix
  vpc_id                   = local.vpc_id
  private_subnet_ids       = local.private_subnet_ids
  use_execute_api_endpoint = true
  backend_protocol         = "HTTP"
  enable_jwt_authorizers   = var.enable_jwt_authorizers
  tags                     = var.tags

  identity_provider = {
    listener_arn      = module.keycloak.listener_arn
    security_group_id = module.keycloak.load_balancer_security_group_id
  }

  services = {
    identity = {
      listener_arn      = module.identity.https_listener_arn
      security_group_id = module.identity.load_balancer_security_group_id
      audience          = "omnisync-identity"
    }
    catalog = {
      listener_arn      = module.catalog.https_listener_arn
      security_group_id = module.catalog.load_balancer_security_group_id
      audience          = "omnisync-catalog"
    }
    config = {
      listener_arn      = module.config.https_listener_arn
      security_group_id = module.config.load_balancer_security_group_id
      audience          = "omnisync-config"
    }
    inventory = {
      listener_arn      = module.inventory.https_listener_arn
      security_group_id = module.inventory.load_balancer_security_group_id
      audience          = "omnisync-inventory"
    }
  }
}

# PostgreSQL access for the two services that use it.
resource "aws_vpc_security_group_ingress_rule" "database" {
  for_each = {
    identity = module.identity.instance_security_group_id
    keycloak = module.keycloak.instance_security_group_id
  }

  security_group_id            = local.database_sg
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL from ${each.key}"
}

# MariaDB access for Inventory, plus the access node for administration.
resource "aws_vpc_security_group_ingress_rule" "mariadb" {
  security_group_id            = local.mariadb_sg
  referenced_security_group_id = module.inventory.instance_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  description                  = "MariaDB from inventory"
}

resource "aws_vpc_security_group_egress_rule" "session_to_mariadb" {
  security_group_id            = local.session_sg
  referenced_security_group_id = local.mariadb_sg
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  description                  = "Administration access to MariaDB"
}

# The access node reaches the private HTTP listeners for administration.
resource "aws_vpc_security_group_egress_rule" "session_to_listeners" {
  for_each = {
    keycloak  = module.keycloak.load_balancer_security_group_id
    identity  = module.identity.load_balancer_security_group_id
    catalog   = module.catalog.load_balancer_security_group_id
    config    = module.config.load_balancer_security_group_id
    inventory = module.inventory.load_balancer_security_group_id
  }

  security_group_id            = local.session_sg
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  description                  = "Administration access to ${each.key}"
}
