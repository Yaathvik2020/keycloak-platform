env                   = "dev"
eks_cluster_name      = "boutique-dev"
vpc_id                = "vpc-051461612eb1016bc"
db_subnet_ids         = ["subnet-07c082f158abb30df", "subnet-0b45f29aff871a3a4"]
aurora_instance_class = "db.t4g.medium"
aurora_instance_count = 1
create_ecr_repo       = true
aurora_engine_version = "16.15"
