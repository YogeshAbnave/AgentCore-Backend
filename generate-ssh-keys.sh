#!/bin/bash
# SSH Key Generation Script for SRE Backend EC2 Deployment

set -e

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${BLUE}🔑 SSH Key Generation for SRE Backend EC2 Deployment${NC}"
echo "=================================================="

# Set key paths
SSH_DIR="$HOME/.ssh"
KEY_NAME="sre-backend-key"
PRIVATE_KEY="$SSH_DIR/$KEY_NAME"
PUBLIC_KEY="$SSH_DIR/$KEY_NAME.pub"

# Create .ssh directory if it doesn't exist
if [ ! -d "$SSH_DIR" ]; then
    echo -e "${BLUE}📁 Creating .ssh directory...${NC}"
    mkdir -p "$SSH_DIR"
    chmod 700 "$SSH_DIR"
fi

# Generate SSH key pair if it doesn't exist
if [ ! -f "$PRIVATE_KEY" ]; then
    echo -e "${BLUE}🔐 Generating SSH key pair...${NC}"
    ssh-keygen -t rsa -b 4096 -f "$PRIVATE_KEY" -N "" -C "sre-backend-ec2-$(date +%Y%m%d)"
    
    # Set proper permissions
    chmod 600 "$PRIVATE_KEY"
    chmod 644 "$PUBLIC_KEY"
    
    echo -e "${GREEN}✅ SSH key pair generated successfully!${NC}"
else
    echo -e "${YELLOW}⚠️  SSH key already exists at $PRIVATE_KEY${NC}"
fi

echo ""
echo -e "${BLUE}📋 SSH Key Information:${NC}"
echo "======================="
echo "Private Key: $PRIVATE_KEY"
echo "Public Key:  $PUBLIC_KEY"
echo ""

echo -e "${BLUE}🔑 Your Public Key (copy this to terraform.tfvars):${NC}"
echo "=================================================="
cat "$PUBLIC_KEY"
echo ""

echo -e "${BLUE}📝 Terraform Configuration:${NC}"
echo "=========================="
echo "Add this line to your terraform/terraform.tfvars file:"
echo ""
echo "ssh_public_key = \"$(cat "$PUBLIC_KEY")\""
echo ""

echo -e "${BLUE}🔗 SSH Connection Commands (after deployment):${NC}"
echo "=============================================="
echo "# Connect to EC2 instance:"
echo "ssh -i $PRIVATE_KEY ubuntu@\$INSTANCE_IP"
echo ""
echo "# Copy files to EC2:"
echo "scp -i $PRIVATE_KEY file.txt ubuntu@\$INSTANCE_IP:/home/ubuntu/"
echo ""
echo "# Copy files from EC2:"
echo "scp -i $PRIVATE_KEY ubuntu@\$INSTANCE_IP:/path/to/file ."
echo ""

echo -e "${GREEN}🎉 SSH key setup complete!${NC}"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo "1. Copy the public key above to terraform/terraform.tfvars"
echo "2. Run the deployment script"
echo "3. Use the SSH commands shown above to connect"