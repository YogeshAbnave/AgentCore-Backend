# Outputs for SRE Agent Demo Backend Deployment

output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.sre_backend.id
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.sre_backend.public_ip
}

output "instance_public_dns" {
  description = "Public DNS name of the EC2 instance"
  value       = aws_instance.sre_backend.public_dns
}

output "load_balancer_dns" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.sre_backend_alb.dns_name
}

output "load_balancer_zone_id" {
  description = "Zone ID of the Application Load Balancer"
  value       = aws_lb.sre_backend_alb.zone_id
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.sre_backend_vpc.id
}

output "subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.sre_backend_public.id
}

output "security_group_id" {
  description = "ID of the security group"
  value       = aws_security_group.sre_backend_sg.id
}

# API Endpoints
output "api_endpoints" {
  description = "SRE Backend API endpoints"
  value = {
    k8s_api      = "http://${aws_lb.sre_backend_alb.dns_name}/k8s"
    logs_api     = "http://${aws_lb.sre_backend_alb.dns_name}/logs"
    metrics_api  = "http://${aws_lb.sre_backend_alb.dns_name}/metrics"
    runbooks_api = "http://${aws_lb.sre_backend_alb.dns_name}/runbooks"
  }
}

# Direct instance endpoints (for testing)
output "direct_endpoints" {
  description = "Direct instance API endpoints"
  value = {
    k8s_api      = "http://${aws_instance.sre_backend.public_ip}:8011"
    logs_api     = "http://${aws_instance.sre_backend.public_ip}:8012"
    metrics_api  = "http://${aws_instance.sre_backend.public_ip}:8013"
    runbooks_api = "http://${aws_instance.sre_backend.public_ip}:8014"
  }
}

# Health check URLs
output "health_check_urls" {
  description = "Health check URLs for all services"
  value = {
    k8s_health      = "http://${aws_instance.sre_backend.public_ip}:8011/"
    logs_health     = "http://${aws_instance.sre_backend.public_ip}:8012/health"
    metrics_health  = "http://${aws_instance.sre_backend.public_ip}:8013/health"
    runbooks_health = "http://${aws_instance.sre_backend.public_ip}:8014/health"
  }
}

# SSH connection command
output "ssh_connection" {
  description = "SSH connection command"
  value       = "ssh -i ~/.ssh/sre-backend-key ubuntu@${aws_instance.sre_backend.public_ip}"
}