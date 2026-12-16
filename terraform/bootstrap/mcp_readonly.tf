data "aws_caller_identity" "current" {}

# Read-only role for the local MCP server. Can look at ECS, never change it.
# Trusted ONLY by the user who runs Terraform (me), not the whole account.
resource "aws_iam_role" "mcp_readonly" {
  name = "mcp-readonly"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = data.aws_caller_identity.current.arn }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "mcp_readonly" {
  name = "ecs-read-only"
  role = aws_iam_role.mcp_readonly.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ecs:ListClusters",
        "ecs:DescribeClusters",
        "ecs:ListServices",
        "ecs:DescribeServices"
      ]
      Resource = "*"
    }]
  })
}

output "mcp_readonly_role_arn" {
  value = aws_iam_role.mcp_readonly.arn
}
