# Import existing AWS resources that need to be managed by Terraform

import {
  id = "arn:aws:iam::236565801201:oidc-provider/token.actions.githubusercontent.com"
  to = module.identity.aws_iam_openid_connect_provider.github[0]
}

import {
  id = "maimons-infra-github-ssm"
  to = module.identity.aws_iam_role.github_ssm[0]
}

import {
  id = "mosar"
  to = aws_iam_user.mosar
}

import {
  id = "mosar:mosar"
  to = aws_iam_user_policy.mosar
}

import {
  id = "mosar:mosar-ecr"
  to = aws_iam_user_policy.mosar_ecr
}

import {
  id = "mosar/arn:aws:iam::236565801201:policy/maimons-infra"
  to = aws_iam_user_policy_attachment.mosar_maimons_infra
}
