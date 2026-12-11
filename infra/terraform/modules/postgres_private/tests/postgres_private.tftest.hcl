mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b"]
    }
  }

  mock_resource "aws_db_instance" {
    defaults = {
      master_user_secret = [{
        secret_arn    = "arn:aws:secretsmanager:us-east-1:123456789012:secret:test"
        secret_status = "active"
        kms_key_id    = "test"
      }]
    }
  }
}

variables {
  name_prefix               = "test"
  vpc_id                    = "vpc-test"
  private_subnet_ids        = ["subnet-a", "subnet-b"]
  master_username           = "dbadmin"
  final_snapshot_identifier = "test-final"
}

run "secure_defaults_without_clients" {
  command = apply

  assert {
    condition = (
      aws_db_instance.identity.publicly_accessible == false &&
      aws_db_instance.identity.storage_encrypted &&
      aws_db_instance.identity.manage_master_user_password &&
      aws_db_instance.identity.deletion_protection &&
      !aws_db_instance.identity.skip_final_snapshot &&
      aws_db_instance.identity.backup_retention_period == 1
    )
    error_message = "The database must be private, encrypted and protected, with an RDS-managed password and backups."
  }

  assert {
    condition = (
      toset(aws_db_subnet_group.this.subnet_ids) == toset(var.private_subnet_ids) &&
      length(aws_security_group_rule.postgres_from_clients) == 0
    )
    error_message = "The database must use the supplied subnets and admit no clients by default."
  }
}

run "only_explicit_security_groups_can_connect" {
  command = apply

  variables {
    allowed_source_security_groups = {
      identity = "sg-identity"
      bastion  = "sg-bastion"
    }
  }

  assert {
    condition = (
      length(aws_security_group_rule.postgres_from_clients) == 2 &&
      alltrue([
        for name, rule in aws_security_group_rule.postgres_from_clients :
        rule.source_security_group_id == var.allowed_source_security_groups[name] &&
        rule.security_group_id == aws_security_group.database.id &&
        rule.from_port == 5432 && rule.to_port == 5432 && rule.protocol == "tcp"
      ])
    )
    error_message = "Each ingress rule must permit only the named security group on the PostgreSQL port."
  }
}

run "rejects_duplicate_subnets" {
  command = plan

  variables {
    private_subnet_ids = ["subnet-a", "subnet-a"]
  }

  expect_failures = [var.private_subnet_ids]
}

run "plans_with_new_network_and_security_groups" {
  command = plan

  module {
    source = "./tests/fixtures/composition"
  }

  assert {
    condition     = length(output.private_subnet_ids) == 2
    error_message = "The database module must plan with subnets and client security groups created in the same configuration."
  }
}
