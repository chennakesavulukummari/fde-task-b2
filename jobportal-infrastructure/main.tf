data "terraform_remote_state" "layer_1" {
  backend = "s3"

  config = {
    bucket = var.layer1_state_bucket
    key    = var.layer1_state_key
    region = var.aws_region
  }
}

locals {
  vpc_id            = data.terraform_remote_state.layer_1.outputs.vpc_id
  public_subnet_ids = data.terraform_remote_state.layer_1.outputs.public_subnet_ids
  web_subnet_ids    = data.terraform_remote_state.layer_1.outputs.web_subnet_ids
  app_subnet_ids    = data.terraform_remote_state.layer_1.outputs.app_subnet_ids
  db_subnet_ids     = data.terraform_remote_state.layer_1.outputs.db_subnet_ids
}

# This reads the network outputs from your Layer 1 state. The output names must match the names in your actual Layer 1 outputs.tf
/*
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["225989338000"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}
*/
# We'll use Systems Manager Session Manager for private-instance administration, avoiding the need to open SSH access to these EC2 instances.

resource "aws_iam_role" "ec2" {
  name = "cloudbinary-${var.environment}-jobportal-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = {
    Environment = var.environment
    Application = var.application
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2" {
  name = "cloudbinary-${var.environment}-jobportal-ec2-profile"
  role = aws_iam_role.ec2.name
}

# Security groups

# ALB Security Group
resource "aws_security_group" "alb" {
  name        = "cloudbinary-${var.environment}-jobportal-alb-sg"
  description = "Allow HTTP and HTTPS from internet"
  vpc_id      = local.vpc_id

  tags = {
    Name        = "cloudbinary-${var.environment}-jobportal-alb-sg"
    Environment = var.environment
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from internet"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTPS from internet"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_all" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# UI Security Group
resource "aws_security_group" "ui" {
  name        = "cloudbinary-${var.environment}-jobportal-ui-sg"
  description = "Allow UI traffic from ALB"
  vpc_id      = local.vpc_id

  tags = {
    Name = "cloudbinary-${var.environment}-jobportal-ui-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "ui_from_alb" {
  security_group_id            = aws_security_group.ui.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "ui_all" {
  security_group_id = aws_security_group.ui.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# API Security Group
resource "aws_security_group" "api" {
  name        = "cloudbinary-${var.environment}-jobportal-api-sg"
  description = "Allow API traffic from ALB"
  vpc_id      = local.vpc_id

  tags = {
    Name = "cloudbinary-${var.environment}-jobportal-api-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "api_from_alb" {
  security_group_id            = aws_security_group.api.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "api_all" {
  security_group_id = aws_security_group.api.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# Database Security Group
resource "aws_security_group" "db" {
  name        = "cloudbinary-${var.environment}-jobportal-db-sg"
  description = "Allow MySQL from API instances"
  vpc_id      = local.vpc_id

  tags = {
    Name = "cloudbinary-${var.environment}-jobportal-db-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_api" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.api.id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "db_all" {
  security_group_id = aws_security_group.db.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# Note: The ALB is the only internet-facing application entry point. UI and API EC2 instances have no public IPs. The database accepts MySQL connections only from the API security group.

# Application Load Balancer

resource "aws_lb" "jobportal" {
  name               = "cloudbinary-${var.environment}-jobportal-alb"
  internal           = false
  load_balancer_type = "application"

  subnets         = local.public_subnet_ids
  security_groups = [aws_security_group.alb.id]

  enable_deletion_protection = false

  tags = {
    Name        = "cloudbinary-${var.environment}-jobportal-alb"
    Environment = var.environment
  }
}

resource "aws_lb_target_group" "ui" {
  name     = "cloudbinary-${var.environment}-jobportal-ui"
  port     = 80
  protocol = "HTTP"
  vpc_id   = local.vpc_id

  health_check {
    enabled             = true
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200-399"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "jobportal-ui-tg"
  }
}

resource "aws_lb_target_group" "api" {
  name     = "cloudbinary-${var.environment}-jobportal-api"
  port     = 8000
  protocol = "HTTP"
  vpc_id   = local.vpc_id

  health_check {
    enabled             = true
    path                = "/health"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "jobportal-api-tg"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.jobportal.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ui.arn
  }
}

resource "aws_lb_listener_rule" "api" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 10

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }
}

/*

This starts with HTTP for the initial infrastructure test.

Before production, add an ACM certificate and an HTTPS listener on port 443, then redirect HTTP to HTTPS.
*/

# UI infrastructure – Ubuntu EC2 Auto Scaling Group

/*

The UI instances will run in the two private Web subnets. 

Nginx will be installed during instance initialization. 

Layer 3 will deploy the actual Job Portal frontend.

*/

resource "aws_launch_template" "ui" {
  name_prefix = "cloudbinary-${var.environment}-jobportal-ui-"
  image_id    = var.image_id
  #image_id      = data.aws_ami.ubuntu.id
  instance_type = var.ui_instance_type

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2.name
  }

  vpc_security_group_ids = [aws_security_group.ui.id]

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -eux

    apt-get update -y
    apt-get install -y nginx

    systemctl enable nginx
    systemctl start nginx

    echo "<h1>Job Portal UI - Infrastructure Ready</h1>" \
      > /var/www/html/index.html
  EOF
  )

  block_device_mappings {
    device_name = "/dev/sda1"

    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name        = "cloudbinary-${var.environment}-jobportal-ui"
      Environment = var.environment
      Application = var.application
      Tier        = "Web"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_autoscaling_group" "ui" {
  name                = "cloudbinary-${var.environment}-jobportal-ui-asg"
  min_size            = var.ui_min_size
  desired_capacity    = var.ui_desired_capacity
  max_size            = var.ui_max_size
  vpc_zone_identifier = local.web_subnet_ids

  target_group_arns = [
    aws_lb_target_group.ui.arn
  ]

  health_check_type         = "ELB"
  health_check_grace_period = 180

  launch_template {
    id      = aws_launch_template.ui.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "cloudbinary-${var.environment}-jobportal-ui"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }
}

# API infrastructure – Ubuntu EC2 Auto Scaling Group

/*
The API instances will run in the two private App subnets. 

For now, we'll install Python and create a temporary health endpoint so the ALB can verify the instances. 

Layer 3 will deploy the actual FastAPI application.
*/

resource "aws_launch_template" "api" {
  name_prefix   = "cloudbinary-${var.environment}-jobportal-api-"
  image_id      = var.image_id
  instance_type = var.api_instance_type

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2.name
  }

  vpc_security_group_ids = [aws_security_group.api.id]

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -eux

    apt-get update -y
    apt-get install -y python3 python3-venv python3-pip

    mkdir -p /opt/jobportal-api

    cat > /opt/jobportal-api/health.py <<'PY'
    from http.server import BaseHTTPRequestHandler, HTTPServer

    class HealthHandler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/health":
                self.send_response(200)
                self.end_headers()
                self.wfile.write(b"healthy")
            else:
                self.send_response(404)
                self.end_headers()

    HTTPServer(("0.0.0.0", 8000), HealthHandler).serve_forever()
    PY

    cat > /etc/systemd/system/jobportal-health.service <<'SERVICE'
    [Unit]
    Description=Job Portal temporary health service
    After=network.target

    [Service]
    ExecStart=/usr/bin/python3 /opt/jobportal-api/health.py
    Restart=always
    User=root

    [Install]
    WantedBy=multi-user.target
    SERVICE

    systemctl daemon-reload
    systemctl enable jobportal-health
    systemctl start jobportal-health
  EOF
  )

  block_device_mappings {
    device_name = "/dev/sda1"

    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name        = "cloudbinary-${var.environment}-jobportal-api"
      Environment = var.environment
      Application = var.application
      Tier        = "App"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_autoscaling_group" "api" {
  name                = "cloudbinary-${var.environment}-jobportal-api-asg"
  min_size            = var.api_min_size
  desired_capacity    = var.api_desired_capacity
  max_size            = var.api_max_size
  vpc_zone_identifier = local.app_subnet_ids

  target_group_arns = [
    aws_lb_target_group.api.arn
  ]

  health_check_type         = "ELB"
  health_check_grace_period = 180

  launch_template {
    id      = aws_launch_template.api.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "cloudbinary-${var.environment}-jobportal-api"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }
}

# MySQL RDS database

/*
RDS DB subnet group using both private DB subnets.

MySQL database.
Encrypted storage.
Automated backups.
Secrets Manager-managed master password.
No public accessibility.
Multi-AZ controlled by db_multi_az (false for the initial Dev deployment to reduce cost).
*/

resource "aws_db_subnet_group" "jobportal" {
  name       = "cloudbinary-${var.environment}-jobportal-db-subnet-group"
  subnet_ids = local.db_subnet_ids

  tags = {
    Name        = "cloudbinary-${var.environment}-jobportal-db-subnet-group"
    Environment = var.environment
    Application = var.application
  }
}

resource "aws_db_instance" "jobportal" {
  identifier = "cloudbinary-${var.environment}-jobportal-mysql"

  engine         = "mysql"
  instance_class = var.db_instance_class

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = 100
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username

  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.jobportal.name
  vpc_security_group_ids = [aws_security_group.db.id]

  publicly_accessible = false
  multi_az            = var.db_multi_az

  backup_retention_period = 7
  deletion_protection     = false
  skip_final_snapshot     = true

  auto_minor_version_upgrade = true

  tags = {
    Name        = "cloudbinary-${var.environment}-jobportal-mysql"
    Environment = var.environment
    Application = var.application
    ManagedBy   = "terraform"
  }
}

/*

For production, enable deletion protection and take a final snapshot before deletion. 

Review the backup retention and Multi-AZ settings according to your recovery requirements.

*/