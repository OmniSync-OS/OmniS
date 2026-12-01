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
