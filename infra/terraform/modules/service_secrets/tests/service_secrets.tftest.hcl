mock_provider "aws" {}

variables {
  name_prefix = "omnisync-qa"
  tags        = { Environment = "qa" }
}

run "creates_separate_secret_metadata_without_values" {
  command = apply

  assert {
    condition = (
      toset(keys(aws_secretsmanager_secret.service)) == toset(["identity-service", "catalog-service"]) &&
      alltrue([
        for service, secret in aws_secretsmanager_secret.service :
        secret.name == "omnisync-qa/${service}" &&
        secret.recovery_window_in_days == 7 &&
        secret.tags["Environment"] == "qa"
      ])
    )
    error_message = "Each service needs a separate environment-specific secret with a recovery window."
  }
}

run "optionally_creates_keycloak_secret" {
  command = apply

  variables {
    include_keycloak = true
  }

  assert {
    condition = (
      toset(keys(aws_secretsmanager_secret.service)) == toset(["identity-service", "catalog-service", "keycloak"]) &&
      aws_secretsmanager_secret.service["keycloak"].name == "omnisync-qa/keycloak" &&
      aws_secretsmanager_secret.service["keycloak"].recovery_window_in_days == 7
    )
    error_message = "Enabling Keycloak must add its own secret without replacing the service secrets."
  }
}

run "rejects_invalid_namespace" {
  command = plan

  variables {
    name_prefix = "OmniSync QA"
  }

  expect_failures = [var.name_prefix]
}

run "requires_explicit_opt_in_for_immediate_deletion" {
  command = plan

  variables {
    recovery_window_in_days = 0
  }

  assert {
    condition     = alltrue([for secret in aws_secretsmanager_secret.service : secret.recovery_window_in_days == 0])
    error_message = "Immediate secret deletion must require an explicit zero recovery window."
  }
}

run "rejects_unsupported_recovery_window" {
  command = plan

  variables {
    recovery_window_in_days = 3
  }

  expect_failures = [var.recovery_window_in_days]
}
