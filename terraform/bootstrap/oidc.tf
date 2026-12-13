# 1. Trust GitHub as a login provider
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

# 2. The role GitHub Actions will assume
resource "aws_iam_role" "github_actions" {
  name = "github-actions-ecs-project"

  # Trust policy: WHO can wear this role
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          # ONLY your repo, ONLY the main branch
          "token.actions.githubusercontent.com:sub" = "repo:SufTekk/ecs-project:ref:refs/heads/main"
        }
      }
    }]
  })
}

# 3a. Permissions: build everything EXCEPT IAM (ECR, ECS, VPC, ALB, ACM, Route 53, S3 state...)
resource "aws_iam_role_policy_attachment" "power_user" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# 3b. The one IAM bit Terraform needs: manage the ECS execution role, and nothing else
resource "aws_iam_role_policy" "ecs_iam" {
  name = "manage-ecs-execution-role"
  role = aws_iam_role.github_actions.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "iam:CreateRole", "iam:DeleteRole", "iam:GetRole", "iam:TagRole",
        "iam:AttachRolePolicy", "iam:DetachRolePolicy",
        "iam:ListAttachedRolePolicies", "iam:ListRolePolicies",
        "iam:ListInstanceProfilesForRole", "iam:PassRole"
      ]
      Resource = "arn:aws:iam::*:role/ecs-app-*"
    }]
  })
}

output "github_actions_role_arn" {
  description = "Paste this into the GitHub Actions workflow"
  value       = aws_iam_role.github_actions.arn
}