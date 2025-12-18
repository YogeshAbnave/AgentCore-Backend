# 🔑 SSH Key Generation & Terminal Connection Guide

This guide shows you how to generate SSH keys and connect to your EC2 instance through terminal.

## 🚀 Quick Start

### Windows Users:
```powershell
# Run in PowerShell
.\Generate-SSHKeys.ps1
```

### Linux/macOS Users:
```bash
# Make executable and run
chmod +x generate-ssh-keys.sh
./generate-ssh-keys.sh
```

## 📋 Step-by-Step Instructions

### Step 1: Generate SSH Keys

#### Windows (PowerShell):
```powershell
# Open PowerShell and run
.\Generate-SSHKeys.ps1

# This will create:
# - Private key: C:\Users\YourName\.ssh\sre-backend-key
# - Public key: C:\Users\YourName\.ssh\sre-backend-key.pub
```

#### Linux/macOS (Terminal):
```bash
# Open terminal and run
./generate-ssh-keys.sh

# This will create:
# - Private key: ~/.ssh/sre-backend-key
# - Public key: ~/.ssh/sre-backend-key.pub
```

### Step 2: Copy Public Key to Terraform

The script will display your public key. Copy it and add to `terraform/terraform.tfvars`:

```hcl
ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC... your-full-public-key-here"
```

### Step 3: Deploy Infrastructure

Run your deployment script:

**Windows:**
```powershell
.\Deploy-ToEC2.ps1
```

**Linux/macOS:**
```bash
./deploy-to-ec2.sh
```

### Step 4: Get Instance IP

After deployment, get the instance IP:

```bash
cd terraform/
terraform output instance_public_ip
```

### Step 5: Connect via SSH

#### Windows:
```powershell
# Method 1: Direct SSH
ssh -i "C:\Users\YourName\.ssh\sre-backend-key" ubuntu@YOUR_INSTANCE_IP

# Method 2: Use helper script
.\Connect-ToEC2.ps1 -InstanceIP "YOUR_INSTANCE_IP"

# Method 3: PuTTY (if you prefer GUI)
# 1. Convert key to .ppk using PuTTYgen
# 2. Use PuTTY with the .ppk file
```

#### Linux/macOS:
```bash
# Connect to instance
ssh -i ~/.ssh/sre-backend-key ubuntu@YOUR_INSTANCE_IP

# Example with actual IP
ssh -i ~/.ssh/sre-backend-key ubuntu@54.123.45.67
```

## 🔧 SSH Key Management

### View Your Public Key
```bash
# Linux/macOS
cat ~/.ssh/sre-backend-key.pub

# Windows (PowerShell)
Get-Content "$env:USERPROFILE\.ssh\sre-backend-key.pub"
```

### Set Proper Permissions (Linux/macOS)
```bash
chmod 600 ~/.ssh/sre-backend-key      # Private key
chmod 644 ~/.ssh/sre-backend-key.pub  # Public key
```

### Test SSH Connection
```bash
# Test connection (replace with your instance IP)
ssh -i ~/.ssh/sre-backend-key -o ConnectTimeout=10 ubuntu@YOUR_INSTANCE_IP "echo 'Connection successful!'"
```

## 🌐 What You Can Do After Connecting

### Check Service Status
```bash
# SSH to instance
ssh -i ~/.ssh/sre-backend-key ubuntu@YOUR_INSTANCE_IP

# Check all services
sudo systemctl status sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api

# Run health check
sudo /opt/sre-backend/health-check.sh
```

### View Logs
```bash
# View service logs
sudo journalctl -u sre-k8s-api -f
sudo journalctl -u sre-logs-api -f
sudo journalctl -u sre-metrics-api -f
sudo journalctl -u sre-runbooks-api -f

# View nginx logs
sudo tail -f /var/log/nginx/access.log
sudo tail -f /var/log/nginx/error.log
```

### Manage Services
```bash
# Restart a service
sudo systemctl restart sre-k8s-api

# Stop/start services
sudo systemctl stop sre-logs-api
sudo systemctl start sre-logs-api

# Check service configuration
sudo systemctl cat sre-metrics-api
```

### File Operations
```bash
# Upload files to instance
scp -i ~/.ssh/sre-backend-key local-file.txt ubuntu@YOUR_INSTANCE_IP:/home/ubuntu/

# Download files from instance
scp -i ~/.ssh/sre-backend-key ubuntu@YOUR_INSTANCE_IP:/opt/sre-backend/logs/app.log ./

# Upload entire directory
scp -r -i ~/.ssh/sre-backend-key ./local-directory ubuntu@YOUR_INSTANCE_IP:/home/ubuntu/
```

## 🔍 Testing Your APIs

Once connected, test the APIs locally on the instance:

```bash
# Test APIs from within the instance
curl localhost:8011/
curl localhost:8012/health
curl localhost:8013/health
curl localhost:8014/health

# Test specific endpoints
curl "localhost:8011/pods/status"
curl "localhost:8012/logs/search?query=error"
curl "localhost:8013/metrics/performance"
curl "localhost:8014/runbooks/search?query=database"
```

## 🛠️ Troubleshooting SSH Connection

### Common Issues and Solutions

#### Permission Denied (publickey)
```bash
# Check key permissions
ls -la ~/.ssh/sre-backend-key*

# Fix permissions if needed
chmod 600 ~/.ssh/sre-backend-key
```

#### Connection Timeout
```bash
# Check security group allows SSH (port 22) from your IP
# Verify instance is running in AWS Console
# Check if you're using the correct IP address
```

#### Host Key Verification Failed
```bash
# Remove old host key and try again
ssh-keygen -R YOUR_INSTANCE_IP
```

#### Wrong User
```bash
# Make sure you're using 'ubuntu' user, not 'ec2-user' or 'root'
ssh -i ~/.ssh/sre-backend-key ubuntu@YOUR_INSTANCE_IP
```

### Debug SSH Connection
```bash
# Use verbose mode to debug
ssh -v -i ~/.ssh/sre-backend-key ubuntu@YOUR_INSTANCE_IP

# Test with different options
ssh -o ConnectTimeout=30 -o StrictHostKeyChecking=no -i ~/.ssh/sre-backend-key ubuntu@YOUR_INSTANCE_IP
```

## 📱 Alternative Connection Methods

### AWS Systems Manager Session Manager
If SSH doesn't work, you can use AWS Session Manager:

```bash
# Install Session Manager plugin
# Then connect via AWS CLI
aws ssm start-session --target INSTANCE_ID
```

### EC2 Instance Connect
For temporary access through AWS Console:
1. Go to EC2 Console
2. Select your instance
3. Click "Connect"
4. Use "EC2 Instance Connect"

## 🔐 Security Best Practices

### SSH Key Security
- **Never share your private key**
- **Keep private key secure** (600 permissions)
- **Use strong passphrases** (optional but recommended)
- **Rotate keys regularly** for production

### Connection Security
- **Restrict SSH access** to your IP only in security groups
- **Use VPN** for production environments
- **Disable password authentication** (already done in our setup)
- **Monitor SSH access** logs

### Instance Security
```bash
# Update system packages
sudo apt update && sudo apt upgrade -y

# Check for unauthorized access
sudo last
sudo who

# Monitor system logs
sudo tail -f /var/log/auth.log
```

## 📋 Quick Reference Commands

### Essential SSH Commands
```bash
# Connect to instance
ssh -i ~/.ssh/sre-backend-key ubuntu@INSTANCE_IP

# Connect with port forwarding (access services locally)
ssh -i ~/.ssh/sre-backend-key -L 8011:localhost:8011 ubuntu@INSTANCE_IP

# Run single command
ssh -i ~/.ssh/sre-backend-key ubuntu@INSTANCE_IP "sudo systemctl status sre-k8s-api"

# Copy files
scp -i ~/.ssh/sre-backend-key file.txt ubuntu@INSTANCE_IP:/home/ubuntu/
```

### Service Management
```bash
# Check all SRE services
sudo systemctl status sre-*-api

# Restart all services
sudo systemctl restart sre-*-api

# View all logs
sudo journalctl -u sre-*-api --since "1 hour ago"
```

### Health Checks
```bash
# Run comprehensive health check
sudo /opt/sre-backend/health-check.sh

# Check individual services
curl localhost:8011/ && echo "K8s API: OK"
curl localhost:8012/health && echo "Logs API: OK"
curl localhost:8013/health && echo "Metrics API: OK"
curl localhost:8014/health && echo "Runbooks API: OK"
```

This guide provides everything you need to generate SSH keys and connect to your EC2 instance through terminal! 🚀