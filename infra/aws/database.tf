resource "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_security_group" "db" {
  description = "Database: reachable from the tasks only"
  name_prefix = "${var.name}-db-"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "db_from_tasks" {
  description                  = "PostgreSQL from the tasks"
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.tasks.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_db_subnet_group" "db" {
  name       = "${var.name}-db"
  subnet_ids = var.private_subnet_ids
}

# PostgreSQL 17 on RDS ships pgvector; the first migration runs CREATE EXTENSION vector.
# Version note: the other platform services use PostgreSQL 16, this stack uses 17. If these services
# ever share one RDS instance, one major version has to be chosen and every service tested against
# it first. Change var.postgres_engine_version only after that test; the default stays at 17.
resource "aws_db_instance" "db" {
  #checkov:skip=CKV_AWS_129:Demo database: log exports to CloudWatch cost storage
  #checkov:skip=CKV_AWS_118:Demo: enhanced monitoring costs extra
  #checkov:skip=CKV_AWS_161:The application connects with a password from Secrets Manager; IAM auth is not wired in
  #checkov:skip=CKV_AWS_293:Deletion protection follows var.keep_data_on_destroy so terraform destroy works for a demo
  #checkov:skip=CKV_AWS_353:Demo: Performance Insights is not needed on db.t4g.micro
  #checkov:skip=CKV_AWS_157:Single-AZ on purpose to halve the demo cost
  #checkov:skip=CKV2_AWS_30:Demo: query logging off
  #checkov:skip=CKV2_AWS_60:Copying tags to snapshots is not needed for a demo
  identifier              = "${var.name}-db"
  engine                  = "postgres"
  engine_version          = var.postgres_engine_version
  instance_class          = var.db_instance_class
  allocated_storage       = 20
  storage_encrypted       = true
  db_name                 = "eka"
  username                = "eka"
  password                = random_password.db.result
  db_subnet_group_name    = aws_db_subnet_group.db.name
  vpc_security_group_ids  = [aws_security_group.db.id]
  publicly_accessible     = false
  backup_retention_period = 7
  # Minor-version patches are applied in the maintenance window.
  auto_minor_version_upgrade = true
  deletion_protection        = var.keep_data_on_destroy
  skip_final_snapshot        = !var.keep_data_on_destroy
  final_snapshot_identifier  = var.keep_data_on_destroy ? "${var.name}-final" : null
}

resource "aws_secretsmanager_secret" "database_url" {
  #checkov:skip=CKV_AWS_149:AWS-managed key; a CMK adds monthly cost for a demo
  #checkov:skip=CKV2_AWS_57:Derived from a Terraform-generated password; rotation would need a rotation Lambda for a demo database
  name                    = "${var.name}/database-url"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "database_url" {
  secret_id     = aws_secretsmanager_secret.database_url.id
  secret_string = "postgresql+psycopg://eka:${random_password.db.result}@${aws_db_instance.db.address}:5432/eka"
}

resource "random_password" "pseudonym" {
  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "pseudonym" {
  #checkov:skip=CKV_AWS_149:AWS-managed key; a CMK adds monthly cost for a demo
  #checkov:skip=CKV2_AWS_57:Rotating the pseudonym secret would change every user id; deliberately not rotated
  name                    = "${var.name}/pseudonym-secret"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "pseudonym" {
  secret_id     = aws_secretsmanager_secret.pseudonym.id
  secret_string = random_password.pseudonym.result
}
