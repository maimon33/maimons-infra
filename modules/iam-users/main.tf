terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

# Maimons-infra deployment user (infrastructure repo CI/CD)
resource "aws_iam_user" "maimons_infra_user" {
  name = "${var.name_prefix}-deploy-user"
  tags = merge(var.tags, {
    Service = "maimons-infra"
    Purpose = "CI/CD Infrastructure Deployment"
  })
}


resource "aws_iam_user_policy" "maimons_infra_policy" {
  name   = "${var.name_prefix}-deploy"
  user   = aws_iam_user.maimons_infra_user.name
  policy = file("${path.module}/policies/maimons-infra-deploy.json")
}

# Service deployment IAM users (only for services with secrets)
resource "aws_iam_user" "service_user" {
  for_each = var.secret_arns

  name = "${var.name_prefix}-${each.key}-deploy-user"
  tags = merge(var.tags, {
    Service = each.key
    Purpose = "CI/CD Deployment Credentials"
  })
}


# Service deployment policy
resource "aws_iam_user_policy" "service_policy" {
  for_each = var.secret_arns

  name = "${var.name_prefix}-${each.key}-deploy"
  user = aws_iam_user.service_user[each.key].name
  policy = templatefile("${path.module}/policies/${each.key}-deploy.json", {
    ECR_REPO_ARN  = var.ecr_repository_arns[each.key]
    SECRET_ARN    = var.secret_arns[each.key]
    KMS_KEY_ARN   = var.kms_key_arn
    S3_BUCKET_ARN = var.s3_backup_bucket_arn
  })
}
