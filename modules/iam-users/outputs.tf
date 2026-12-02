output "user_names" {
  description = "Map of service name -> IAM user name"
  value       = { for service in keys(var.secret_arns) : service => aws_iam_user.service_user[service].name }
}

output "user_arns" {
  description = "Map of service name -> IAM user ARN"
  value       = { for service in keys(var.secret_arns) : service => aws_iam_user.service_user[service].arn }
}


output "maimons_infra_user_name" {
  description = "Maimons-infra deployment IAM user name"
  value       = aws_iam_user.maimons_infra_user.name
}

