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

# VPC CIDR
output "vpc_cidr" {
  description = "Job Portal VPC CIDR"
  value       = aws_vpc.jobportal.cidr_block
}

# Public subnet IDs
# output "public_subnet_ids" {
#   description = "Public subnet IDs"
#   value = [
#     for key in sort(keys(aws_subnet.public)) :
#     aws_subnet.public[key].id
#   ]
# }

output "public_subnet_ids" {
  description = "Public subnet IDs"

  value = aws_subnet.public[*].id
}

# Private subnet IDs
# output "private_subnet_ids" {
#   description = "All private subnet IDs"
#   value = {
#     for key, subnet in aws_subnet.private :
#     key => subnet.id
#   }
# }

# Web subnet IDs
output "web_subnet_ids" {
  description = "Private Web subnet IDs"
  value = [
    for key in sort(keys(aws_subnet.private)) :
    aws_subnet.private[key].id
    if aws_subnet.private[key].tags["Tier"] == "web"
  ]
}

# App subnet IDs
output "app_subnet_ids" {
  description = "Private App subnet IDs"
  value = [
    for key in sort(keys(aws_subnet.private)) :
    aws_subnet.private[key].id
    if aws_subnet.private[key].tags["Tier"] == "app"
  ]
}

# Database subnet IDs
output "db_subnet_ids" {
  description = "Private Database subnet IDs"
  value = [
    for key in sort(keys(aws_subnet.private)) :
    aws_subnet.private[key].id
    if aws_subnet.private[key].tags["Tier"] == "database"
  ]
}

# Public route table
output "public_route_table_id" {
  value = aws_route_table.public.id
}

# Private route table
output "private_route_table_id" {
  value = aws_route_table.private.id
}

# Internet Gateway
output "internet_gateway_id" {
  value = aws_internet_gateway.jobportal.id
}

# NAT Gateway
output "nat_gateway_id" {
  value = aws_nat_gateway.jobportal.id
}

output "nat_eip" {
  value = aws_eip.nat.public_ip
}