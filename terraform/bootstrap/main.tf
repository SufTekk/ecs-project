# BOOTSTRAP = things created ONCE and never destroyed.
# Its own state is stored locally (chicken-and-egg: the bucket can't store its own creation).

# 1. The bucket that stores the MAIN project's state file
resource "aws_s3_bucket" "tfstate" {
  bucket = "sufyaan-ecs-tfstate-2026"
}

# 2. Versioning = every state change is kept, so a broken state can be rolled back
resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  versioning_configuration {
    status = "Enabled"
  }
}

# 3. Encrypt the state at rest (state can contain secrets)
resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# 4. Nobody on the internet can ever read it
resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 5. DNS zone for labs.sufyaanmoalim.co.uk
# Lives here (not in the main project) so its 4 name servers NEVER change
# when you destroy/re-create the main project -> Cloudflare is set up once.
resource "aws_route53_zone" "labs" {
  name = "labs.sufyaanmoalim.co.uk"
}

output "labs_name_servers" {
  description = "Put these 4 into Cloudflare as NS records for 'labs'"
  value       = aws_route53_zone.labs.name_servers
}
