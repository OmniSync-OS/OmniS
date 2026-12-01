mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b"]
    }
  }
}

variables {
  name_prefix = "test"
  region      = "us-east-1"
}

run "private_subnets_without_nat_by_default" {
  command = apply

  assert {
    condition     = length(aws_subnet.private) == 2 && alltrue([for subnet in aws_subnet.private : !subnet.map_public_ip_on_launch])
    error_message = "Private subnets must not automatically assign public IPs."
  }

  assert {
    condition     = length(aws_route_table_association.private) == 2 && length(aws_nat_gateway.this) == 0 && length(aws_route.private_egress) == 0
    error_message = "Both private subnets need a private route table, without NAT by default."
  }

  assert {
    condition = alltrue([
      for i in range(2) :
      aws_route_table_association.private[i].subnet_id == aws_subnet.private[i].id &&
      aws_route_table_association.private[i].route_table_id == aws_route_table.private.id &&
      aws_subnet.private[i].availability_zone == aws_subnet.public[i].availability_zone
    ])
    error_message = "Each private subnet must use the private route table and match a public subnet's AZ."
  }
}

run "nat_egress_requires_explicit_opt_in" {
  command = apply

  variables {
    enable_nat_gateway = true
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 1 && length(aws_eip.nat) == 1 && length(aws_route.private_egress) == 1
    error_message = "Enabling egress must create one NAT gateway, one EIP and one private default route."
  }

  assert {
    condition = (
      aws_route.private_egress[0].destination_cidr_block == "0.0.0.0/0" &&
      aws_route.private_egress[0].route_table_id == aws_route_table.private.id &&
      aws_route.private_egress[0].nat_gateway_id == aws_nat_gateway.this[0].id &&
      aws_nat_gateway.this[0].subnet_id == aws_subnet.public[0].id &&
      aws_nat_gateway.this[0].allocation_id == aws_eip.nat[0].id
    )
    error_message = "The private default route must use the NAT gateway in a public subnet."
  }
}

run "rejects_a_single_private_subnet" {
  command = plan

  variables {
    private_subnet_cidrs = ["10.0.11.0/24"]
  }

  expect_failures = [var.private_subnet_cidrs]
}
