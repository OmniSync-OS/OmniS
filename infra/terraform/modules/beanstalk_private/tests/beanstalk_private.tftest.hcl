mock_provider "aws" {
  mock_resource "aws_elastic_beanstalk_environment" {
    defaults = {
      load_balancers = ["arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/example-alb/0123456789abcdef"]
    }
  }
}

variables {
  name_prefix                      = "omnisync-qa"
  service_name                     = "identity-service"
  vpc_id                           = "vpc-test"
  private_subnet_ids               = ["subnet-a", "subnet-b"]
  allowed_listener_security_groups = { api = "sg-api" }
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

run "private_https_environment" {
  command = apply

  assert {
    condition = alltrue([
      for setting in [
        { namespace = "aws:ec2:vpc", name = "AssociatePublicIpAddress", value = "false" },
        { namespace = "aws:ec2:vpc", name = "ELBScheme", value = "internal" },
        { namespace = "aws:ec2:vpc", name = "Subnets", value = "subnet-a,subnet-b" },
        { namespace = "aws:ec2:vpc", name = "ELBSubnets", value = "subnet-a,subnet-b" },
        { namespace = "aws:autoscaling:launchconfiguration", name = "DisableDefaultEC2SecurityGroup", value = "true" },
        { namespace = "aws:elasticbeanstalk:environment", name = "EnvironmentType", value = "LoadBalanced" },
        { namespace = "aws:elasticbeanstalk:environment", name = "LoadBalancerType", value = "application" },
        { namespace = "aws:elbv2:listener:default", name = "ListenerEnabled", value = "false" },
        { namespace = "aws:elbv2:listener:443", name = "ListenerEnabled", value = "true" },
        { namespace = "aws:elbv2:listener:443", name = "Protocol", value = "HTTPS" },
        { namespace = "aws:elbv2:listener:443", name = "SSLCertificateArns", value = var.listener_certificate_arn },
        { namespace = "aws:elbv2:loadbalancer", name = "SecurityGroups", value = aws_security_group.load_balancer.id },
        { namespace = "aws:autoscaling:launchconfiguration", name = "SecurityGroups", value = aws_security_group.instance.id },
        { namespace = "aws:elasticbeanstalk:environment:process:default", name = "Protocol", value = "HTTPS" },
        { namespace = "aws:elasticbeanstalk:environment:process:default", name = "Port", value = "443" },
        { namespace = "aws:elasticbeanstalk:environment:process:default", name = "HealthCheckPath", value = "/actuator/health" },
        { namespace = "aws:elasticbeanstalk:application:environment", name = "SPRING_PROFILES_ACTIVE", value = "prod" },
        { namespace = "aws:elasticbeanstalk:application:environment", name = "IDENTITY_SECRET_ARN", value = var.secret_arn },
      ] :
      anytrue([
        for configured in aws_elastic_beanstalk_environment.service.setting :
        configured.namespace == setting.namespace && configured.name == setting.name && configured.value == setting.value
      ])
    ])
    error_message = "The environment must use private subnets, a private HTTPS ALB and the production profile."
  }

  assert {
    condition = (
      length(aws_vpc_security_group_ingress_rule.listener) == 1 &&
      aws_vpc_security_group_ingress_rule.listener["api"].referenced_security_group_id == "sg-api" &&
      aws_vpc_security_group_ingress_rule.listener["api"].from_port == 443 &&
      aws_vpc_security_group_ingress_rule.listener["api"].to_port == 443 &&
      aws_vpc_security_group_ingress_rule.listener["api"].ip_protocol == "tcp" &&
      aws_vpc_security_group_egress_rule.load_balancer_to_instance.referenced_security_group_id == aws_security_group.instance.id &&
      aws_vpc_security_group_egress_rule.load_balancer_to_instance.from_port == 443 &&
      aws_vpc_security_group_egress_rule.load_balancer_to_instance.to_port == 443 &&
      aws_vpc_security_group_ingress_rule.instance_from_load_balancer.referenced_security_group_id == aws_security_group.load_balancer.id &&
      aws_vpc_security_group_ingress_rule.instance_from_load_balancer.from_port == 443 &&
      aws_vpc_security_group_ingress_rule.instance_from_load_balancer.to_port == 443 &&
      aws_elastic_beanstalk_environment.service.version_label == var.version_label &&
      aws_elastic_beanstalk_application_version.service.bucket == var.bundle_bucket &&
      aws_elastic_beanstalk_application_version.service.key == var.bundle_key
    )
    error_message = "Only approved security groups should reach the listener, and the environment must use the specified application version."
  }
}

run "catalog_receives_its_own_secret_arn" {
  command = plan

  variables {
    service_name = "catalog-service"
    secret_arn   = "arn:aws:secretsmanager:us-east-1:123456789012:secret:omnisync-qa-catalog-example"
  }

  assert {
    condition = anytrue([
      for setting in aws_elastic_beanstalk_environment.service.setting :
      setting.namespace == "aws:elasticbeanstalk:application:environment" &&
      setting.name == "CATALOG_SECRET_ARN" && setting.value == var.secret_arn
    ])
    error_message = "Catalog must receive the ARN for its own environment-specific secret."
  }
}

run "config_receives_its_own_secret_arn" {
  command = plan

  variables {
    service_name = "config-service"
  }

  assert {
    condition = anytrue([
      for setting in aws_elastic_beanstalk_environment.service.setting :
      setting.name == "CONFIG_SECRET_ARN" && setting.value == var.secret_arn
    ])
    error_message = "Config must receive CONFIG_SECRET_ARN."
  }
}

run "inventory_receives_its_own_secret_arn" {
  command = plan

  variables {
    service_name = "inventory-service"
  }

  assert {
    condition = anytrue([
      for setting in aws_elastic_beanstalk_environment.service.setting :
      setting.name == "INVENTORY_SECRET_ARN" && setting.value == var.secret_arn
    ])
    error_message = "Inventory must receive INVENTORY_SECRET_ARN."
  }
}

run "order_receives_its_own_secret_arn" {
  command = plan

  variables {
    service_name = "order-service"
  }

  assert {
    condition = anytrue([
      for setting in aws_elastic_beanstalk_environment.service.setting :
      setting.name == "ORDER_SECRET_ARN" && setting.value == var.secret_arn
    ])
    error_message = "Order must receive ORDER_SECRET_ARN."
  }
}

run "listener_denies_unconfigured_sources" {
  command = plan

  variables {
    allowed_listener_security_groups = {}
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.listener) == 0
    error_message = "The listener must not permit ingress until sources are explicitly configured."
  }
}

run "rejects_invalid_scaling" {
  command = plan

  variables {
    min_instances = 2
    max_instances = 1
  }

  expect_failures = [var.max_instances]
}

run "composes_with_api_gateway" {
  command = apply

  module {
    source = "./tests/fixtures/composition"
  }

  assert {
    condition     = output.service_count == 2
    error_message = "Both service environments must compose with the API Gateway module without dependency cycles."
  }
}

run "composes_private_demo_with_catalog_to_identity_access" {
  command = apply

  module {
    source = "./tests/fixtures/private_demo"
  }

  assert {
    condition = (
      length(output.identity_listener_sources) == 2 &&
      output.identity_listener_sources.demo == "sg-demo" &&
      output.identity_listener_sources.catalog == output.catalog_instance_security_group_id &&
      length(output.catalog_listener_sources) == 1 &&
      output.catalog_listener_sources.demo == "sg-demo"
    )
    error_message = "The demo node must reach both listeners, and only Catalog must additionally reach Identity."
  }
}

run "http_listener_for_qa_without_a_certificate" {
  command = apply

  variables {
    listener_protocol        = "HTTP"
    listener_certificate_arn = null
  }

  assert {
    condition = alltrue([
      for setting in [
        { namespace = "aws:elbv2:listener:default", name = "ListenerEnabled", value = "true" },
        { namespace = "aws:elbv2:listener:443", name = "ListenerEnabled", value = "false" },
        { namespace = "aws:elasticbeanstalk:environment:process:default", name = "Protocol", value = "HTTP" },
        { namespace = "aws:elasticbeanstalk:environment:process:default", name = "Port", value = "80" },
      ] :
      anytrue([
        for configured in aws_elastic_beanstalk_environment.service.setting :
        configured.namespace == setting.namespace && configured.name == setting.name && configured.value == setting.value
      ])
      ]) && alltrue([
      for configured in aws_elastic_beanstalk_environment.service.setting : configured.name != "SSLCertificateArns"
    ]) && aws_vpc_security_group_ingress_rule.listener["api"].from_port == 80
    error_message = "The QA HTTP mode must use the default listener on port 80 and no certificate."
  }
}
