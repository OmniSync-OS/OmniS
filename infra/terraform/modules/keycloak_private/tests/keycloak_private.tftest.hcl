mock_provider "aws" {
  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "ami-0123456789abcdef0"
    }
  }

  mock_resource "aws_lb" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/test/0123456789abcdef"
    }
  }

  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/test/0123456789abcdef"
    }
  }

  mock_resource "aws_lb_listener" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/test/0123456789abcdef/0123456789abcdef"
    }
  }
}

variables {
  name_prefix                      = "omnisync-qa"
  vpc_id                           = "vpc-test"
  private_subnet_ids               = ["subnet-a", "subnet-b"]
  instance_profile_name            = "example-instance-profile"
  secret_arn                       = "arn:aws:secretsmanager:us-east-1:123456789012:secret:omnisync-qa/keycloak-AbCdEf"
  database_security_group_id       = "sg-database"
  allowed_listener_security_groups = { api = "sg-api" }
}

run "private_keycloak_without_secret_values" {
  command = apply

  assert {
    condition = (
      aws_instance.keycloak.associate_public_ip_address == false &&
      aws_instance.keycloak.subnet_id == "subnet-a" &&
      aws_instance.keycloak.metadata_options[0].http_tokens == "required" &&
      aws_instance.keycloak.root_block_device[0].encrypted &&
      aws_lb.keycloak.internal &&
      aws_lb_listener.http.port == 80 &&
      aws_vpc_security_group_ingress_rule.listener["api"].referenced_security_group_id == "sg-api" &&
      aws_vpc_security_group_ingress_rule.listener["api"].from_port == 80 &&
      aws_vpc_security_group_egress_rule.instance_database.referenced_security_group_id == "sg-database" &&
      aws_vpc_security_group_egress_rule.instance_database.from_port == 5432
    )
    error_message = "Keycloak must be private, reachable only from approved groups, and talk to PostgreSQL only."
  }

  assert {
    condition = (
      strcontains(aws_instance.keycloak.user_data, var.secret_arn) &&
      strcontains(aws_instance.keycloak.user_data, "sha256sum -c") &&
      strcontains(aws_instance.keycloak.user_data, "sslmode=verify-full") &&
      !strcontains(aws_instance.keycloak.user_data, "PASSWORD=changeit")
    )
    error_message = "User data must reference the secret ARN and verify the database certificate without embedding credentials."
  }
}

run "rejects_a_secret_value_instead_of_an_arn" {
  command = plan

  variables {
    secret_arn = "not-an-arn"
  }

  expect_failures = [var.secret_arn]
}

run "configures_public_https_hostname" {
  command = plan

  variables {
    public_base_url = "https://api.example.test"
  }

  assert {
    condition     = strcontains(aws_instance.keycloak.user_data, "KC_HOSTNAME=https://api.example.test")
    error_message = "Keycloak must publish HTTPS issuer and JWKS URLs through the public API."
  }
}
