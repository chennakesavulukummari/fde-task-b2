output "alb_dns_name" {
  description = "Job Portal ALB DNS name"
  value       = aws_lb.jobportal.dns_name
}

output "alb_zone_id" {
  value = aws_lb.jobportal.zone_id
}

output "ui_target_group_arn" {
  value = aws_lb_target_group.ui.arn
}

output "api_target_group_arn" {
  value = aws_lb_target_group.api.arn
}

output "ui_asg_name" {
  value = aws_autoscaling_group.ui.name
}

output "api_asg_name" {
  value = aws_autoscaling_group.api.name
}

output "rds_endpoint" {
  description = "MySQL RDS endpoint"
  value       = aws_db_instance.jobportal.endpoint
}

output "rds_database_name" {
  value = aws_db_instance.jobportal.db_name
}

output "rds_secret_arn" {
  description = "Secrets Manager secret containing RDS master credentials"
  value       = aws_db_instance.jobportal.master_user_secret[0].secret_arn
}