terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 5.100.0"
    }
  }
}

module "network" {
  source = "../../../../network"

  name_prefix = "test"
  region      = "us-east-1"
}

resource "aws_security_group" "identity" {
  name   = "test-identity"
  vpc_id = module.network.vpc_id
}

module "database" {
  source = "../../.."

  name_prefix               = "test"
  vpc_id                    = module.network.vpc_id
  private_subnet_ids        = module.network.private_subnet_ids
  master_username           = "dbadmin"
  final_snapshot_identifier = "test-final"
  allowed_source_security_groups = {
    identity = aws_security_group.identity.id
  }
}

output "private_subnet_ids" {
  value = module.network.private_subnet_ids
}
