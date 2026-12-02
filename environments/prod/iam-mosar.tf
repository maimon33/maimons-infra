resource "aws_iam_user" "mosar" {
  name = "mosar"
}

resource "aws_iam_user_policy" "mosar" {
  name = "mosar"
  user = aws_iam_user.mosar.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "VisualEditor0"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:DeleteObject",
          "s3:PutBucketCORS",
          "s3:PutBucketPolicy",
          "s3:PutBucketWebsite",
          "s3:PutBucketPublicAccessBlock",
        ]
        Resource = [
          "arn:aws:s3:::mosar.maimons.org/*",
          "arn:aws:s3:::mosar.maimons.org",
        ]
      },
      {
        Sid      = "Statement1"
        Effect   = "Allow"
        Action   = "s3:PutObject"
        Resource = "arn:aws:s3:::mosar.maimons.org/data/*"
      },
    ]
  })
}

resource "aws_iam_user_policy" "mosar_ecr" {
  name = "mosar-ecr"
  user = aws_iam_user.mosar.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "FullECRAccess"
        Effect   = "Allow"
        Action   = "ecr:*"
        Resource = "*"
      },
      {
        Sid      = "FullKMSAccess"
        Effect   = "Allow"
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })
}

resource "aws_iam_user_policy_attachment" "mosar_maimons_infra" {
  user       = aws_iam_user.mosar.name
  policy_arn = "arn:aws:iam::236565801201:policy/maimons-infra"
}
