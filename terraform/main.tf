# ROOT MODULE = the "conductor". It calls each module and wires outputs -> inputs.
# Flow:  User -> Route 53 -> ALB (HTTPS, ACM cert) -> ECS Fargate task -> image from ECR

# Look up the zone bootstrap already created (data = READ, resource = CREATE)
data "aws_route53_zone" "labs" {
  name = var.zone_name
}

# 1. ECR: where the Docker image lives
module "ecr" {
  source = "./modules/ecr"
  name   = var.project_name
}

# 2. VPC: the private network everything sits in
module "vpc" {
  source = "./modules/vpc"
  name   = var.project_name
  cidr   = var.vpc_cidr
}

# 3. ACM: free HTTPS certificate, validated via DNS
module "acm" {
  source      = "./modules/acm"
  domain_name = var.domain_name
  zone_id     = data.aws_route53_zone.labs.zone_id
}

# 4. ALB: public front door. Ends HTTPS on 443, forwards plain HTTP to 8080
module "alb" {
  source            = "./modules/alb"
  name              = var.project_name
  vpc_id            = module.vpc.vpc_id
  public_subnet_ids = module.vpc.public_subnet_ids
  certificate_arn   = module.acm.certificate_arn
  container_port    = var.container_port
}

# 5. ECS: runs the container
module "ecs" {
  source                = "./modules/ecs"
  name                  = var.project_name
  region                = var.region
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.public_subnet_ids
  image                 = "${module.ecr.repository_url}:${var.image_tag}"
  container_port        = var.container_port
  target_group_arn      = module.alb.target_group_arn
  alb_security_group_id = module.alb.security_group_id

  # The target group must be attached to a listener before a service can use it
  depends_on = [module.alb]
}

# 6. DNS: tm.labs.sufyaanmoalim.co.uk -> ALB
# "Alias" A record = AWS-special record that points straight at the ALB (free, no fixed IP needed)
resource "aws_route53_record" "app" {
  zone_id = data.aws_route53_zone.labs.zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = module.alb.dns_name
    zone_id                = module.alb.zone_id
    evaluate_target_health = true
  }
}
