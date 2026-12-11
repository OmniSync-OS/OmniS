resource "aws_secretsmanager_secret" "service" {
  for_each = toset(concat(
    ["identity-service", "catalog-service"],
    var.include_keycloak ? ["keycloak"] : []
  ))

  name                    = "${var.name_prefix}/${each.key}"
  recovery_window_in_days = var.recovery_window_in_days
  tags                    = var.tags
}
