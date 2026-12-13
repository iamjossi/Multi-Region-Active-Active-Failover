output "certificate_arn" {
  value = aws_acm_certificate_validation.this.certificate_arn
}

output "validation_id" {
  value = aws_acm_certificate_validation.this.id
}

output "certificate_status" {
  value = aws_acm_certificate.this.status
}