# Keys match DynamoTableInitializer in config-service, which does not create the table in prod.
resource "aws_dynamodb_table" "config" {
  name                        = "${var.name_prefix}-config"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = "pk"
  range_key                   = "sk"
  deletion_protection_enabled = var.deletion_protection

  attribute {
    name = "pk"
    type = "S"
  }

  attribute {
    name = "sk"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = var.tags
}
