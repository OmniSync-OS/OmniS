resource "aws_db_subnet_group" "this" {
  name       = "${var.name_prefix}-inventory-db"
  subnet_ids = var.private_subnet_ids

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-inventory-db"
  })
}

resource "aws_security_group" "database" {
  name        = "${var.name_prefix}-inventory-db"
  description = "MariaDB access from explicitly approved security groups only."
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-inventory-db"
  })
}

resource "aws_security_group_rule" "mariadb_from_clients" {
  for_each = var.allowed_source_security_groups

  type                     = "ingress"
  from_port                = 3306
  to_port                  = 3306
  protocol                 = "tcp"
  security_group_id        = aws_security_group.database.id
  source_security_group_id = each.value
  description              = "MariaDB from ${each.key}"
}

# Reject unencrypted connections; the service verifies the RDS certificate chain.
resource "aws_db_parameter_group" "tls" {
  name        = "${var.name_prefix}-inventory-tls"
  family      = "mariadb11.4"
  description = "Require TLS for every MariaDB connection."

  parameter {
    name  = "require_secure_transport"
    value = "1"
  }

  tags = var.tags
}

resource "aws_db_instance" "inventory" {
  identifier                  = "${var.name_prefix}-inventory"
  engine                      = "mariadb"
  engine_version              = "11.4"
  instance_class              = var.instance_class
  allocated_storage           = var.allocated_storage
  storage_type                = "gp3"
  storage_encrypted           = true
  db_name                     = "inventory_db"
  username                    = var.master_username
  manage_master_user_password = true

  parameter_group_name   = aws_db_parameter_group.tls.name
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period   = 1
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = false
  final_snapshot_identifier = var.final_snapshot_identifier

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-inventory"
  })
}
