# Terraform variables for SRE Backend deployment

# AWS Configuration
aws_region = "us-east-1"
environment = "dev"

# EC2 Configuration
instance_type = "t3.medium"

# SSH Access - Generated SSH public key
ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDAKIUGKVk5sIELut/B2WWZmKYFqdL9xq+SUzT+A7MnS+PyVmy81UItPbge2uaHYnGOLVQxbNSV/iB6MB7W5Uy8XLFwUOIMaW9wVL2t5TnOgM9FdllMUz89fz1FDarzP7gGC6paffnu6vj6L7bU2bEa3GNa6JheK5GqdN2pQleXoNBCIZ077/5Law2iIs0gJBi8BjzSv994lVjJVsCBmz3wjK93Nrdm8y/A+oJpyZRRwZGZYul2bw80fphh+FKy+LUcHZqDbcoGBi7tEVpMnW8v67jyY1PcJAakSaSL7CCJZ59EVGe1wMnxzMHRB4F7Gvogf2z3CNEE1uIsW8ZvkTx4xZOkniL9Gm1TegPcvL0lopc6Z/hCdjqj4G16zHOvXUviLEfk48uK85x1m6nzvnYxxQ4ZVvRV2WdZWcwgQf4tCPoyBkfMS88SvkCDOHYjB+bAM6fHVAbbf9kKc/YSXiEgQMJlqMmVxnINHb1AXD5JFyjkJ+eBe+foKM/d/vgXJYDfsfaE04foaTeRQmrMm7s7+9CAdQpKI3VB136NKb/Sa1Y7vIMh5IRXJ0OktXwd0LSqpllMe5LlVtdFiyMlcIgKl8RuJTTu+JaEy1GHsLSPxRmZMQF9Q0VEjAiDo/VI7VFymA5Yz1BKYsA42VXiRxGOmOUgvMu1kOQ+IytOYRSPgQ== sre-backend-key"

# Network Security
allowed_ssh_cidrs = [
  "0.0.0.0/0"  # WARNING: Restrict this to your IP for better security
]

# Optional: Custom domain (leave empty to use ALB DNS name)
backend_domain = ""

# Optional: API Key Secret ARN
api_key_secret_arn = ""

# Additional Tags
tags = {
  Project     = "sre-agent-demo"
  Owner       = "your-team"
  Environment = "development"
  CostCenter  = "engineering"
}