locals {
  custom_domain_configured = (
    try(length(trimspace(var.api_domain)) > 0, false) &&
    try(length(trimspace(var.api_certificate_arn)) > 0, false)
  )

  https_backend = var.backend_protocol == "HTTPS"
  backend_port  = local.https_backend ? 443 : 80

  # Without an explicit issuer, Keycloak is published by this same API.
  jwt_issuer = coalesce(
    var.jwt_issuer,
    "https://${aws_apigatewayv2_api.this.id}.execute-api.${data.aws_region.current.name}.amazonaws.com/realms/${var.keycloak_realm}"
  )

  all_routes = {
    "ANY /api/v1/tenants"                   = "identity"
    "ANY /api/v1/tenants/{proxy+}"          = "identity"
    "ANY /api/v1/catalog/products"          = "catalog"
    "ANY /api/v1/catalog/products/{proxy+}" = "catalog"
    "ANY /api/v1/config/settings"           = "config"
    "ANY /api/v1/config/settings/{proxy+}"  = "config"
    "ANY /api/v1/inventory/stock"           = "inventory"
    "ANY /api/v1/inventory/stock/{proxy+}"  = "inventory"
  }

  routes = { for key, service in local.all_routes : key => service if contains(keys(var.services), service) }

  keycloak_routes = var.identity_provider == null ? [] : [
    "ANY /realms/${var.keycloak_realm}/{proxy+}",
    "ANY /resources/{proxy+}",
  ]
}

data "aws_region" "current" {}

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
  from_port                    = local.backend_port
  to_port                      = local.backend_port
}

resource "aws_vpc_security_group_egress_rule" "to_identity_provider" {
  count = var.identity_provider == null ? 0 : 1

  security_group_id            = aws_security_group.vpc_link.id
  referenced_security_group_id = var.identity_provider.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = local.backend_port
  to_port                      = local.backend_port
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

    precondition {
      condition     = !local.https_backend || alltrue([for service in var.services : service.tls_server_name != null])
      error_message = "Every service needs a TLS server name when the backend protocol is HTTPS."
    }
  }
}

resource "aws_apigatewayv2_authorizer" "jwt" {
  for_each = var.enable_jwt_authorizers ? var.services : {}

  api_id           = aws_apigatewayv2_api.this.id
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]
  name             = "${each.key}-jwt"

  jwt_configuration {
    audience = [each.value.audience]
    issuer   = local.jwt_issuer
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

  dynamic "tls_config" {
    for_each = local.https_backend ? [each.value.tls_server_name] : []

    content {
      server_name_to_verify = tls_config.value
    }
  }
}

resource "aws_apigatewayv2_integration" "identity_provider" {
  count = var.identity_provider == null ? 0 : 1

  api_id                 = aws_apigatewayv2_api.this.id
  integration_type       = "HTTP_PROXY"
  integration_method     = "ANY"
  connection_type        = "VPC_LINK"
  connection_id          = aws_apigatewayv2_vpc_link.this.id
  integration_uri        = var.identity_provider.listener_arn
  payload_format_version = "1.0"
  request_parameters = {
    "overwrite:path" = "$request.path"
  }

  dynamic "tls_config" {
    for_each = local.https_backend ? [var.identity_provider.tls_server_name] : []

    content {
      server_name_to_verify = tls_config.value
    }
  }
}

resource "aws_apigatewayv2_route" "identity_provider" {
  for_each = toset(local.keycloak_routes)

  api_id             = aws_apigatewayv2_api.this.id
  route_key          = each.value
  target             = "integrations/${aws_apigatewayv2_integration.identity_provider[0].id}"
  authorization_type = "NONE"
}

resource "aws_apigatewayv2_route" "service" {
  for_each = var.enable_jwt_authorizers ? local.routes : {}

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
