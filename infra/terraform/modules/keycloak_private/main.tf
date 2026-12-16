data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_security_group" "load_balancer" {
  name        = "${var.name_prefix}-keycloak-alb"
  description = "Private HTTP listener for Keycloak."
  vpc_id      = var.vpc_id
  tags        = var.tags
}

resource "aws_security_group" "instance" {
  name        = "${var.name_prefix}-keycloak-instance"
  description = "Keycloak instance."
  vpc_id      = var.vpc_id
  tags        = var.tags
}

resource "aws_vpc_security_group_ingress_rule" "listener" {
  for_each = var.allowed_listener_security_groups

  security_group_id            = aws_security_group.load_balancer.id
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_vpc_security_group_egress_rule" "load_balancer_to_instance" {
  security_group_id            = aws_security_group.load_balancer.id
  referenced_security_group_id = aws_security_group.instance.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_vpc_security_group_ingress_rule" "instance_from_load_balancer" {
  security_group_id            = aws_security_group.instance.id
  referenced_security_group_id = aws_security_group.load_balancer.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_vpc_security_group_egress_rule" "instance_https" {
  security_group_id = aws_security_group.instance.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "Image registry, package repositories, Secrets Manager and the RDS truststore."
}

resource "aws_vpc_security_group_egress_rule" "instance_database" {
  security_group_id            = aws_security_group.instance.id
  referenced_security_group_id = var.database_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_instance" "keycloak" {
  ami                         = data.aws_ssm_parameter.al2023_ami.value
  instance_type               = var.instance_type
  subnet_id                   = var.private_subnet_ids[0]
  vpc_security_group_ids      = [aws_security_group.instance.id]
  iam_instance_profile        = var.instance_profile_name
  associate_public_ip_address = false
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    region          = var.region
    secret_arn      = var.secret_arn
    image           = var.keycloak_image
    public_base_url = var.public_base_url
  })

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    encrypted             = true
    volume_type           = "gp3"
    volume_size           = 16
    delete_on_termination = true
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-keycloak"
  })

  # The AMI comes from the "latest" SSM parameter; a new release must not
  # replace a running Keycloak host. Change user_data to force a rebuild.
  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_lb" "keycloak" {
  name               = "${var.name_prefix}-keycloak"
  internal           = true
  load_balancer_type = "application"
  security_groups    = [aws_security_group.load_balancer.id]
  subnets            = var.private_subnet_ids
  tags               = var.tags
}

resource "aws_lb_target_group" "keycloak" {
  name     = "${var.name_prefix}-keycloak"
  vpc_id   = var.vpc_id
  port     = 8080
  protocol = "HTTP"
  tags     = var.tags

  health_check {
    path    = "/realms/master"
    matcher = "200"
  }
}

resource "aws_lb_target_group_attachment" "keycloak" {
  target_group_arn = aws_lb_target_group.keycloak.arn
  target_id        = aws_instance.keycloak.id
  port             = 8080
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.keycloak.arn
  port              = 80
  protocol          = "HTTP"
  tags              = var.tags

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.keycloak.arn
  }
}
