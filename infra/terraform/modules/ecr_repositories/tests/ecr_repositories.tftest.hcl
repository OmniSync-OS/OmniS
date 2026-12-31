mock_provider "aws" {}

variables {
  name_prefix = "omnisync-qa"
  tags        = { Environment = "qa" }
}

run "private_repositories_are_versioned_and_scanned" {
  command = apply

  assert {
    condition     = toset(keys(aws_ecr_repository.service)) == toset(["identity-service", "catalog-service", "config-service", "inventory-service", "order-service"])
    error_message = "Create exactly one repository for each of the five services."
  }

  assert {
    condition = alltrue([
      for service, repository in aws_ecr_repository.service :
      repository.name == "omnisync-qa/${service}" &&
      repository.image_tag_mutability == "IMMUTABLE" &&
      !repository.force_delete &&
      repository.image_scanning_configuration[0].scan_on_push &&
      repository.encryption_configuration[0].encryption_type == "AES256" &&
      repository.tags["Environment"] == "qa"
    ])
    error_message = "Repositories must use immutable tags, scan on push, encrypt images and refuse deletion while non-empty."
  }
}

run "rejects_invalid_namespace" {
  command = plan

  variables {
    name_prefix = "OmniSync QA"
  }

  expect_failures = [var.name_prefix]
}
