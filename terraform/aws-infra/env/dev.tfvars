env                   = "dev"
eks_cluster_name      = "platform-dev"
vpc_id                = "vpc-0123456789abcdef0"
db_subnet_ids         = ["subnet-0aaa1111", "subnet-0bbb2222", "subnet-0ccc3333"]
aurora_instance_class = "db.t4g.medium"
aurora_instance_count = 1
create_ecr_repo       = true
