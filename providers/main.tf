terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Default provider - us-east-1
# Used for global resources: Route53, ACM, DynamoDB Global Table primary
provider "aws" {
  region  = "us-east-1"
  profile = "default"

  default_tags {
    tags = {
      Project   = "iamjossi-active-active"
      ManagedBy = "Terraform"
      Owner     = "iamjossi.com"
    }
  }
}

# Aliased provider - us-east-1
# Used for: module.vpc_use1, module.asg_use1, module.alb_use1, etc.
provider "aws" {
  alias   = "use1"
  region  = "us-east-1"
  profile = "default"

  default_tags {
    tags = {
      Project   = "iamjossi-active-active"
      ManagedBy = "Terraform"
      Region    = "us-east-1"
    }
  }
}

# Aliased provider - eu-west-2
# Used for: module.vpc_use2, module.asg_use2, module.alb_use2, etc.
provider "aws" {
  alias   = "use2"
  region  = "eu-west-2"
  profile = "default"

  default_tags {
    tags = {
      Project   = "iamjossi-active-active"
      ManagedBy = "Terraform"
      Region    = "eu-west-2"
    }
  }
}