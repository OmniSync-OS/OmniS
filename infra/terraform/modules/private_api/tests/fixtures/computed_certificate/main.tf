terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 5.100.0"
    }
  }
}

resource "aws_acm_certificate" "api" {
  domain_name       = "api.example.test"
  validation_method = "DNS"
}

module "api" {
  source = "../../.."

  name_prefix         = "test"
  vpc_id              = "vpc-test"
  private_subnet_ids  = ["subnet-a", "subnet-b"]
  api_domain          = "api.example.test"
  api_certificate_arn = aws_acm_certificate.api.arn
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

output "api_url" {
  value = module.api.api_url
}
