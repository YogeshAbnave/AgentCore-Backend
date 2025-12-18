# 🚀 SRE Agent Demo Backend - EC2 Deployment Guide

This guide provides complete instructions for deploying the SRE Agent Demo Backend to AWS EC2 using Terraform.

## 📋 Overview

The deployment creates:
- **VPC with public subnet** for network isolation
- **EC2 instance** (Ubuntu 22.04) running all API servers
- **Application Load Balancer** for high availability and routing
- **Security groups** with minimal required access
- **IAM roles** for AWS service access
- **4 API servers** running on ports 8011-8014

## 🏗️ Architecture

```
Internet → ALB → EC2 Instance
                 ├── K8s API (8011)
                 ├── Logs API (8012)
                 ├── Metrics API (8013)
                 └── Runbooks API (8014)
```

## 📋 Prerequisites

### Required Software
1. **AWS CLI** - [Install Guide](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
2. **Terraform** - [Install Guide](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/install-cli)
3. **SSH Client** (OpenSSH or PuTTY)

### AWS Setup
1. **AWS Account** with appropriate permissions
2. **AWS CLI configured** with credentials
3. **EC2 Key Pair** (optional - script can generate one)

### Verify Prerequisites

**Windows (PowerShell):**
```powershell
# Check AWS CLI
aws --version
aws sts get-caller-identity

# Check Terraform
terraform --version

# Check SSH
ssh -V
```

**Linux/macOS (Bash):**
```bash
# Check AWS CLI
aws --version
aws sts get-caller-identity

# Check Terraform
terraform --version

# Check SSH
ssh -V
```

## 🚀 Quick Deployment

### Option 1: Automated Script (Recommended)

**Windows:**
```powershell
# Run PowerShell as Administrator
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
.\Deploy-ToEC2.ps1
```

**Linux/macOS:**
```bash
# Make script executable and run
chmod +x deploy-to-ec2.sh
./deploy-to-ec2.sh
```

### Option 2: Manual Deployment

#### Step 1: Configure Terraform Variables

```bash
cd terraform/
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
```hcl
# Required: Add your SSH public key
ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2E... your-key-here"

# Optional: Restrict SSH access
allowed_ssh_cidrs = ["YOUR.IP.ADDRESS/32"]

# Optional: Custom settings
aws_region = "us-east-1"
instance_type = "t3.medium"
environment = "dev"
```

#### Step 2: Deploy Infrastructure

```bash
# Initialize and deploy
terraform init
terraform plan
terraform apply
```

#### Step 3: Upload Application Code

```bash
# Get instance IP
INSTANCE_IP=$(terraform output -raw instance_public_ip)

# Upload code
scp -r ../data ../servers ../config_utils.py ../openapi_specs ubuntu@$INSTANCE_IP:/opt/sre-backend/
```

#### Step 4: Start Services

```bash
# SSH to instance
ssh ubuntu@$INSTANCE_IP

# Install dependencies and start services
cd /opt/sre-backend
source venv/bin/activate
pip install -r requirements.txt

# Start services
sudo systemctl daemon-reload
sudo systemctl enable sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api
sudo systemctl start sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api
sudo systemctl restart nginx
```

## 🔍 Verification

### Check Deployment Status

```bash
# Get outputs
terraform output

# Test endpoints
INSTANCE_IP=$(terraform output -raw instance_public_ip)
ALB_DNS=$(terraform output -raw load_balancer_dns)

# Test direct instance access
curl http://$INSTANCE_IP:8011/
curl http://$INSTANCE_IP:8012/health
curl http://$INSTANCE_IP:8013/health
curl http://$INSTANCE_IP:8014/health

# Test load balancer
curl http://$ALB_DNS/health
```

### Health Check Script

```bash
# SSH to instance and run health check
ssh ubuntu@$INSTANCE_IP
sudo /opt/sre-backend/health-check.sh
```

## 📊 API Endpoints

### Direct Instance Access
- **K8s API**: `http://INSTANCE_IP:8011/`
- **Logs API**: `http://INSTANCE_IP:8012/health`
- **Metrics API**: `http://INSTANCE_IP:8013/health`
- **Runbooks API**: `http://INSTANCE_IP:8014/health`

### Via Load Balancer
- **Health Check**: `http://ALB_DNS/health`
- **K8s API**: `http://ALB_DNS/k8s/`
- **Logs API**: `http://ALB_DNS/logs/`
- **Metrics API**: `http://ALB_DNS/metrics/`
- **Runbooks API**: `http://ALB_DNS/runbooks/`

### API Documentation
Add `/docs` to any endpoint for Swagger documentation:
- `http://INSTANCE_IP:8011/docs`
- `http://INSTANCE_IP:8012/docs`
- etc.

## 🔧 Configuration

### Environment Variables

The deployment sets these environment variables:
- `BACKEND_DOMAIN`: Custom domain or ALB DNS name
- `PATH`: Includes Python virtual environment

### Service Configuration

Each API runs as a systemd service:
```bash
# Check service status
sudo systemctl status sre-k8s-api
sudo systemctl status sre-logs-api
sudo systemctl status sre-metrics-api
sudo systemctl status sre-runbooks-api

# View logs
sudo journalctl -u sre-k8s-api -f
```

### Nginx Configuration

Nginx provides reverse proxy:
- `/k8s/*` → `localhost:8011`
- `/logs/*` → `localhost:8012`
- `/metrics/*` → `localhost:8013`
- `/runbooks/*` → `localhost:8014`

## 🛠️ Troubleshooting

### Common Issues

#### Services Not Starting
```bash
# Check service status
sudo systemctl status sre-k8s-api

# Check logs
sudo journalctl -u sre-k8s-api -n 50

# Restart service
sudo systemctl restart sre-k8s-api
```

#### Port Access Issues
```bash
# Check if ports are listening
sudo netstat -tlnp | grep :801

# Check security group rules in AWS Console
# Ensure ports 8011-8014 are open
```

#### Load Balancer Health Checks Failing
```bash
# Check target group health in AWS Console
# Verify services are responding on correct ports
curl localhost:8011/
```

#### SSH Connection Issues
```bash
# Verify security group allows SSH from your IP
# Check SSH key permissions
chmod 600 ~/.ssh/sre-backend-key

# Test SSH connection
ssh -i ~/.ssh/sre-backend-key ubuntu@INSTANCE_IP
```

### Log Locations

- **Application logs**: `/var/log/sre-backend/`
- **System logs**: `sudo journalctl -u sre-*-api`
- **Nginx logs**: `/var/log/nginx/`

## 💰 Cost Optimization

### Instance Sizing
- **Development**: `t3.small` ($15-20/month)
- **Testing**: `t3.medium` ($30-40/month)
- **Production**: `t3.large` or higher

### Cost Monitoring
```bash
# Check current costs in AWS Console
# Set up billing alerts
# Use AWS Cost Explorer
```

## 🔒 Security Best Practices

### Network Security
- Restrict SSH access to your IP only
- Use security groups instead of NACLs
- Consider VPN for production access

### Instance Security
- Regular security updates
- SSH key-based authentication only
- Disable password authentication
- Use IAM roles instead of access keys

### Application Security
- API key authentication (configured in servers)
- HTTPS in production (add SSL certificates)
- Regular dependency updates

## 📈 Scaling and Production

### Auto Scaling
To add auto scaling:
1. Create Launch Template
2. Create Auto Scaling Group
3. Update Load Balancer target groups
4. Add CloudWatch alarms

### Multi-AZ Deployment
For high availability:
1. Create subnets in multiple AZs
2. Deploy instances across AZs
3. Use RDS for database (if needed)
4. Add health checks and failover

### Monitoring
Add monitoring with:
- CloudWatch metrics and alarms
- Application logs to CloudWatch Logs
- AWS X-Ray for tracing
- Custom health check endpoints

## 🧹 Cleanup

### Destroy Infrastructure
```bash
cd terraform/
terraform destroy
```

### Manual Cleanup
If Terraform fails to destroy:
1. Delete EC2 instances manually
2. Delete Load Balancer
3. Delete VPC and associated resources
4. Check for any remaining resources

## 📚 Additional Resources

- [AWS EC2 Documentation](https://docs.aws.amazon.com/ec2/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [FastAPI Deployment](https://fastapi.tiangolo.com/deployment/)
- [Nginx Configuration](https://nginx.org/en/docs/)
- [Systemd Services](https://www.freedesktop.org/software/systemd/man/systemd.service.html)

## 🆘 Support

For deployment issues:

1. **Check logs**: Service logs and system logs
2. **Verify connectivity**: Network and security groups
3. **Test locally**: Ensure application works locally first
4. **AWS Console**: Check resource status and health
5. **Terraform state**: `terraform show` and `terraform state list`

## 📝 Customization Examples

### Custom Domain
```hcl
# In terraform.tfvars
backend_domain = "sre-backend.yourdomain.com"
```

Then create DNS records pointing to the ALB.

### SSL/HTTPS
1. Obtain SSL certificate (ACM or external)
2. Add HTTPS listener to ALB
3. Update security groups for port 443
4. Redirect HTTP to HTTPS

### Different Instance Types
```hcl
# For development
instance_type = "t3.small"

# For production
instance_type = "c5.large"
```

### Multiple Environments
Create separate Terraform workspaces:
```bash
terraform workspace new production
terraform workspace new staging
terraform workspace select production
```

This deployment guide provides everything needed to successfully deploy and manage the SRE Agent Demo Backend on AWS EC2! 🚀