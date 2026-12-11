# Private Docker registry (like Docker Hub, but inside your AWS account)
resource "aws_ecr_repository" "this" {
  name                 = var.name
  image_tag_mutability = "MUTABLE" # lets "latest" be overwritten; CI/CD will use unique git-SHA tags
  force_delete         = true      # lets terraform destroy delete it even with images inside (lab only)

  image_scanning_configuration {
    scan_on_push = true # free vulnerability scan on every push
  }
}

# Keep only the last 10 images so storage costs don't grow forever
resource "aws_ecr_lifecycle_policy" "this" {
  repository = aws_ecr_repository.this.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
