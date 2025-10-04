# Terraform configuration for Backend App on AWS EKS
# This file creates the infrastructure for Backend App on Amazon EKS

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.20"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.10"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region = var.aws_region
  
  default_tags {
    tags = {
      Project     = "backend-app-ecosystem"
      Environment = var.environment
      ManagedBy  = "terraform"
    }
  }
}

# Data sources
data "aws_caller_identity" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

# VPC Configuration
resource "aws_vpc" "backend_app_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.cluster_name}-vpc"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "backend_app_igw" {
  vpc_id = aws_vpc.backend_app_vpc.id

  tags = {
    Name = "${var.cluster_name}-igw"
  }
}

# Public Subnets
resource "aws_subnet" "backend_app_public_subnets" {
  count = length(var.availability_zones)

  vpc_id                  = aws_vpc.backend_app_vpc.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.cluster_name}-public-${count.index + 1}"
    "kubernetes.io/role/elb" = "1"
  }
}

# Private Subnets
resource "aws_subnet" "backend_app_private_subnets" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.backend_app_vpc.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${var.cluster_name}-private-${count.index + 1}"
    "kubernetes.io/role/internal-elb" = "1"
  }
}

# Route Table for Public Subnets
resource "aws_route_table" "backend_app_public_rt" {
  vpc_id = aws_vpc.backend_app_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.backend_app_igw.id
  }

  tags = {
    Name = "${var.cluster_name}-public-rt"
  }
}

# Route Table Associations for Public Subnets
resource "aws_route_table_association" "backend_app_public_rta" {
  count = length(aws_subnet.backend_app_public_subnets)

  subnet_id      = aws_subnet.backend_app_public_subnets[count.index].id
  route_table_id = aws_route_table.backend_app_public_rt.id
}

# NAT Gateway
resource "aws_eip" "backend_app_nat_eip" {
  count = length(var.availability_zones)

  domain = "vpc"
  depends_on = [aws_internet_gateway.backend_app_igw]

  tags = {
    Name = "${var.cluster_name}-nat-eip-${count.index + 1}"
  }
}

resource "aws_nat_gateway" "backend_app_nat_gw" {
  count = length(var.availability_zones)

  allocation_id = aws_eip.backend_app_nat_eip[count.index].id
  subnet_id     = aws_subnet.backend_app_public_subnets[count.index].id

  tags = {
    Name = "${var.cluster_name}-nat-gw-${count.index + 1}"
  }

  depends_on = [aws_internet_gateway.backend_app_igw]
}

# Route Tables for Private Subnets
resource "aws_route_table" "backend_app_private_rt" {
  count = length(var.availability_zones)

  vpc_id = aws_vpc.backend_app_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.backend_app_nat_gw[count.index].id
  }

  tags = {
    Name = "${var.cluster_name}-private-rt-${count.index + 1}"
  }
}

# Route Table Associations for Private Subnets
resource "aws_route_table_association" "backend_app_private_rta" {
  count = length(aws_subnet.backend_app_private_subnets)

  subnet_id      = aws_subnet.backend_app_private_subnets[count.index].id
  route_table_id = aws_route_table.backend_app_private_rt[count.index].id
}

# Security Groups
resource "aws_security_group" "backend_app_eks_cluster" {
  name_prefix = "${var.cluster_name}-eks-cluster-"
  vpc_id      = aws_vpc.backend_app_vpc.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.cluster_name}-eks-cluster-sg"
  }
}

resource "aws_security_group" "backend_app_eks_node" {
  name_prefix = "${var.cluster_name}-eks-node-"
  vpc_id      = aws_vpc.backend_app_vpc.id

  ingress {
    from_port = 0
    to_port   = 65535
    protocol  = "tcp"
    self      = true
  }

  ingress {
    from_port       = 1025
    to_port         = 65535
    protocol        = "tcp"
    security_groups = [aws_security_group.backend_app_eks_cluster.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.cluster_name}-eks-node-sg"
  }
}

# EKS Cluster
resource "aws_eks_cluster" "backend_app_cluster" {
  name     = var.cluster_name
  role_arn = aws_iam_role.backend_app_cluster_role.arn
  version  = var.kubernetes_version

  vpc_config {
    subnet_ids              = concat(aws_subnet.backend_app_public_subnets[*].id, aws_subnet.backend_app_private_subnets[*].id)
    security_group_ids      = [aws_security_group.backend_app_eks_cluster.id]
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = ["0.0.0.0/0"]
  }

  depends_on = [
    aws_iam_role_policy_attachment.backend_app_cluster_policy,
    aws_cloudwatch_log_group.backend_app_cluster_logs,
  ]

  tags = {
    Name = var.cluster_name
  }
}

# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "backend_app_cluster_logs" {
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = 7

  tags = {
    Name = "${var.cluster_name}-logs"
  }
}

# EKS Node Group
resource "aws_eks_node_group" "backend_app_nodes" {
  cluster_name    = aws_eks_cluster.backend_app_cluster.name
  node_group_name = "${var.cluster_name}-nodes"
  node_role_arn   = aws_iam_role.backend_app_node_role.arn
  subnet_ids      = aws_subnet.backend_app_private_subnets[*].id

  capacity_type  = "ON_DEMAND"
  instance_types = var.node_instance_types

  scaling_config {
    desired_size = var.node_desired_size
    max_size     = var.node_max_size
    min_size     = var.node_min_size
  }

  update_config {
    max_unavailable = 1
  }

  depends_on = [
    aws_iam_role_policy_attachment.backend_app_node_policy,
    aws_iam_role_policy_attachment.backend_app_cni_policy,
    aws_iam_role_policy_attachment.backend_app_ecr_policy,
  ]

  tags = {
    Name = "${var.cluster_name}-nodes"
  }
}

# IAM Roles
resource "aws_iam_role" "backend_app_cluster_role" {
  name = "${var.cluster_name}-cluster-role"

  assume_role_policy = jsonencode({
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "eks.amazonaws.com"
      }
    }]
    Version = "2012-10-17"
  })
}

resource "aws_iam_role" "backend_app_node_role" {
  name = "${var.cluster_name}-node-role"

  assume_role_policy = jsonencode({
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
    Version = "2012-10-17"
  })
}

# IAM Role Policy Attachments
resource "aws_iam_role_policy_attachment" "backend_app_cluster_policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
  role       = aws_iam_role.backend_app_cluster_role.name
}

resource "aws_iam_role_policy_attachment" "backend_app_node_policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
  role       = aws_iam_role.backend_app_node_role.name
}

resource "aws_iam_role_policy_attachment" "backend_app_cni_policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
  role       = aws_iam_role.backend_app_node_role.name
}

resource "aws_iam_role_policy_attachment" "backend_app_ecr_policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  role       = aws_iam_role.backend_app_node_role.name
}

# ECR Repository for Backend App
resource "aws_ecr_repository" "backend_app_repo" {
  name                 = "backend-app"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = "backend-app-ecr-repo"
  }
}

# Application Load Balancer
resource "aws_lb" "backend_app_alb" {
  name               = "${var.cluster_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.backend_app_alb.id]
  subnets            = aws_subnet.backend_app_public_subnets[*].id

  enable_deletion_protection = false

  tags = {
    Name = "${var.cluster_name}-alb"
  }
}

# Security Group for ALB
resource "aws_security_group" "backend_app_alb" {
  name_prefix = "${var.cluster_name}-alb-"
  vpc_id      = aws_vpc.backend_app_vpc.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.cluster_name}-alb-sg"
  }
}

# Target Group for Backend App
resource "aws_lb_target_group" "backend_app_tg" {
  name     = "${var.cluster_name}-tg"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = aws_vpc.backend_app_vpc.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/health"
    matcher             = "200"
    port                = "traffic-port"
    protocol            = "HTTP"
  }

  tags = {
    Name = "${var.cluster_name}-tg"
  }
}

# ALB Listener
resource "aws_lb_listener" "backend_app_listener" {
  load_balancer_arn = aws_lb.backend_app_alb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend_app_tg.arn
  }
}

# CloudFront Distribution (Optional)
resource "aws_cloudfront_distribution" "backend_app_cdn" {
  count = var.enable_cloudfront ? 1 : 0

  origin {
    domain_name = aws_lb.backend_app_alb.dns_name
    origin_id   = "${var.cluster_name}-alb"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"

  default_cache_behavior {
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "${var.cluster_name}-alb"
    compress               = true
    viewer_protocol_policy = "redirect-to-https"

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    min_ttl     = 0
    default_ttl = 3600
    max_ttl     = 86400
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = {
    Name = "${var.cluster_name}-cloudfront"
  }
}
