resource "aws_ecr_repository" "service" {
  for_each = toset(["identity-service", "catalog-service", "config-service", "inventory-service", "order-service"])

  name                 = "${var.name_prefix}/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = var.tags
}
