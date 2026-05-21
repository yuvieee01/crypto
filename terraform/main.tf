# ============================================================================
# Crypto Sentiment & Price Ticker — Main Infrastructure
# ============================================================================
# Provisions:
#   1. DevOps EC2 instance (Jenkins + Prometheus + Grafana via Docker Compose)
#   2. Elastic Beanstalk application & environment (FastAPI crypto ticker)
#   3. Supporting security groups and IAM roles
# ============================================================================

# ----------------------------------------------------------------------
#  Provider
# ----------------------------------------------------------------------
provider "aws" {
  region = var.aws_region
}

# ----------------------------------------------------------------------
#  Data Source — Latest Amazon Linux 2023 AMI
# ----------------------------------------------------------------------
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# ======================================================================
#  SECURITY GROUPS
# ======================================================================

# ----------------------------------------------------------------------
#  Security Group — DevOps EC2 (Jenkins, Prometheus, Grafana)
# ----------------------------------------------------------------------
resource "aws_security_group" "devops_sg" {
  name        = "${var.app_name}-devops-sg"
  description = "Allow SSH and DevOps tool access to the management server"

  # --- Ingress Rules ---

  # SSH
  ingress {
    description = "SSH access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  # Jenkins UI
  ingress {
    description = "Jenkins web UI"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  # Grafana UI
  ingress {
    description = "Grafana web UI"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  # Prometheus UI
  ingress {
    description = "Prometheus web UI"
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  # --- Egress ---
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${var.app_name}-devops-sg"
    Project = var.app_name
  }
}

# ----------------------------------------------------------------------
#  Security Group — Elastic Beanstalk Instances
# ----------------------------------------------------------------------
resource "aws_security_group" "eb_sg" {
  name        = "${var.app_name}-eb-sg"
  description = "Allow HTTP, app, and Prometheus scrape traffic to EB instances"

  # --- Ingress Rules ---

  # HTTP (load balancer / direct)
  ingress {
    description = "HTTP access"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # FastAPI app port
  ingress {
    description = "FastAPI application port"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Prometheus scrape from DevOps server
  ingress {
    description     = "Prometheus scrape from DevOps server"
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.devops_sg.id]
  }

  # --- Egress ---
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${var.app_name}-eb-sg"
    Project = var.app_name
  }
}

# ======================================================================
#  IAM — Elastic Beanstalk EC2 Role & Instance Profile
# ======================================================================

# Trust policy: allow EC2 to assume this role
data "aws_iam_policy_document" "eb_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eb_ec2_role" {
  name               = "${var.app_name}-eb-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.eb_assume_role.json

  tags = {
    Project = var.app_name
  }
}

# Attach required Elastic Beanstalk managed policies
resource "aws_iam_role_policy_attachment" "eb_web_tier" {
  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSElasticBeanstalkWebTier"
}

resource "aws_iam_role_policy_attachment" "eb_multicontainer_docker" {
  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSElasticBeanstalkMulticontainerDocker"
}

resource "aws_iam_role_policy_attachment" "eb_worker_tier" {
  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSElasticBeanstalkWorkerTier"
}

# Instance profile wraps the IAM role for EC2 use
resource "aws_iam_instance_profile" "eb_instance_profile" {
  name = "${var.app_name}-eb-instance-profile"
  role = aws_iam_role.eb_ec2_role.name
}

# ======================================================================
#  ELASTIC BEANSTALK — Application & Environment
# ======================================================================

# ----------------------------------------------------------------------
#  EB Application
# ----------------------------------------------------------------------
resource "aws_elastic_beanstalk_application" "crypto_ticker" {
  name        = var.app_name
  description = "Crypto Sentiment & Price Ticker FastAPI application"

  tags = {
    Project = var.app_name
  }
}

# ----------------------------------------------------------------------
#  EB Environment
# ----------------------------------------------------------------------
resource "aws_elastic_beanstalk_environment" "crypto_ticker_env" {
  name                = var.eb_environment_name
  application         = aws_elastic_beanstalk_application.crypto_ticker.name
  solution_stack_name = "64bit Amazon Linux 2023 v4.13.0 running Docker"

  # --- Instance type ---
  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "InstanceType"
    value     = var.eb_instance_type
  }

  # --- IAM instance profile ---
  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "IamInstanceProfile"
    value     = aws_iam_instance_profile.eb_instance_profile.name
  }

  # --- Security group ---
  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "SecurityGroups"
    value     = aws_security_group.eb_sg.name
  }

  # --- Single instance (no load balancer) ---
  setting {
    namespace = "aws:elasticbeanstalk:environment"
    name      = "EnvironmentType"
    value     = "SingleInstance"
  }

  # --- Application environment variable: PORT ---
  setting {
    namespace = "aws:elasticbeanstalk:application:environment"
    name      = "PORT"
    value     = "8000"
  }

  tags = {
    Project = var.app_name
  }
}

# ======================================================================
#  EC2 — DevOps Management Server
# ======================================================================

resource "aws_instance" "devops_server" {
  ami                         = data.aws_ami.amazon_linux_2023.id
  instance_type               = var.devops_instance_type
  key_name                    = var.ssh_key_name
  vpc_security_group_ids      = [aws_security_group.devops_sg.id]
  associate_public_ip_address = true

  # ---------- Bootstrap Script ----------
  # Installs Docker, Docker Compose v2 plugin, and Git on first boot.
  user_data = <<-EOF
    #!/bin/bash
    set -euxo pipefail

    # --- System updates ---
    dnf update -y

    # --- Docker ---
    dnf install -y docker
    systemctl start docker
    systemctl enable docker

    # --- Docker Compose v2 plugin ---
    mkdir -p /usr/local/lib/docker/cli-plugins
    curl -SL "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64" \
      -o /usr/local/lib/docker/cli-plugins/docker-compose
    chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

    # --- Git ---
    dnf install -y git

    # --- Allow ec2-user to run Docker without sudo ---
    usermod -aG docker ec2-user
  EOF

  tags = {
    Name    = "crypto-ticker-devops"
    Project = var.app_name
  }
}
