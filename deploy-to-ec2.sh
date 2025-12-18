#!/bin/bash
# Complete deployment script for SRE Agent Demo Backend to EC2

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if terraform is installed
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install Terraform first."
        exit 1
    fi
    
    # Check if AWS CLI is installed
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install AWS CLI first."
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials not configured. Please run 'aws configure' first."
        exit 1
    fi
    
    print_success "Prerequisites check passed!"
}

# Generate SSH key if not exists
setup_ssh_key() {
    SSH_KEY_PATH="$HOME/.ssh/sre-backend-key"
    
    if [ ! -f "$SSH_KEY_PATH" ]; then
        print_status "Generating SSH key pair..."
        ssh-keygen -t rsa -b 4096 -f "$SSH_KEY_PATH" -N "" -C "sre-backend-deployment"
        print_success "SSH key generated at $SSH_KEY_PATH"
    else
        print_status "Using existing SSH key at $SSH_KEY_PATH"
    fi
    
    # Get public key content
    SSH_PUBLIC_KEY=$(cat "$SSH_KEY_PATH.pub")
}

# Create terraform.tfvars
create_terraform_vars() {
    print_status "Creating terraform.tfvars..."
    
    cd terraform/
    
    # Get current public IP for SSH restriction
    CURRENT_IP=$(curl -s ifconfig.me)
    
    cat > terraform.tfvars << EOF
# SRE Agent Demo Backend Deployment Configuration
# Generated on $(date)

# AWS Configuration
aws_region = "us-east-1"
environment = "dev"

# EC2 Configuration
instance_type = "t3.medium"

# SSH Configuration
ssh_public_key = "$SSH_PUBLIC_KEY"
allowed_ssh_cidrs = ["$CURRENT_IP/32"]

# Optional configurations
backend_domain = ""
api_key_secret_arn = ""

# Tags
tags = {
  Project     = "sre-agent-demo"
  Owner       = "$(whoami)"
  Environment = "development"
  DeployedBy  = "deploy-script"
  DeployedAt  = "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
    
    print_success "terraform.tfvars created with your current IP ($CURRENT_IP) for SSH access"
    cd ..
}

# Deploy infrastructure
deploy_infrastructure() {
    print_status "Deploying infrastructure with Terraform..."
    
    cd terraform/
    
    # Initialize Terraform
    print_status "Initializing Terraform..."
    terraform init
    
    # Plan deployment
    print_status "Creating deployment plan..."
    terraform plan -out=tfplan
    
    # Apply deployment
    print_status "Applying Terraform configuration..."
    terraform apply tfplan
    
    # Get outputs
    INSTANCE_IP=$(terraform output -raw instance_public_ip)
    ALB_DNS=$(terraform output -raw load_balancer_dns)
    
    print_success "Infrastructure deployed successfully!"
    print_success "Instance IP: $INSTANCE_IP"
    print_success "Load Balancer DNS: $ALB_DNS"
    
    cd ..
}

# Wait for instance to be ready
wait_for_instance() {
    print_status "Waiting for EC2 instance to be ready..."
    
    local max_attempts=30
    local attempt=1
    
    while [ $attempt -le $max_attempts ]; do
        if ssh -i "$SSH_KEY_PATH" -o ConnectTimeout=10 -o StrictHostKeyChecking=no ubuntu@$INSTANCE_IP "echo 'Instance ready'" &> /dev/null; then
            print_success "Instance is ready for deployment!"
            return 0
        fi
        
        print_status "Attempt $attempt/$max_attempts - Instance not ready yet, waiting 30 seconds..."
        sleep 30
        ((attempt++))
    done
    
    print_error "Instance did not become ready within expected time"
    exit 1
}

# Upload application code
upload_application() {
    print_status "Uploading application code to EC2 instance..."
    
    # Create temporary deployment package
    TEMP_DIR=$(mktemp -d)
    
    # Copy application files
    cp -r data/ "$TEMP_DIR/"
    cp -r servers/ "$TEMP_DIR/"
    cp -r openapi_specs/ "$TEMP_DIR/"
    cp config_utils.py "$TEMP_DIR/"
    cp README.md "$TEMP_DIR/"
    
    # Create requirements.txt
    cat > "$TEMP_DIR/requirements.txt" << 'EOF'
fastapi==0.104.1
uvicorn[standard]==0.24.0
pydantic==2.5.0
boto3==1.34.0
botocore==1.34.0
PyYAML==6.0.1
click==8.1.7
EOF
    
    # Upload files
    scp -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=no -r "$TEMP_DIR"/* ubuntu@$INSTANCE_IP:/opt/sre-backend/
    
    # Cleanup
    rm -rf "$TEMP_DIR"
    
    print_success "Application code uploaded successfully!"
}

# Configure and start services
start_services() {
    print_status "Configuring and starting services..."
    
    ssh -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=no ubuntu@$INSTANCE_IP << 'EOF'
# Switch to application directory
cd /opt/sre-backend

# Activate virtual environment and install dependencies
source venv/bin/activate
pip install -r requirements.txt

# Create .env file
echo "BACKEND_DOMAIN=" > .env

# Set proper permissions
sudo chown -R sre-backend:sre-backend /opt/sre-backend

# Reload systemd and enable services
sudo systemctl daemon-reload
sudo systemctl enable sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api nginx

# Start services
sudo systemctl start sre-k8s-api
sleep 5
sudo systemctl start sre-logs-api
sleep 5
sudo systemctl start sre-metrics-api
sleep 5
sudo systemctl start sre-runbooks-api
sleep 5

# Restart nginx
sudo systemctl restart nginx

echo "Services started successfully!"
EOF
    
    print_success "Services configured and started!"
}

# Verify deployment
verify_deployment() {
    print_status "Verifying deployment..."
    
    # Test direct instance endpoints
    local endpoints=(
        "http://$INSTANCE_IP:8011/"
        "http://$INSTANCE_IP:8012/health"
        "http://$INSTANCE_IP:8013/health"
        "http://$INSTANCE_IP:8014/health"
    )
    
    local services=("K8s API" "Logs API" "Metrics API" "Runbooks API")
    
    print_status "Testing direct instance endpoints..."
    for i in "${!endpoints[@]}"; do
        local endpoint="${endpoints[$i]}"
        local service="${services[$i]}"
        
        if curl -s -f "$endpoint" > /dev/null; then
            print_success "$service is responding at $endpoint"
        else
            print_warning "$service may not be ready yet at $endpoint"
        fi
    done
    
    # Test load balancer endpoint
    print_status "Testing load balancer endpoint..."
    if curl -s -f "http://$ALB_DNS/health" > /dev/null; then
        print_success "Load balancer is responding at http://$ALB_DNS/health"
    else
        print_warning "Load balancer may not be ready yet"
    fi
    
    # Run health check on instance
    print_status "Running comprehensive health check..."
    ssh -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=no ubuntu@$INSTANCE_IP "sudo /opt/sre-backend/health-check.sh"
}

# Display deployment summary
show_summary() {
    print_success "🎉 SRE Agent Demo Backend deployment completed!"
    echo ""
    echo "📊 Deployment Summary:"
    echo "======================"
    echo "Instance IP:      $INSTANCE_IP"
    echo "Load Balancer:    $ALB_DNS"
    echo "SSH Key:          $SSH_KEY_PATH"
    echo ""
    echo "🔗 API Endpoints:"
    echo "================="
    echo "K8s API:          http://$INSTANCE_IP:8011/"
    echo "Logs API:         http://$INSTANCE_IP:8012/health"
    echo "Metrics API:      http://$INSTANCE_IP:8013/health"
    echo "Runbooks API:     http://$INSTANCE_IP:8014/health"
    echo ""
    echo "Via Load Balancer:"
    echo "Health Check:     http://$ALB_DNS/health"
    echo "K8s API:          http://$ALB_DNS/k8s/"
    echo "Logs API:         http://$ALB_DNS/logs/"
    echo "Metrics API:      http://$ALB_DNS/metrics/"
    echo "Runbooks API:     http://$ALB_DNS/runbooks/"
    echo ""
    echo "🔧 Management Commands:"
    echo "======================"
    echo "SSH to instance:  ssh -i $SSH_KEY_PATH ubuntu@$INSTANCE_IP"
    echo "Health check:     ssh -i $SSH_KEY_PATH ubuntu@$INSTANCE_IP 'sudo /opt/sre-backend/health-check.sh'"
    echo "View logs:        ssh -i $SSH_KEY_PATH ubuntu@$INSTANCE_IP 'sudo journalctl -u sre-k8s-api -f'"
    echo ""
    echo "🧹 Cleanup:"
    echo "==========="
    echo "To destroy:       cd terraform && terraform destroy"
    echo ""
    print_success "Deployment completed successfully! 🚀"
}

# Main deployment function
main() {
    echo "🚀 SRE Agent Demo Backend - EC2 Deployment Script"
    echo "=================================================="
    echo ""
    
    check_prerequisites
    setup_ssh_key
    create_terraform_vars
    deploy_infrastructure
    wait_for_instance
    upload_application
    start_services
    
    # Wait a bit for services to fully start
    print_status "Waiting for services to fully initialize..."
    sleep 30
    
    verify_deployment
    show_summary
}

# Run main function
main "$@"