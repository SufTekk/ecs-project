# Remote state: Terraform's "memory" lives in S3 instead of on your laptop.
# Variables are NOT allowed in a backend block, so values are hard-coded.
terraform {
  backend "s3" {
    bucket       = "sufyaan-ecs-tfstate-2026" # made by bootstrap
    key          = "ecs/terraform.tfstate"    # file path inside the bucket
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true # creates a .tflock file in S3 so two applies can't run at once
  }
}
