# SRE Agent Demo Backend - EC2 Deployment
terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Data sources
data "aws_availability_zones" "available" {
  state = "available"
}

# AMI Configuration
# Using hardcoded AMI IDs for reliability
# Ubuntu 22.04 LTS AMI IDs by region (updated December 2024)
locals {
  ami_map = {
    us-east-1    = "ami-0ecb62995f68bb549"  # Ubuntu 22.04 LTS (updated)
  }
}

# Fallback AMI lookup (only used if hardcoded AMI not available for region)
data "aws_ami" "ubuntu_fallback" {
  count       = contains(keys(local.ami_map), var.aws_region) ? 0 : 1
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-*-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

# Local values for AMI selection
locals {
  # Choose AMI ID - use hardcoded map first, fallback to dynamic lookup
  ami_id = contains(keys(local.ami_map), var.aws_region) ? local.ami_map[var.aws_region] : data.aws_ami.ubuntu_fallback[0].id
}

# VPC and Networking
resource "aws_vpc" "sre_backend_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "sre-backend-vpc"
    Environment = var.environment
    Project     = "sre-agent-demo"
  }
}

resource "aws_internet_gateway" "sre_backend_igw" {
  vpc_id = aws_vpc.sre_backend_vpc.id

  tags = {
    Name        = "sre-backend-igw"
    Environment = var.environment
  }
}

resource "aws_subnet" "sre_backend_public" {
  vpc_id                  = aws_vpc.sre_backend_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name        = "sre-backend-public-subnet-1"
    Environment = var.environment
  }
}

# Second subnet in different AZ for ALB requirement
resource "aws_subnet" "sre_backend_public_2" {
  vpc_id                  = aws_vpc.sre_backend_vpc.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true

  tags = {
    Name        = "sre-backend-public-subnet-2"
    Environment = var.environment
  }
}

resource "aws_route_table" "sre_backend_public" {
  vpc_id = aws_vpc.sre_backend_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.sre_backend_igw.id
  }

  tags = {
    Name        = "sre-backend-public-rt"
    Environment = var.environment
  }
}

resource "aws_route_table_association" "sre_backend_public" {
  subnet_id      = aws_subnet.sre_backend_public.id
  route_table_id = aws_route_table.sre_backend_public.id
}

resource "aws_route_table_association" "sre_backend_public_2" {
  subnet_id      = aws_subnet.sre_backend_public_2.id
  route_table_id = aws_route_table.sre_backend_public.id
}

# Security Group
resource "aws_security_group" "sre_backend_sg" {
  name_prefix = "sre-backend-"
  vpc_id      = aws_vpc.sre_backend_vpc.id

  # SSH access
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidrs
  }

  # HTTP access for health checks
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # HTTPS access
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # SRE Backend API ports
  ingress {
    from_port   = 8011
    to_port     = 8014
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SRE Backend API ports (K8s, Logs, Metrics, Runbooks)"
  }

  # All outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "sre-backend-sg"
    Environment = var.environment
  }
}

# Key Pair
resource "aws_key_pair" "sre_backend_key" {
  key_name   = "sre-backend-key-${var.environment}"
  public_key = var.ssh_public_key

  tags = {
    Name        = "sre-backend-key"
    Environment = var.environment
  }
}

# IAM Role for EC2 instance
resource "aws_iam_role" "sre_backend_role" {
  name = "sre-backend-ec2-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "sre-backend-role"
    Environment = var.environment
  }
}

# IAM policy for accessing AWS services (if needed)
resource "aws_iam_role_policy" "sre_backend_policy" {
  name = "sre-backend-policy"
  role = aws_iam_role.sre_backend_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "bedrock-agentcore:*",
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "sre_backend_profile" {
  name = "sre-backend-profile-${var.environment}"
  role = aws_iam_role.sre_backend_role.name
}

# Application Load Balancer
resource "aws_lb" "sre_backend_alb" {
  name               = "sre-backend-alb-${var.environment}"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.sre_backend_sg.id]
  subnets            = [aws_subnet.sre_backend_public.id, aws_subnet.sre_backend_public_2.id]

  enable_deletion_protection = false

  tags = {
    Name        = "sre-backend-alb"
    Environment = var.environment
  }
}

# Target Groups for each service
resource "aws_lb_target_group" "k8s_api" {
  name     = "sre-k8s-api-${var.environment}"
  port     = 8011
  protocol = "HTTP"
  vpc_id   = aws_vpc.sre_backend_vpc.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = {
    Name        = "sre-k8s-api-tg"
    Environment = var.environment
  }
}

resource "aws_lb_target_group" "logs_api" {
  name     = "sre-logs-api-${var.environment}"
  port     = 8012
  protocol = "HTTP"
  vpc_id   = aws_vpc.sre_backend_vpc.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = {
    Name        = "sre-logs-api-tg"
    Environment = var.environment
  }
}

resource "aws_lb_target_group" "metrics_api" {
  name     = "sre-metrics-api-${var.environment}"
  port     = 8013
  protocol = "HTTP"
  vpc_id   = aws_vpc.sre_backend_vpc.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = {
    Name        = "sre-metrics-api-tg"
    Environment = var.environment
  }
}

resource "aws_lb_target_group" "runbooks_api" {
  name     = "sre-runbooks-api-${var.environment}"
  port     = 8014
  protocol = "HTTP"
  vpc_id   = aws_vpc.sre_backend_vpc.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = {
    Name        = "sre-runbooks-api-tg"
    Environment = var.environment
  }
}

# ALB Listeners
resource "aws_lb_listener" "sre_backend_listener" {
  load_balancer_arn = aws_lb.sre_backend_alb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "SRE Agent Demo Backend - Use specific API endpoints"
      status_code  = "200"
    }
  }
}

# ALB Listener Rules for routing
resource "aws_lb_listener_rule" "k8s_api_rule" {
  listener_arn = aws_lb_listener.sre_backend_listener.arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.k8s_api.arn
  }

  condition {
    path_pattern {
      values = ["/k8s/*", "/pods/*", "/deployments/*", "/events/*", "/nodes/*"]
    }
  }
}

resource "aws_lb_listener_rule" "logs_api_rule" {
  listener_arn = aws_lb_listener.sre_backend_listener.arn
  priority     = 200

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.logs_api.arn
  }

  condition {
    path_pattern {
      values = ["/logs/*"]
    }
  }
}

resource "aws_lb_listener_rule" "metrics_api_rule" {
  listener_arn = aws_lb_listener.sre_backend_listener.arn
  priority     = 300

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.metrics_api.arn
  }

  condition {
    path_pattern {
      values = ["/metrics/*"]
    }
  }
}

resource "aws_lb_listener_rule" "runbooks_api_rule" {
  listener_arn = aws_lb_listener.sre_backend_listener.arn
  priority     = 400

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.runbooks_api.arn
  }

  condition {
    path_pattern {
      values = ["/runbooks/*"]
    }
  }
}

# EC2 Instance
resource "aws_instance" "sre_backend" {
  ami                    = local.ami_id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.sre_backend_key.key_name
  vpc_security_group_ids = [aws_security_group.sre_backend_sg.id]
  subnet_id              = aws_subnet.sre_backend_public.id
  iam_instance_profile   = aws_iam_instance_profile.sre_backend_profile.name

  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    backend_domain = var.backend_domain != "" ? var.backend_domain : aws_lb.sre_backend_alb.dns_name
  }))

  root_block_device {
    volume_type = "gp3"
    volume_size = 20
    encrypted   = true
  }

  tags = {
    Name        = "sre-backend-server"
    Environment = var.environment
    Project     = "sre-agent-demo"
  }
}

# Target Group Attachments
resource "aws_lb_target_group_attachment" "k8s_api" {
  target_group_arn = aws_lb_target_group.k8s_api.arn
  target_id        = aws_instance.sre_backend.id
  port             = 8011
}

resource "aws_lb_target_group_attachment" "logs_api" {
  target_group_arn = aws_lb_target_group.logs_api.arn
  target_id        = aws_instance.sre_backend.id
  port             = 8012
}

resource "aws_lb_target_group_attachment" "metrics_api" {
  target_group_arn = aws_lb_target_group.metrics_api.arn
  target_id        = aws_instance.sre_backend.id
  port             = 8013
}

resource "aws_lb_target_group_attachment" "runbooks_api" {
  target_group_arn = aws_lb_target_group.runbooks_api.arn
  target_id        = aws_instance.sre_backend.id
  port             = 8014
}