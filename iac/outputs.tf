# Attribute Reference

output "vpc_id" {
  description = "The ID of the Job Portal VPC"
  value       = aws_vpc.jobportal.id
}

output "cidr_block" {
  description = "cidr ipadd"
  value       = aws_vpc.jobportal.cidr_block
}

output "bastion_instance_id" {
  value = aws_instance.bastion.id
}

output "bastion_public_ip" {
  value = aws_instance.bastion.public_ip
}

output "bastion_public_dns" {
  value = aws_instance.bastion.public_dns
}