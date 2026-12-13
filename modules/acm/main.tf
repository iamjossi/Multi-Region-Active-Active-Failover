#version
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

resource "aws_acm_certificate" "this" {
  domain_name = var.domain_name
  subject_alternative_names = [var.www_domain_name]
  validation_method = "DNS"
  key_algorithm = "RSA_2048"
  lifecycle { create_before_destroy = true }
  tags = merge(var.tags, { Name = "${var.name_prefix}-cert" })
}
resource "aws_route53_record" "validation" {
  for_each = { for dvo in aws_acm_certificate.this.domain_validation_options : dvo.domain_name => dvo }
  allow_overwrite = true
  name = each.value.resource_record_name
  records = [each.value.resource_record_value]
  ttl = 60
  type = each.value.resource_record_type
  zone_id = var.zone_id
}
resource "aws_acm_certificate_validation" "this" {
  certificate_arn = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}