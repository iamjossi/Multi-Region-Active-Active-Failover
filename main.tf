terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
  alias  = "use1"
  default_tags {
    tags = {
      Project     = "iamjossi-active-active"
      Environment = "prod"
      ManagedBy   = "Terraform"
    }
  }
}

provider "aws" {
  region = "eu-west-2"
  alias  = "euw2"
  default_tags {
    tags = {
      Project     = "iamjossi-active-active"
      Environment = "prod"
      ManagedBy   = "Terraform"
    }
  }
}

locals {
  domain_name     = "iamjossi.com"
  www_domain_name = "www.iamjossi.com"
  use1_cidr = "10.1.0.0/16"
  euw2_cidr = "10.2.0.0/16"
  use1_azs = ["us-east-1a", "us-east-1b"]
  euw2_azs = ["eu-west-2a", "eu-west-2b"]
}

# --- FIX: Get zone_id from data, NOT from module.route53 (breaks cycle) ---
data "aws_route53_zone" "main" {
  provider = aws.use1
  name     = local.domain_name
}

# ============================================================
# REGION 1: us-east-1
# ============================================================

module "vpc_use1" {
  source = "./modules/vpc"
  providers = { aws = aws.use1 }
  cidr_block           = local.use1_cidr
  azs                  = local.use1_azs
  public_subnet_cidrs  = ["10.1.1.0/24", "10.1.2.0/24"]
  private_subnet_cidrs = ["10.1.11.0/24", "10.1.12.0/24"]
  enable_nat_gateway   = true
  single_nat_gateway   = true
  enable_dynamodb_endpoint = true
  name_prefix          = "iamjossi-use1"
}

module "acm_use1" {
  source = "./modules/acm"
  providers = { aws = aws.use1 }
  domain_name     = local.domain_name
  www_domain_name = local.www_domain_name
  zone_id         = data.aws_route53_zone.main.zone_id
  name_prefix     = "iamjossi-use1"
}

module "waf_use1" {
  source = "./modules/waf"
  providers = { aws = aws.use1 }
  name_prefix  = "iamjossi-use1"
  rate_limit   = 2000
  alb_arn      = module.alb_use1.alb_arn
}

module "alb_use1" {
  source = "./modules/alb"
  providers = { aws = aws.use1 }
  name_prefix       = "iamjossi-use1"
  vpc_id            = module.vpc_use1.vpc_id
  public_subnet_ids = module.vpc_use1.public_subnet_ids
  certificate_arn   = module.acm_use1.certificate_arn
  # FIX: Wait for ISSUED
  certificate_validation_id = module.acm_use1.validation_id
}

module "asg_use1" {
  source = "./modules/asg"
  providers = { aws = aws.use1 }
  name_prefix         = "iamjossi-use1"
  vpc_id              = module.vpc_use1.vpc_id
  private_subnet_ids  = module.vpc_use1.private_subnet_ids
  alb_security_group_id = module.alb_use1.alb_security_group_id
  target_group_arn    = module.alb_use1.target_group_arn
  instance_type       = "t2.micro"
  min_size            = 2
  max_size            = 4
  desired_capacity    = 2
}

# ============================================================
# REGION 2: eu-west-2
# ============================================================

module "vpc_euw2" {
  source = "./modules/vpc"
  providers = { aws = aws.euw2 }
  cidr_block           = local.euw2_cidr
  azs                  = local.euw2_azs
  public_subnet_cidrs  = ["10.2.1.0/24", "10.2.2.0/24"]
  private_subnet_cidrs = ["10.2.11.0/24", "10.2.12.0/24"]
  enable_nat_gateway   = true
  single_nat_gateway   = true
  enable_dynamodb_endpoint = true
  name_prefix          = "iamjossi-euw2"
}

module "acm_euw2" {
  source = "./modules/acm"
  providers = { aws = aws.euw2 }
  domain_name     = local.domain_name
  www_domain_name = local.www_domain_name
  zone_id         = data.aws_route53_zone.main.zone_id
  name_prefix     = "iamjossi-euw2"
}

module "waf_euw2" {
  source = "./modules/waf"
  providers = { aws = aws.euw2 }
  name_prefix  = "iamjossi-euw2"
  rate_limit   = 2000
  alb_arn      = module.alb_euw2.alb_arn
}

module "alb_euw2" {
  source = "./modules/alb"
  providers = { aws = aws.euw2 }
  name_prefix       = "iamjossi-euw2"
  vpc_id            = module.vpc_euw2.vpc_id
  public_subnet_ids = module.vpc_euw2.public_subnet_ids
  certificate_arn   = module.acm_euw2.certificate_arn
  # FIX: Wait for ISSUED
  certificate_validation_id = module.acm_euw2.validation_id
}

module "asg_euw2" {
  source = "./modules/asg"
  providers = { aws = aws.euw2 }
  name_prefix         = "iamjossi-euw2"
  vpc_id              = module.vpc_euw2.vpc_id
  private_subnet_ids  = module.vpc_euw2.private_subnet_ids
  alb_security_group_id = module.alb_euw2.alb_security_group_id
  target_group_arn    = module.alb_euw2.target_group_arn
  instance_type       = "t2.micro"
  min_size            = 2
  max_size            = 4
  desired_capacity    = 2
}

module "dynamodb_euw2" {
  source = "./modules/dynamodb"
  providers = { aws = aws.euw2 }
  table_name  = "iamjossi-cart-orders"
  name_prefix = "iamjossi-euw2"
}

# ============================================================
# GLOBAL: Route 53
# ============================================================

module "route53" {
  source = "./modules/route53"
  providers = { aws = aws.use1 }
  domain_name = local.domain_name
  www_domain_name = local.www_domain_name
  use1_alb_dns_name = module.alb_use1.alb_dns_name
  use1_alb_zone_id   = module.alb_use1.alb_zone_id
  euw2_alb_dns_name  = module.alb_euw2.alb_dns_name
  euw2_alb_zone_id   = module.alb_euw2.alb_zone_id
}