locals {
  https_mode    = var.listener_protocol == "HTTPS"
  listener_port = local.https_mode ? 443 : 80
}

resource "aws_security_group" "load_balancer" {
  name        = "${var.name_prefix}-${var.service_name}-alb"
  description = "Private ${var.listener_protocol} listener for ${var.service_name}."
  vpc_id      = var.vpc_id
  tags        = var.tags
}

resource "aws_security_group" "instance" {
  name        = "${var.name_prefix}-${var.service_name}-instance"
  description = "Elastic Beanstalk instances for ${var.service_name}."
  vpc_id      = var.vpc_id
  tags        = var.tags
}

resource "aws_vpc_security_group_ingress_rule" "listener" {
  for_each = var.allowed_listener_security_groups

  security_group_id            = aws_security_group.load_balancer.id
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = local.listener_port
  to_port                      = local.listener_port
}

resource "aws_vpc_security_group_egress_rule" "load_balancer_to_instance" {
  security_group_id            = aws_security_group.load_balancer.id
  referenced_security_group_id = aws_security_group.instance.id
  ip_protocol                  = "tcp"
  from_port                    = local.listener_port
  to_port                      = local.listener_port
}

resource "aws_vpc_security_group_ingress_rule" "instance_from_load_balancer" {
  security_group_id            = aws_security_group.instance.id
  referenced_security_group_id = aws_security_group.load_balancer.id
  ip_protocol                  = "tcp"
  from_port                    = local.listener_port
  to_port                      = local.listener_port
}

resource "aws_vpc_security_group_egress_rule" "instance" {
  security_group_id = aws_security_group.instance.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_elastic_beanstalk_application" "service" {
  name        = "${var.name_prefix}-${var.service_name}"
  description = "OmniSync ${var.service_name}"
  tags        = var.tags
}

resource "aws_elastic_beanstalk_application_version" "service" {
  application = aws_elastic_beanstalk_application.service.name
  name        = var.version_label
  bucket      = var.bundle_bucket
  key         = var.bundle_key

  lifecycle {
    create_before_destroy = true
  }
}

locals {
  settings = [
    { namespace = "aws:autoscaling:launchconfiguration", name = "IamInstanceProfile", value = var.instance_profile_name },
    { namespace = "aws:autoscaling:launchconfiguration", name = "InstanceType", value = var.instance_type },
    { namespace = "aws:autoscaling:launchconfiguration", name = "SecurityGroups", value = aws_security_group.instance.id },
    { namespace = "aws:autoscaling:launchconfiguration", name = "DisableDefaultEC2SecurityGroup", value = "true" },
    { namespace = "aws:autoscaling:asg", name = "MinSize", value = tostring(var.min_instances) },
    { namespace = "aws:autoscaling:asg", name = "MaxSize", value = tostring(var.max_instances) },
    { namespace = "aws:elasticbeanstalk:environment", name = "EnvironmentType", value = "LoadBalanced" },
    { namespace = "aws:elasticbeanstalk:environment", name = "LoadBalancerType", value = "application" },
    { namespace = "aws:elasticbeanstalk:environment", name = "ServiceRole", value = var.service_role_name },
    { namespace = "aws:ec2:vpc", name = "VPCId", value = var.vpc_id },
    { namespace = "aws:ec2:vpc", name = "Subnets", value = join(",", var.private_subnet_ids) },
    { namespace = "aws:ec2:vpc", name = "AssociatePublicIpAddress", value = "false" },
    { namespace = "aws:ec2:vpc", name = "ELBScheme", value = "internal" },
    { namespace = "aws:ec2:vpc", name = "ELBSubnets", value = join(",", var.private_subnet_ids) },
    { namespace = "aws:elbv2:loadbalancer", name = "SecurityGroups", value = aws_security_group.load_balancer.id },
    { namespace = "aws:elbv2:loadbalancer", name = "ManagedSecurityGroup", value = aws_security_group.load_balancer.id },
    { namespace = "aws:elbv2:listener:default", name = "ListenerEnabled", value = local.https_mode ? "false" : "true" },
    { namespace = "aws:elbv2:listener:443", name = "ListenerEnabled", value = local.https_mode ? "true" : "false" },
    { namespace = "aws:elasticbeanstalk:environment:process:default", name = "Protocol", value = var.listener_protocol },
    { namespace = "aws:elasticbeanstalk:environment:process:default", name = "Port", value = tostring(local.listener_port) },
    { namespace = "aws:elasticbeanstalk:environment:process:default", name = "HealthCheckPath", value = "/actuator/health" },
    { namespace = "aws:elasticbeanstalk:application:environment", name = "SPRING_PROFILES_ACTIVE", value = "prod" },
    { namespace = "aws:elasticbeanstalk:application:environment", name = var.service_name == "identity-service" ? "IDENTITY_SECRET_ARN" : "CATALOG_SECRET_ARN", value = var.secret_arn },
  ]

  https_settings = local.https_mode ? [
    { namespace = "aws:elbv2:listener:443", name = "Protocol", value = "HTTPS" },
    { namespace = "aws:elbv2:listener:443", name = "SSLCertificateArns", value = var.listener_certificate_arn },
  ] : []
}

resource "aws_elastic_beanstalk_environment" "service" {
  name                = "${var.name_prefix}-${var.service_name}-env"
  application         = aws_elastic_beanstalk_application.service.name
  version_label       = aws_elastic_beanstalk_application_version.service.name
  solution_stack_name = var.solution_stack_name
  tier                = "WebServer"
  tags                = var.tags

  dynamic "setting" {
    for_each = concat(local.settings, local.https_settings)
    content {
      namespace = setting.value.namespace
      name      = setting.value.name
      value     = setting.value.value
    }
  }

  lifecycle {
    precondition {
      condition     = !local.https_mode || var.listener_certificate_arn != null
      error_message = "An ACM certificate ARN is required for the HTTPS listener."
    }
  }

  depends_on = [
    aws_vpc_security_group_egress_rule.load_balancer_to_instance,
    aws_vpc_security_group_ingress_rule.instance_from_load_balancer,
    aws_vpc_security_group_egress_rule.instance,
  ]
}

data "aws_lb" "service" {
  name = one(aws_elastic_beanstalk_environment.service.load_balancers)
}

data "aws_lb_listener" "https" {
  load_balancer_arn = data.aws_lb.service.arn
  port              = local.listener_port
}
