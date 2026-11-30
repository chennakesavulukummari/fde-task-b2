# Creating VPC
resource "aws_vpc" "jobportal" {
  cidr_block       = var.cidr_block
  instance_tenancy = "default"

  # Argument Reference

  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "cloudbinary-dev-us-east-1-jobportal-vpc"
    Environment = "dev"
    Owner       = "platform-jobportal@cloudbinary.in"
    Application = "Job Portal"
    CostCenter  = "CC-2026"
    ManagedBy   = "terraform"
  }
}

# Attribute Reference

# Subnets


# Public Subnets

resource "aws_subnet" "public" {
  count = length(var.public_subnet_cidrs)

  vpc_id = aws_vpc.jobportal.id

  cidr_block = var.public_subnet_cidrs[count.index]

  availability_zone = var.availability_zones[count.index]

  map_public_ip_on_launch = true

  tags = {
    Name        = "cloudbinary-dev-public-${count.index + 1}"
    Environment = "dev"
    Application = "Job Portal"
    Tier        = "Public"
    ManagedBy   = "terraform"
  }
}

# 

locals {
  private_subnets = {
    web_1 = {
      tier = "web"
      az   = "us-east-1a"
    }
    web_2 = {
      tier = "web"
      az   = "us-east-1b"
    }
    app_1 = {
      tier = "app"
      az   = "us-east-1a"
    }
    app_2 = {
      tier = "app"
      az   = "us-east-1b"
    }
    db_1 = {
      tier = "database"
      az   = "us-east-1a"
    }
    db_2 = {
      tier = "database"
      az   = "us-east-1b"
    }
  }
}

resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id            = aws_vpc.jobportal.id
  cidr_block        = var.private_subnet_cidrs[each.key]
  availability_zone = each.value.az

  map_public_ip_on_launch = false

  tags = {
    Name        = "cloudbinary-dev-private-${each.key}"
    Environment = "dev"
    Application = "Job Portal"
    Tier        = each.value.tier
    ManagedBy   = "terraform"
  }
}

# Create the Internet Gateway

resource "aws_internet_gateway" "jobportal" {
  vpc_id = aws_vpc.jobportal.id

  tags = {
    Name        = "cloudbinary-dev-jobportal-igw"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

# Create Public Route Table

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.jobportal.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.jobportal.id
  }

  tags = {
    Name        = "cloudbinary-dev-public-rtb"
    Environment = "dev"
    Tier        = "Public"
    ManagedBy   = "terraform"
  }
}

# Associate both public subnets

resource "aws_route_table_association" "public" {
  count = length(aws_subnet.public)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Create Private Route Table
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.jobportal.id

  tags = {
    Name        = "cloudbinary-dev-private-rtb"
    Environment = "dev"
    Tier        = "Private"
    ManagedBy   = "terraform"
  }
}

# Associate all six private subnets
resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# Allocate an Elastic IP
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name        = "cloudbinary-dev-jobportal-nat-eip"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

# Create the NAT Gateway
resource "aws_nat_gateway" "jobportal" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name        = "cloudbinary-dev-jobportal-nat"
    Environment = "dev"
    ManagedBy   = "terraform"
  }

  depends_on = [
    aws_internet_gateway.jobportal
  ]
}
# Add NAT Gateway route to the Private Route Table
resource "aws_route" "private_nat" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.jobportal.id
}
