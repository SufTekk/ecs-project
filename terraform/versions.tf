terraform {
  required_version = ">= 1.10" # needed for use_lockfile

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0" # any 5.x, never 6.0 (major versions can break things)
    }
  }
}

provider "aws" {
  region = var.region

  # Every resource gets these tags automatically -> easy to find + cost tracking
  default_tags {
    tags = {
      Project   = "ecs-project"
      ManagedBy = "terraform"
    }
  }
}
