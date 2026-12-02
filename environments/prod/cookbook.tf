# Cookbook recipe data (data/ prefix): private bucket, read/write for the shared host's instance role.
resource "aws_s3_bucket" "cookbook" {
  bucket = "maimons-cookbook-data"
  tags   = merge(local.common_tags, { Service = "cookbook" })
}

resource "aws_s3_bucket_public_access_block" "cookbook" {
  bucket                  = aws_s3_bucket.cookbook.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cookbook" {
  bucket = aws_s3_bucket.cookbook.id
  versioning_configuration {
    status = "Enabled"
  }
}

data "aws_iam_policy_document" "cookbook_data" {
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.cookbook.arn}/data/*"]
  }
  statement {
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.cookbook.arn]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["data/*"]
    }
  }
}

resource "aws_iam_role_policy" "cookbook_data" {
  name   = "cookbook-data"
  role   = split("/", module.identity.host_role_arn)[1]
  policy = data.aws_iam_policy_document.cookbook_data.json
}
