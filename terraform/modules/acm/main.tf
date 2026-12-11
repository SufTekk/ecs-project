# 1. Request a free public certificate for tm.labs.sufyaanmoalim.co.uk
resource "aws_acm_certificate" "this" {
  domain_name       = var.domain_name
  validation_method = "DNS" # prove you own the domain by creating a DNS record

  lifecycle {
    create_before_destroy = true # new cert exists before the old one is removed -> no downtime
  }
}

# 2. Create the "proof" DNS record(s) AWS asks for, in your Route 53 zone
# for_each builds one record per validation option (here just 1 domain)
resource "aws_route53_record" "validation" {
  for_each = {
    for dvo in aws_acm_certificate.this.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  zone_id         = var.zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
  allow_overwrite = true
}

# 3. WAIT until AWS sees the record and marks the cert "Issued"
# (this is the step that hangs if Cloudflare NS delegation isn't working)
resource "aws_acm_certificate_validation" "this" {
  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}
