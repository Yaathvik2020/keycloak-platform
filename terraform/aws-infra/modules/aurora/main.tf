variable "name" { type = string }
variable "vpc_id" { type = string }
variable "subnet_ids" { type = list(string) }
variable "allowed_security_group" { type = string }
variable "engine_version" { type = string }
variable "instance_class" { type = string }
variable "instance_count" { type = number }
variable "deletion_protection" { type = bool }
variable "ssm_prefix" { type = string }

resource "aws_db_subnet_group" "this" {
  name       = var.name
  subnet_ids = var.subnet_ids
}

resource "aws_security_group" "db" {
  name        = "${var.name}-db"
  description = "Aurora for Keycloak: only EKS nodes/pods may connect"
  vpc_id      = var.vpc_id

  ingress {
    description     = "Postgres from EKS"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.allowed_security_group]
  }
}

resource "random_password" "master" {
  length  = 32
  special = false # avoids JDBC URL / shell escaping problems
}

resource "aws_rds_cluster_parameter_group" "this" {
  name   = var.name
  family = "aurora-postgresql${split(".", var.engine_version)[0]}"

  parameter {
    name  = "log_min_duration_statement"
    value = "1000" # log queries slower than 1s
  }
  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }
}

resource "aws_rds_cluster" "this" {
  cluster_identifier              = var.name
  engine                          = "aurora-postgresql"
  engine_version                  = var.engine_version
  database_name                   = "keycloak"
  master_username                 = "keycloak"
  master_password                 = random_password.master.result
  db_subnet_group_name            = aws_db_subnet_group.this.name
  vpc_security_group_ids          = [aws_security_group.db.id]
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.this.name

  storage_encrypted               = true
  backup_retention_period         = 14
  preferred_backup_window         = "19:00-20:00" # 00:30-01:30 IST
  copy_tags_to_snapshot           = true
  deletion_protection             = var.deletion_protection
  skip_final_snapshot             = !var.deletion_protection
  final_snapshot_identifier       = "${var.name}-final"
  enabled_cloudwatch_logs_exports = ["postgresql"]

  lifecycle {
    ignore_changes = [master_password] # rotate via runbook, not by accident
  }
}

resource "aws_rds_cluster_instance" "this" {
  count                        = var.instance_count
  identifier                   = "${var.name}-${count.index}"
  cluster_identifier           = aws_rds_cluster.this.id
  instance_class               = var.instance_class
  engine                       = aws_rds_cluster.this.engine
  engine_version               = aws_rds_cluster.this.engine_version
  performance_insights_enabled = true
  auto_minor_version_upgrade   = false # minor upgrades go through change control
}

# DB credentials -> SSM -> External Secrets -> K8s Secret -> Keycloak CR
resource "aws_ssm_parameter" "db_username" {
  name  = "${var.ssm_prefix}/db/username"
  type  = "SecureString"
  value = aws_rds_cluster.this.master_username
}

resource "aws_ssm_parameter" "db_password" {
  name  = "${var.ssm_prefix}/db/password"
  type  = "SecureString"
  value = random_password.master.result
  lifecycle { ignore_changes = [value] }
}

resource "aws_ssm_parameter" "db_host" {
  name  = "${var.ssm_prefix}/db/host"
  type  = "String"
  value = aws_rds_cluster.this.endpoint
}

output "writer_endpoint" { value = aws_rds_cluster.this.endpoint }
output "reader_endpoint" { value = aws_rds_cluster.this.reader_endpoint }
