# SRE Agent Demo Backend - AWS EC2 Deployment

This Terraform configuration deploys the SRE Agent Demo Backend to AWS EC2 with a complete infrastructure setup including VPC, security groups, load balancer, and monitoring.

## 🏗️ Architecture

```
Internet Gateway
       |
   Load Balancer (ALB)
       |
   EC2 Instance (Ubuntu 22.04)
   ├── K8s API Server (Port 8011)
   ├── Logs API Server (Port 8012)
   ├── Metrics API Server (Port 8013)
   └── Runbooks API Server (Port 8014)
```

## 📋 Prerequisites

1. **AWS CLI configured** with appropriate credentials
2. **Terraform installed** (>= 1.0)
3. **SSH key pair** for EC2 access

## 🚀 Quick Deployment

### 1. Prepare Configuration

```bash
# Clone or copy the terraform files
cd terraform/

# Copy and customize variables
cp terraform.tfvars.example terraform.tfvars
```

### 2. Edit terraform.tfvars

```hcl
# Required: Add your SSH public key
ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2E... your-key-here"

# Optional: Restrict SSH access to your IP
allowed_ssh_cidrs = ["YOUR.IP.ADDRESS/32"]

# Optional: Set custom domain
backend_domain = "sre-backend.yourdomain.com"
```

### 3. Deploy Infrastructure

```bash
# Initialize Terraform
terraform init

# Review the deployment plan
terraform plan

# Deploy the infrastructure
terraform apply
```

### 4. Upload Application Code

After deployment, upload your SRE backend code to the EC2 instance:

```bash
# Get the instance IP from Terraform output
INSTANCE_IP=$(terraform output -raw instance_public_ip)

# Upload the application code
scp -r ../data ../servers ../config_utils.py ../openapi_specs ubuntu@$INSTANCE_IP:/opt/sre-backend/

# SSH into the instance
ssh ubuntu@$INSTANCE_IP

# Run the deployment script
sudo /opt/sre-backend/deploy.sh
```

### 5. Start Services

```bash
# Enable and start all services
sudo systemctl daemon-reload
sudo systemctl enable sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api
sudo systemctl start sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api

# Restart nginx
sudo systemctl restart nginx

# Check service status
sudo /opt/sre-backend/health-check.sh
```

## 🔍 Verification

### Check Terraform Outputs

```bash
# View all outputs
terraform output

# Get specific endpoints
terraform output api_endpoints
terraform output health_check_urls
```

### Test API Endpoints

```bash
# Get the load balancer DNS name
ALB_DNS=$(terraform output -raw load_balancer_dns)

# Test through load balancer
curl http://$ALB_DNS/health
curl http://$ALB_DNS/k8s/
curl http://$ALB_DNS/logs/health
curl http://$ALB_DNS/metrics/health
curl http://$ALB_DNS/runbooks/health

# Test direct instance access
INSTANCE_IP=$(terraform output -raw instance_public_ip)
curl http://$INSTANCE_IP:8011/
curl http://$INSTANCE_IP:8012/health
curl http://$INSTANCE_IP:8013/health
curl http://$INSTANCE_IP:8014/health
```

## 📊 Monitoring & Troubleshooting

### Service Status

```bash
# SSH into the instance
ssh ubuntu@$(terraform output -raw instance_public_ip)

# Check all services
sudo systemctl status sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api nginx

# View logs
sudo journalctl -u sre-k8s-api -f
sudo journalctl -u sre-logs-api -f
sudo journalctl -u sre-metrics-api -f
sudo journalctl -u sre-runbooks-api -f

# Run health check
sudo /opt/sre-backend/health-check.sh
```

### Load Balancer Health

```bash
# Check target group health in AWS Console or CLI
aws elbv2 describe-target-health --target-group-arn $(terraform output -raw target_group_arn)
```

## 🔧 Configuration

### Environment Variables

The deployment sets up these environment variables:

- `BACKEND_DOMAIN`: Set to your custom domain or ALB DNS name
- `PATH`: Includes the Python virtual environment

### Service Configuration

Each API server runs as a systemd service:

- `sre-k8s-api.service` - Port 8011
- `sre-logs-api.service` - Port 8012  
- `sre-metrics-api.service` - Port 8013
- `sre-runbooks-api.service` - Port 8014

### Nginx Reverse Proxy

Nginx provides reverse proxy functionality:

- `/k8s/*` → `localhost:8011`
- `/logs/*` → `localhost:8012`
- `/metrics/*` → `localhost:8013`
- `/runbooks/*` → `localhost:8014`

## 🔒 Security Features

- **VPC with public subnet** for controlled network access
- **Security groups** with minimal required ports
- **IAM roles** with least privilege access
- **Encrypted EBS volumes**
- **SSH key-based authentication**

## 💰 Cost Optimization

- **t3.medium instance** (adjust based on load)
- **GP3 EBS volumes** for cost-effective storage
- **Application Load Balancer** for high availability
- **Auto-scaling ready** (can be added later)

## 🧹 Cleanup

To destroy the infrastructure:

```bash
terraform destroy
```

## 📝 Customization

### Instance Size

Modify `instance_type` in `terraform.tfvars`:

```hcl
instance_type = "t3.large"  # For higher load
instance_type = "t3.small"  # For development
```

### Multi-AZ Deployment

To deploy across multiple availability zones, modify the subnet configuration in `main.tf`.

### SSL/TLS

To add SSL support:

1. Obtain SSL certificates
2. Configure ALB listener for HTTPS
3. Update security groups for port 443

### Custom Domain

1. Set `backend_domain` in `terraform.tfvars`
2. Create DNS records pointing to the ALB
3. Configure SSL certificates if needed

## 🆘 Support

For issues:

1. Check service logs: `sudo journalctl -u sre-*-api`
2. Verify network connectivity: `curl localhost:8011`
3. Check AWS resources in the console
4. Review Terraform state: `terraform show`

## 📚 Additional Resources

- [AWS EC2 Documentation](https://docs.aws.amazon.com/ec2/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [FastAPI Deployment Guide](https://fastapi.tiangolo.com/deployment/)
- [Nginx Configuration](https://nginx.org/en/docs/)