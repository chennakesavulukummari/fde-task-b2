
variable "cidr_block" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability Zones"
  type        = list(string)

  default = [
    "us-east-1a",
    "us-east-1b"
  ]
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDR blocks"
  type        = list(string)

  default = [
    "10.0.1.0/28",
    "10.0.2.0/28"
  ]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for six private subnets"
  type        = map(string)

  default = {
    web_1 = "10.0.3.0/24"
    web_2 = "10.0.4.0/24"

    app_1 = "10.0.5.0/24"
    app_2 = "10.0.6.0/24"

    db_1 = "10.0.7.0/24"
    db_2 = "10.0.8.0/24"
  }
}

output "private_subnet_ids" {
  description = "All six private subnet IDs"
  value = {
    for key, subnet in aws_subnet.private :
    key => subnet.id
  }
}

# output "web_subnet_ids" {
#   value = [
#     for key, subnet in aws_subnet.private :
#     subnet.id if subnet.tags["Tier"] == "web"
#   ]
# }

# output "app_subnet_ids" {
#   value = [
#     for key, subnet in aws_subnet.private :
#     subnet.id if subnet.tags["Tier"] == "app"
#   ]
# }

# output "db_subnet_ids" {
#   value = [
#     for key, subnet in aws_subnet.private :
#     subnet.id if subnet.tags["Tier"] == "database"
#   ]
# }

variable "bastion_instance_type" {
  description = "Windows Bastion instance type"
  type        = string
  default     = "t3.medium"
}
