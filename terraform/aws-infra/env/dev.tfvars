env                   = "dev"
eks_cluster_name      = "boutique-dev"
vpc_id                = "vpc-0183dc7902c51ae2c"
db_subnet_ids         = ["subnet-062bd7fafcca8581b", "subnet-0638b399f6d699b4b"]
aurora_instance_class = "db.t4g.medium"
aurora_instance_count = 1
create_ecr_repo       = true
aurora_engine_version = "16.15"
