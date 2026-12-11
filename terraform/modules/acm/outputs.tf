# Output from the VALIDATION resource, not the cert, so the ALB waits for an issued cert
output "certificate_arn" {
  value = aws_acm_certificate_validation.this.certificate_arn
}
