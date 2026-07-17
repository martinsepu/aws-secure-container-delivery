terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
  required_version = ">= 1.0.0"
}

provider "aws" {
  region = "us-east-1"
}

# 1. Obtener dinámicamente el certificado TLS de GitHub para el Thumbprint
data "tls_certificate" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# 2. Crear el OIDC Provider en AWS
resource "aws_iam_openid_connect_provider" "github_actions" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.github.certificates[0].sha1_fingerprint]
}

# 3. Crear el Rol de IAM para GitHub Actions
resource "aws_iam_role" "github_actions_ecr_role" {
  name = "GitHubActionsECRPushRole"

  # Trust Policy: Solo permite asumir el rol si el JWT viene de TU repositorio
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect = "Allow",
      Principal = {
        Federated = aws_iam_openid_connect_provider.github_actions.arn
      },
      Action = "sts:AssumeRoleWithWebIdentity",
      Condition = {
        "StringEquals" = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        },
        "StringLike" = {
          # SEGURIDAD CRÍTICA: Limita al repo y rama (o usa :* para cualquier rama del repo)
          "token.actions.githubusercontent.com:sub" = "repo:martinsepu/aws-secure-container-delivery:*"
        }
      }
    }]
  })
}

# 4. Repositorio ECR
resource "aws_ecr_repository" "app_repo" {
  name                 = "lab3-app-repo"
  image_tag_mutability = "MUTABLE" # Usamos MUTABLE para poder reasignar el tag 'latest'

  # Buena práctica: Escaneo de vulnerabilidades on push
  image_scanning_configuration {
    scan_on_push = true
  }
}

# 5. Política de permisos para interactuar con ECR
resource "aws_iam_role_policy" "ecr_push_policy" {
  name = "ECRPushPolicy"
  role = aws_iam_role.github_actions_ecr_role.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "ecr:GetAuthorizationToken"
        ],
        Resource = "*"
      },
      {
        Effect = "Allow",
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:GetRepositoryPolicy",
          "ecr:DescribeRepositories",
          "ecr:ListImages",
          "ecr:DescribeImages",
          "ecr:BatchGetImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage"
        ],
        Resource = aws_ecr_repository.app_repo.arn
      }
    ]
  })
}

# 6. Outputs para usar en GitHub Actions
output "role_arn" {
  value = aws_iam_role.github_actions_ecr_role.arn
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app_repo.repository_url
}