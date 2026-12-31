resource "aws_secretsmanager_secret" "service" {
  for_each = toset(["identity-service", "catalog-service", "config-service", "inventory-service", "order-service", "keycloak"])

  name                    = "${var.name_prefix}/${each.key}"
  recovery_window_in_days = var.recovery_window_in_days
  tags                    = var.tags
}
