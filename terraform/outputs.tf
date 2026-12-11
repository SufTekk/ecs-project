output "app_url" {
  value = "https://${var.domain_name}"
}

output "ecr_repository_url" {
  description = "Tag + push your image here"
  value       = module.ecr.repository_url
}

output "alb_dns_name" {
  value = module.alb.dns_name
}
