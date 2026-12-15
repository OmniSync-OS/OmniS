mock_provider "aws" {}

variables {
  name_prefix = "omnisync-qa"
  tags        = { Environment = "qa" }
}

run "table_matches_the_service_key_schema" {
  command = apply

  assert {
    condition = (
      aws_dynamodb_table.config.name == "omnisync-qa-config" &&
      aws_dynamodb_table.config.hash_key == "pk" &&
      aws_dynamodb_table.config.range_key == "sk" &&
      aws_dynamodb_table.config.billing_mode == "PAY_PER_REQUEST"
    )
    error_message = "The table must use the pk/sk string keys with on-demand billing."
  }

  assert {
    condition = (
      aws_dynamodb_table.config.deletion_protection_enabled &&
      aws_dynamodb_table.config.point_in_time_recovery[0].enabled &&
      aws_dynamodb_table.config.tags["Environment"] == "qa"
    )
    error_message = "Protect the table against deletion and data loss."
  }
}

run "rejects_invalid_namespace" {
  command = plan

  variables {
    name_prefix = "OmniSync QA"
  }

  expect_failures = [var.name_prefix]
}
