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
      aws_db_instance.inventory.publicly_accessible == false &&
      aws_db_instance.inventory.storage_encrypted &&
      aws_db_instance.inventory.manage_master_user_password &&
      aws_db_instance.inventory.deletion_protection &&
      !aws_db_instance.inventory.skip_final_snapshot &&
      aws_db_instance.inventory.backup_retention_period == 1
    )
    error_message = "The database must be private, encrypted and protected, with an RDS-managed password and backups."
  }

  assert {
    condition = (
      toset(aws_db_subnet_group.this.subnet_ids) == toset(var.private_subnet_ids) &&
      length(aws_security_group_rule.mariadb_from_clients) == 0
    )
    error_message = "The database must use the supplied subnets and admit no clients by default."
  }
}

run "only_explicit_security_groups_can_connect" {
  command = apply

  variables {
    allowed_source_security_groups = {
      inventory = "sg-inventory"
      bastion   = "sg-bastion"
    }
  }

  assert {
    condition = (
      length(aws_security_group_rule.mariadb_from_clients) == 2 &&
      alltrue([
        for name, rule in aws_security_group_rule.mariadb_from_clients :
        rule.source_security_group_id == var.allowed_source_security_groups[name] &&
        rule.security_group_id == aws_security_group.database.id &&
        rule.from_port == 3306 && rule.to_port == 3306 && rule.protocol == "tcp"
      ])
    )
    error_message = "Each ingress rule must permit only the named security group on the MariaDB port."
  }
}

run "rejects_duplicate_subnets" {
  command = plan

  variables {
    private_subnet_ids = ["subnet-a", "subnet-a"]
  }

  expect_failures = [var.private_subnet_ids]
}

run "mariadb_requires_tls" {
  command = apply

  assert {
    condition = (
      aws_db_instance.inventory.engine == "mariadb" &&
      aws_db_instance.inventory.db_name == "inventory_db" &&
      aws_db_parameter_group.tls.family == "mariadb11.4" &&
      one([for p in aws_db_parameter_group.tls.parameter : p.value if p.name == "require_secure_transport"]) == "1"
    )
    error_message = "Inventory must use MariaDB with TLS required."
  }
}
