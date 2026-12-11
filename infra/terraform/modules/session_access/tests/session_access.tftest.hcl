mock_provider "aws" {
  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "ami-test"
    }
  }
}

variables {
  name_prefix              = "omnisync-qa"
  vpc_id                   = "vpc-test"
  private_subnet_id        = "subnet-private"
  instance_profile_name    = "example-instance-profile"
  database_security_groups = { identity = "sg-database" }
}

run "private_session_node" {
  command = apply

  assert {
    condition = (
      aws_instance.access.ami == "ami-test" &&
      aws_instance.access.subnet_id == var.private_subnet_id &&
      aws_instance.access.associate_public_ip_address == false &&
      aws_instance.access.iam_instance_profile == var.instance_profile_name &&
      toset(aws_instance.access.vpc_security_group_ids) == toset([aws_security_group.access.id]) &&
      aws_instance.access.metadata_options[0].http_tokens == "required" &&
      aws_instance.access.root_block_device[0].encrypted &&
      aws_instance.access.root_block_device[0].delete_on_termination
    )
    error_message = "The session node must be private, use IMDSv2, and have an encrypted disposable root volume."
  }

  assert {
    condition = (
      length(aws_security_group.access.ingress) == 0 &&
      aws_vpc_security_group_egress_rule.https.cidr_ipv4 == "0.0.0.0/0" &&
      aws_vpc_security_group_egress_rule.https.from_port == 443 &&
      aws_vpc_security_group_egress_rule.https.to_port == 443 &&
      aws_vpc_security_group_egress_rule.postgres["identity"].referenced_security_group_id == "sg-database" &&
      aws_vpc_security_group_egress_rule.postgres["identity"].from_port == 5432 &&
      aws_vpc_security_group_egress_rule.postgres["identity"].to_port == 5432
    )
    error_message = "The node must have no inbound rules and only the configured HTTPS and PostgreSQL egress rules."
  }
}

run "no_database_access_by_default" {
  command = plan

  variables {
    database_security_groups = {}
  }

  assert {
    condition     = length(aws_vpc_security_group_egress_rule.postgres) == 0
    error_message = "Database egress must be explicitly configured."
  }
}
