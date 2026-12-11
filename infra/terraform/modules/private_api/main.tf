locals {
  custom_domain_configured = (
    try(length(trimspace(var.api_domain)) > 0, false) &&
    try(length(trimspace(var.api_certificate_arn)) > 0, false)
  )

  routes = {
    "ANY /api/v1/tenants"                   = "identity"
    "ANY /api/v1/tenants/{proxy+}"          = "identity"
    "ANY /api/v1/catalog/products"          = "catalog"
    "ANY /api/v1/catalog/products/{proxy+}" = "catalog"
  }
}

resource "aws_security_group" "vpc_link" {
  name        = "${var.name_prefix}-api-link"
  description = "Egress to the private service load balancers."
  vpc_id      = var.vpc_id
  tags        = var.tags
}

resource "aws_vpc_security_group_egress_rule" "to_service" {
  for_each = var.services

  security_group_id            = aws_security_group.vpc_link.id
  referenced_security_group_id = each.value.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_apigatewayv2_vpc_link" "this" {
  name               = "${var.name_prefix}-api-link"
  subnet_ids         = var.private_subnet_ids
  security_group_ids = [aws_security_group.vpc_link.id]
  tags               = var.tags
}

resource "aws_apigatewayv2_api" "this" {
  name                         = "${var.name_prefix}-api"
  protocol_type                = "HTTP"
  disable_execute_api_endpoint = !var.use_execute_api_endpoint
  tags                         = var.tags

  lifecycle {
    precondition {
      condition     = var.use_execute_api_endpoint || local.custom_domain_configured
      error_message = "A custom API domain and certificate ARN are required unless the AWS endpoint is enabled."
    }
  }
}

resource "aws_apigatewayv2_authorizer" "jwt" {
  for_each = var.services

  api_id           = aws_apigatewayv2_api.this.id
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]
  name             = "${each.key}-jwt"

  jwt_configuration {
    audience = [each.value.audience]
    issuer   = var.jwt_issuer
  }
}

resource "aws_apigatewayv2_integration" "service" {
  for_each = var.services

  api_id                 = aws_apigatewayv2_api.this.id
  integration_type       = "HTTP_PROXY"
  integration_method     = "ANY"
  connection_type        = "VPC_LINK"
  connection_id          = aws_apigatewayv2_vpc_link.this.id
  integration_uri        = each.value.listener_arn
  payload_format_version = "1.0"
  request_parameters = {
    "overwrite:path" = "$request.path"
  }

  tls_config {
    server_name_to_verify = each.value.tls_server_name
  }
}

resource "aws_apigatewayv2_route" "service" {
  for_each = local.routes

  api_id             = aws_apigatewayv2_api.this.id
  route_key          = each.key
  target             = "integrations/${aws_apigatewayv2_integration.service[each.value].id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.jwt[each.value].id
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.this.id
  name        = "$default"
  auto_deploy = true
  tags        = var.tags

  default_route_settings {
    throttling_rate_limit  = var.throttle_rate_limit
    throttling_burst_limit = var.throttle_burst_limit
  }
}

resource "aws_apigatewayv2_domain_name" "this" {
  count = var.use_execute_api_endpoint ? 0 : 1

  domain_name = var.api_domain
  tags        = var.tags

  domain_name_configuration {
    certificate_arn = var.api_certificate_arn
    endpoint_type   = "REGIONAL"
    security_policy = "TLS_1_2"
  }
}

resource "aws_apigatewayv2_api_mapping" "this" {
  count = var.use_execute_api_endpoint ? 0 : 1

  api_id      = aws_apigatewayv2_api.this.id
  domain_name = aws_apigatewayv2_domain_name.this[0].id
  stage       = aws_apigatewayv2_stage.default.id
}

moved {
  from = aws_apigatewayv2_domain_name.this
  to   = aws_apigatewayv2_domain_name.this[0]
}

moved {
  from = aws_apigatewayv2_api_mapping.this
  to   = aws_apigatewayv2_api_mapping.this[0]
}
