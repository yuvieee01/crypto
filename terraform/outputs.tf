# ============================================================================
# Crypto Sentiment & Price Ticker — Outputs
# ============================================================================
# Surfaces key connection details after a successful `terraform apply`.
# ============================================================================

# ------------------------------
#  DevOps Server
# ------------------------------
output "devops_server_public_ip" {
  description = "Public IP address of the DevOps management EC2 instance."
  value       = aws_instance.devops_server.public_ip
}

output "devops_jenkins_url" {
  description = "URL for the Jenkins web UI on the DevOps server."
  value       = "http://${aws_instance.devops_server.public_ip}:8080"
}

output "devops_grafana_url" {
  description = "URL for the Grafana dashboard on the DevOps server."
  value       = "http://${aws_instance.devops_server.public_ip}:3000"
}

output "devops_prometheus_url" {
  description = "URL for the Prometheus web UI on the DevOps server."
  value       = "http://${aws_instance.devops_server.public_ip}:9090"
}

# ------------------------------
#  Elastic Beanstalk
# ------------------------------
output "elastic_beanstalk_url" {
  description = "Public CNAME (URL) of the Elastic Beanstalk environment."
  value       = aws_elastic_beanstalk_environment.crypto_ticker_env.cname
}
