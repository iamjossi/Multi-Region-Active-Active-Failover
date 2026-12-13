terraform {
  backend "s3" {
    bucket       = "iamjossi-terraform-state-2026"
    key          = "Terraform-Bootstrap/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}