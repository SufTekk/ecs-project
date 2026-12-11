variable "region" {
  description = "AWS region (Stockholm)"
  type        = string
  default     = "eu-north-1"
}

variable "project_name" {
  description = "Prefix used to name everything"
  type        = string
  default     = "ecs-app"
}

variable "zone_name" {
  description = "Route 53 zone created in bootstrap"
  type        = string
  default     = "labs.sufyaanmoalim.co.uk"
}

variable "domain_name" {
  description = "Final URL of the app"
  type        = string
  default     = "tm.labs.sufyaanmoalim.co.uk"
}

variable "vpc_cidr" {
  description = "IP range for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "container_port" {
  description = "Port the Go app listens on"
  type        = number
  default     = 8080
}

variable "image_tag" {
  description = "Which image tag ECS runs (later CI/CD will pass the git SHA)"
  type        = string
  default     = "latest"
}
