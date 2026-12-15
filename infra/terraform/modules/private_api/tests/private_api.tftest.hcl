mock_provider "aws" {}

variables {
  name_prefix         = "test"
  vpc_id              = "vpc-test"
  private_subnet_ids  = ["subnet-a", "subnet-b"]
  api_domain          = "api.example.test"
  api_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/test"
  jwt_issuer          = "https://auth.example.test/realms/omnisync"
  services = {
    identity = {
      listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/identity/a/b"
      security_group_id = "sg-identity"
      tls_server_name   = "identity.example.test"
      audience          = "omnisync-identity"
    }
    catalog = {
      listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/catalog/a/b"
      security_group_id = "sg-catalog"
      tls_server_name   = "catalog.example.test"
      audience          = "omnisync-catalog"
    }
  }
}

run "private_routing_and_separate_audiences" {
  command = apply

  assert {
    condition = (
      aws_apigatewayv2_api.this.disable_execute_api_endpoint &&
      toset(aws_apigatewayv2_vpc_link.this.subnet_ids) == toset(var.private_subnet_ids) &&
      length(aws_apigatewayv2_route.service) == 4 &&
      toset(keys(aws_apigatewayv2_route.service)) == toset([
        "ANY /api/v1/tenants", "ANY /api/v1/tenants/{proxy+}",
        "ANY /api/v1/catalog/products", "ANY /api/v1/catalog/products/{proxy+}"
      ])
    )
    error_message = "Only the intended API routes should be exposed through the custom domain and private VPC link."
  }

  assert {
    condition = alltrue([
      for name, integration in aws_apigatewayv2_integration.service :
      integration.connection_type == "VPC_LINK" &&
      integration.connection_id == aws_apigatewayv2_vpc_link.this.id &&
      integration.integration_uri == var.services[name].listener_arn &&
      integration.tls_config[0].server_name_to_verify == var.services[name].tls_server_name &&
      integration.request_parameters["overwrite:path"] == "$request.path" &&
      toset(aws_apigatewayv2_authorizer.jwt[name].jwt_configuration[0].audience) == toset([var.services[name].audience])
    ])
    error_message = "Each service needs a private TLS integration and its own JWT audience."
  }

  assert {
    condition = alltrue([
      for route, service in {
        "ANY /api/v1/tenants"                   = "identity"
        "ANY /api/v1/tenants/{proxy+}"          = "identity"
        "ANY /api/v1/catalog/products"          = "catalog"
        "ANY /api/v1/catalog/products/{proxy+}" = "catalog"
      } :
      aws_apigatewayv2_route.service[route].authorization_type == "JWT" &&
      aws_apigatewayv2_route.service[route].authorizer_id == aws_apigatewayv2_authorizer.jwt[service].id &&
      aws_apigatewayv2_route.service[route].target == "integrations/${aws_apigatewayv2_integration.service[service].id}"
    ])
    error_message = "Every route must use the corresponding service integration and authorizer."
  }

  assert {
    condition = alltrue([
      for name, rule in aws_vpc_security_group_egress_rule.to_service :
      rule.referenced_security_group_id == var.services[name].security_group_id &&
      rule.from_port == 443 && rule.to_port == 443 && rule.ip_protocol == "tcp"
    ])
    error_message = "The VPC link must have egress only to the service security groups on TCP 443."
  }
}

run "rejects_http_issuer" {
  command = plan

  variables {
    jwt_issuer = "http://auth.example.test/realms/omnisync"
  }

  expect_failures = [var.jwt_issuer]
}

run "temporary_aws_endpoint_keeps_private_jwt_integrations" {
  command = apply

  variables {
    use_execute_api_endpoint = true
    api_domain               = null
    api_certificate_arn      = null
  }

  assert {
    condition = (
      !aws_apigatewayv2_api.this.disable_execute_api_endpoint &&
      length(aws_apigatewayv2_domain_name.this) == 0 &&
      length(aws_apigatewayv2_api_mapping.this) == 0 &&
      output.api_url == aws_apigatewayv2_api.this.api_endpoint &&
      output.regional_domain_name == null &&
      output.regional_hosted_zone_id == null &&
      alltrue([for route in aws_apigatewayv2_route.service : route.authorization_type == "JWT"]) &&
      alltrue([for integration in aws_apigatewayv2_integration.service : integration.connection_type == "VPC_LINK" && length(integration.tls_config) == 1])
    )
    error_message = "The AWS endpoint must retain JWT authorization and TLS private integrations without creating a custom domain."
  }
}

run "custom_domain_requires_certificate" {
  command = plan

  variables {
    api_certificate_arn = ""
  }

  expect_failures = [aws_apigatewayv2_api.this]
}

run "custom_domain_accepts_certificate_computed_during_apply" {
  command = plan

  module {
    source = "./tests/fixtures/computed_certificate"
  }

  assert {
    condition     = output.api_url == "https://api.example.test"
    error_message = "A certificate ARN computed during apply must not prevent planning the custom domain."
  }
}

run "http_backend_publishes_keycloak_and_derives_the_issuer" {
  command = apply

  variables {
    api_domain               = null
    api_certificate_arn      = null
    use_execute_api_endpoint = true
    jwt_issuer               = null
    backend_protocol         = "HTTP"
    identity_provider = {
      listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/keycloak/a/b"
      security_group_id = "sg-keycloak"
    }
    services = {
      identity = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/identity/a/b"
        security_group_id = "sg-identity"
        audience          = "omnisync-identity"
      }
      catalog = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/catalog/a/b"
        security_group_id = "sg-catalog"
        audience          = "omnisync-catalog"
      }
    }
  }

  assert {
    condition = (
      toset(keys(aws_apigatewayv2_route.identity_provider)) == toset(["ANY /realms/omnisync/{proxy+}", "ANY /resources/{proxy+}"]) &&
      alltrue([for route in aws_apigatewayv2_route.identity_provider : route.authorization_type == "NONE"]) &&
      length(aws_vpc_security_group_egress_rule.to_identity_provider) == 1 &&
      alltrue([for rule in aws_vpc_security_group_egress_rule.to_service : rule.from_port == 80 && rule.to_port == 80]) &&
      alltrue([for integration in aws_apigatewayv2_integration.service : length(integration.tls_config) == 0]) &&
      alltrue([
        for parameter in keys(aws_apigatewayv2_integration.identity_provider[0].request_parameters) :
        !startswith(lower(parameter), "overwrite:header.x-forwarded-")
      ]) &&
      endswith(local.jwt_issuer, "/realms/omnisync") &&
      startswith(local.jwt_issuer, "https://")
    )
    error_message = "The HTTP backend must expose only the Keycloak realm and resource paths and derive an HTTPS issuer."
  }
}

run "keycloak_only_until_oidc_discovery_is_ready" {
  command = apply

  variables {
    api_domain               = null
    api_certificate_arn      = null
    use_execute_api_endpoint = true
    jwt_issuer               = null
    backend_protocol         = "HTTP"
    enable_jwt_authorizers   = false
    identity_provider = {
      listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/keycloak/a/b"
      security_group_id = "sg-keycloak"
    }
  }

  assert {
    condition = (
      length(aws_apigatewayv2_authorizer.jwt) == 0 &&
      length(aws_apigatewayv2_route.service) == 0 &&
      length(aws_apigatewayv2_route.identity_provider) == 2
    )
    error_message = "Service APIs must remain unpublished until the Keycloak OIDC discovery endpoint is ready."
  }
}

run "config_gets_its_own_routes_and_audience" {
  command = apply

  variables {
    services = {
      identity = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/identity/a/b"
        security_group_id = "sg-identity"
        audience          = "omnisync-identity"
      }
      catalog = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/catalog/a/b"
        security_group_id = "sg-catalog"
        audience          = "omnisync-catalog"
      }
      config = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/config/a/b"
        security_group_id = "sg-config"
        audience          = "omnisync-config"
      }
    }
    backend_protocol         = "HTTP"
    use_execute_api_endpoint = true
  }

  assert {
    condition = (
      aws_apigatewayv2_route.service["ANY /api/v1/config/settings"].authorization_type == "JWT" &&
      aws_apigatewayv2_route.service["ANY /api/v1/config/settings/{proxy+}"].authorization_type == "JWT" &&
      toset(aws_apigatewayv2_authorizer.jwt["config"].jwt_configuration[0].audience) == toset(["omnisync-config"])
    )
    error_message = "Config routes must require a token for the Config audience."
  }
}

run "inventory_gets_its_own_routes_and_audience" {
  command = apply

  variables {
    services = {
      identity = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/identity/a/b"
        security_group_id = "sg-identity"
        audience          = "omnisync-identity"
      }
      catalog = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/catalog/a/b"
        security_group_id = "sg-catalog"
        audience          = "omnisync-catalog"
      }
      inventory = {
        listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/inventory/a/b"
        security_group_id = "sg-inventory"
        audience          = "omnisync-inventory"
      }
    }
    backend_protocol         = "HTTP"
    use_execute_api_endpoint = true
  }

  assert {
    condition = (
      aws_apigatewayv2_route.service["ANY /api/v1/inventory/stock"].authorization_type == "JWT" &&
      aws_apigatewayv2_route.service["ANY /api/v1/inventory/stock/{proxy+}"].authorization_type == "JWT" &&
      toset(aws_apigatewayv2_authorizer.jwt["inventory"].jwt_configuration[0].audience) == toset(["omnisync-inventory"])
    )
    error_message = "Inventory routes must require a token for the Inventory audience."
  }
}
