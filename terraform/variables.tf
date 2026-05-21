# ============================================================================
# Crypto Sentiment & Price Ticker — Terraform Variables
# ============================================================================
# This file defines all input variables used across the infrastructure.
# Override defaults via terraform.tfvars or -var flags at plan/apply time.
# ============================================================================

# ------------------------------
#  AWS Region
# ------------------------------
variable "aws_region" {
  description = "AWS region where all resources will be provisioned."
  type        = string
  default     = "us-east-1"
}

# ------------------------------
#  SSH Key Pair
# ------------------------------
variable "ssh_key_name" {
  description = "Name of an existing EC2 Key Pair for SSH access to instances. Must be created beforehand in the AWS Console."
  type        = string
  # No default — the caller MUST supply this value.
}

# ------------------------------
#  Instance Types
# ------------------------------
variable "devops_instance_type" {
  description = "EC2 instance type for the DevOps management server (Jenkins, Prometheus, Grafana)."
  type        = string
  default     = "t3.micro"
}

variable "eb_instance_type" {
  description = "EC2 instance type for the Elastic Beanstalk application environment."
  type        = string
  default     = "t3.micro"
}

# ------------------------------
#  Elastic Beanstalk Application
# ------------------------------
variable "app_name" {
  description = "Name of the Elastic Beanstalk application."
  type        = string
  default     = "crypto-ticker"
}

variable "eb_environment_name" {
  description = "Name of the Elastic Beanstalk environment."
  type        = string
  default     = "crypto-ticker-env"
}

# ------------------------------
#  Docker Image
# ------------------------------
variable "docker_image" {
  description = "Fully-qualified Docker Hub image for the FastAPI crypto ticker app. Replace the placeholder with your actual image."
  type        = string
  default     = "yourdockerhubusername/crypto-ticker:latest"
}

# ------------------------------
#  Network Access Control
# ------------------------------
variable "allowed_ssh_cidr" {
  description = "CIDR block allowed to reach SSH, Jenkins, Grafana, and Prometheus on the DevOps server. WARNING: The default 0.0.0.0/0 opens access to the entire internet — restrict this to your own IP (e.g. \"203.0.113.42/32\") in production."
  type        = string
  default     = "0.0.0.0/0"
}
