resource "aws_db_subnet_group" "this" {
  name       = "${var.name_prefix}-identity-db"
  subnet_ids = var.private_subnet_ids

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-identity-db"
  })
}

resource "aws_security_group" "database" {
  name        = "${var.name_prefix}-identity-db"
  description = "PostgreSQL access from explicitly approved security groups only."
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-identity-db"
  })
}

resource "aws_security_group_rule" "postgres_from_clients" {
  for_each = var.allowed_source_security_groups

  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.database.id
  source_security_group_id = each.value
  description              = "PostgreSQL from ${each.key}"
}

resource "aws_db_instance" "identity" {
  identifier                  = "${var.name_prefix}-identity"
  engine                      = "postgres"
  engine_version              = "16"
  instance_class              = var.instance_class
  allocated_storage           = var.allocated_storage
  storage_type                = "gp3"
  storage_encrypted           = true
  db_name                     = "identity_db"
  username                    = var.master_username
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period   = 1
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = false
  final_snapshot_identifier = var.final_snapshot_identifier

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-identity"
  })
}
