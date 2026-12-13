#version
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

data "aws_route53_zone" "this" {
  name         = var.domain_name
  private_zone = false
}

resource "aws_route53_record" "apex_use1" {
  zone_id = data.aws_route53_zone.this.zone_id
  name = var.domain_name
  type = "A"
  set_identifier = "use1"
  alias {
    name = var.use1_alb_dns_name
    zone_id = var.use1_alb_zone_id
    evaluate_target_health = true
  }
  latency_routing_policy {
    region = "us-east-1"
  }
}
resource "aws_route53_record" "apex_euw2" {
  zone_id = data.aws_route53_zone.this.zone_id
  name = var.domain_name
  type = "A"
  set_identifier = "euw2"
  alias {
    name = var.euw2_alb_dns_name
    zone_id = var.euw2_alb_zone_id
    evaluate_target_health = true
  }
  latency_routing_policy {
    region = "eu-west-2"
  }
}
resource "aws_route53_record" "www_use1" {
  zone_id = data.aws_route53_zone.this.zone_id
  name = var.www_domain_name
  type = "A"
  set_identifier = "use1-www"
  alias {
    name = var.use1_alb_dns_name
    zone_id = var.use1_alb_zone_id
    evaluate_target_health = true
  }
  latency_routing_policy {
    region = "us-east-1"
  }
}
resource "aws_route53_record" "www_euw2" {
  zone_id = data.aws_route53_zone.this.zone_id
  name = var.www_domain_name
  type = "A"
  set_identifier = "euw2-www"
  alias {
    name = var.euw2_alb_dns_name
    zone_id = var.euw2_alb_zone_id
    evaluate_target_health = true
  }
  latency_routing_policy {
    region = "eu-west-2"
  }
}