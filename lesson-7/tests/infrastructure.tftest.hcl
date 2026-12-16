mock_provider "aws" {
  mock_data "aws_eks_addon_version" {
    defaults = { version = "v1.0.0-eksbuild.1" }
  }
}
override_data {
  target = module.vpc.data.aws_vpc.existing
  values = { id = "vpc-lesson5" }
}
override_data {
  target = module.vpc.data.aws_subnets.public
  values = { ids = ["subnet-pub-a", "subnet-pub-b", "subnet-pub-c"] }
}
override_data {
  target = module.vpc.data.aws_subnets.private
  values = { ids = ["subnet-priv-a", "subnet-priv-b", "subnet-priv-c"] }
}
variables {
  public_access_cidrs = ["203.0.113.1/32"]
}
run "existing_network" {
  command = plan
  assert {
    condition     = module.vpc.vpc_id == "vpc-lesson5"
    error_message = "Must consume the existing VPC."
  }
}
run "private_eks" {
  command = plan
  module {
    source = "./modules/eks"
  }
  variables {
    cluster_name       = "lesson-7"
    kubernetes_version = "1.35"
    vpc_id             = "vpc-lesson5"
    private_subnet_ids = ["subnet-priv-a", "subnet-priv-b", "subnet-priv-c"]
    instance_types     = ["t3.medium"]
  }
  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].subnet_ids == toset(["subnet-priv-a", "subnet-priv-b", "subnet-priv-c"])
    error_message = "EKS must use existing private subnets."
  }
  assert {
    condition     = aws_eks_node_group.this.scaling_config[0].desired_size == 2
    error_message = "Expected two managed nodes."
  }
  assert {
    condition     = contains(keys(aws_eks_addon.this), "metrics-server")
    error_message = "HPA requires Metrics Server."
  }
}
run "ecr" {
  command = plan
  module {
    source = "./modules/ecr"
  }
  variables {
    name = "lesson-7-django"
  }
  assert {
    condition     = aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE" && aws_ecr_repository.this.image_scanning_configuration[0].scan_on_push
    error_message = "Images need immutable tags and push scanning."
  }
}
run "reject_open_api" {
  command = plan
  variables {
    public_access_cidrs = ["0.0.0.0/0"]
  }
  expect_failures = [var.public_access_cidrs]
}
