# PowerShell deployment script for SRE Agent Demo Backend to EC2
# Run this script from PowerShell as Administrator

param(
    [string]$AWSRegion = "us-east-1",
    [string]$Environment = "dev",
    [string]$InstanceType = "t3.medium"
)

# Function to write colored output
function Write-Status {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Blue
}

function Write-Success {
    param([string]$Message)
    Write-Host "[SUCCESS] $Message" -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host "[WARNING] $Message" -ForegroundColor Yellow
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

# Check prerequisites
function Test-Prerequisites {
    Write-Status "Checking prerequisites..."
    
    # Check Terraform
    try {
        $null = Get-Command terraform -ErrorAction Stop
        Write-Success "Terraform is installed"
    }
    catch {
        Write-Error "Terraform is not installed. Please install Terraform first."
        exit 1
    }
    
    # Check AWS CLI
    try {
        $null = Get-Command aws -ErrorAction Stop
        Write-Success "AWS CLI is installed"
    }
    catch {
        Write-Error "AWS CLI is not installed. Please install AWS CLI first."
        exit 1
    }
    
    # Check AWS credentials
    try {
        $null = aws sts get-caller-identity 2>$null
        Write-Success "AWS credentials are configured"
    }
    catch {
        Write-Error "AWS credentials not configured. Please run 'aws configure' first."
        exit 1
    }
    
    Write-Success "Prerequisites check passed!"
}

# Generate SSH key pair
function New-SSHKeyPair {
    $SSHKeyPath = "$env:USERPROFILE\.ssh\sre-backend-key"
    
    # Create .ssh directory if it doesn't exist
    $SSHDir = "$env:USERPROFILE\.ssh"
    if (!(Test-Path $SSHDir)) {
        New-Item -ItemType Directory -Path $SSHDir -Force | Out-Null
    }
    
    if (!(Test-Path $SSHKeyPath)) {
        Write-Status "Generating SSH key pair..."
        
        # Use ssh-keygen if available, otherwise use PowerShell method
        try {
            ssh-keygen -t rsa -b 4096 -f $SSHKeyPath -N '""' -C "sre-backend-deployment"
            Write-Success "SSH key generated at $SSHKeyPath"
        }
        catch {
            Write-Error "ssh-keygen not found. Please install OpenSSH or Git for Windows."
            exit 1
        }
    }
    else {
        Write-Status "Using existing SSH key at $SSHKeyPath"
    }
    
    # Return public key content
    return Get-Content "$SSHKeyPath.pub" -Raw
}

# Create terraform.tfvars
function New-TerraformVars {
    param([string]$SSHPublicKey)
    
    Write-Status "Creating terraform.tfvars..."
    
    Set-Location terraform
    
    # Get current public IP
    try {
        $CurrentIP = (Invoke-RestMethod -Uri "https://ifconfig.me" -TimeoutSec 10).Trim()
    }
    catch {
        $CurrentIP = "0.0.0.0"
        Write-Warning "Could not determine public IP, using 0.0.0.0 (less secure)"
    }
    
    $TerraformVars = @"
# SRE Agent Demo Backend Deployment Configuration
# Generated on $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")

# AWS Configuration
aws_region = "$AWSRegion"
environment = "$Environment"

# EC2 Configuration
instance_type = "$InstanceType"

# SSH Configuration
ssh_public_key = "$($SSHPublicKey.Trim())"
allowed_ssh_cidrs = ["$CurrentIP/32"]

# Optional configurations
backend_domain = ""
api_key_secret_arn = ""

# Tags
tags = {
  Project     = "sre-agent-demo"
  Owner       = "$env:USERNAME"
  Environment = "development"
  DeployedBy  = "powershell-script"
  DeployedAt  = "$(Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")"
}
"@
    
    $TerraformVars | Out-File -FilePath "terraform.tfvars" -Encoding UTF8
    
    Write-Success "terraform.tfvars created with your current IP ($CurrentIP) for SSH access"
    Set-Location ..
    
    return $CurrentIP
}

# Deploy infrastructure
function Deploy-Infrastructure {
    Write-Status "Deploying infrastructure with Terraform..."
    
    Set-Location terraform
    
    # Initialize Terraform
    Write-Status "Initializing Terraform..."
    terraform init
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Terraform init failed"
        exit 1
    }
    
    # Plan deployment
    Write-Status "Creating deployment plan..."
    terraform plan -out=tfplan
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Terraform plan failed"
        exit 1
    }
    
    # Apply deployment
    Write-Status "Applying Terraform configuration..."
    terraform apply tfplan
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Terraform apply failed"
        exit 1
    }
    
    # Get outputs
    $InstanceIP = terraform output -raw instance_public_ip
    $ALBDNS = terraform output -raw load_balancer_dns
    
    Write-Success "Infrastructure deployed successfully!"
    Write-Success "Instance IP: $InstanceIP"
    Write-Success "Load Balancer DNS: $ALBDNS"
    
    Set-Location ..
    
    return @{
        InstanceIP = $InstanceIP
        ALBDNS = $ALBDNS
    }
}

# Wait for instance to be ready
function Wait-ForInstance {
    param([string]$InstanceIP, [string]$SSHKeyPath)
    
    Write-Status "Waiting for EC2 instance to be ready..."
    
    $MaxAttempts = 30
    $Attempt = 1
    
    while ($Attempt -le $MaxAttempts) {
        try {
            # Test SSH connection
            $TestResult = ssh -i $SSHKeyPath -o ConnectTimeout=10 -o StrictHostKeyChecking=no ubuntu@$InstanceIP "echo 'Instance ready'" 2>$null
            if ($LASTEXITCODE -eq 0) {
                Write-Success "Instance is ready for deployment!"
                return
            }
        }
        catch {
            # Continue waiting
        }
        
        Write-Status "Attempt $Attempt/$MaxAttempts - Instance not ready yet, waiting 30 seconds..."
        Start-Sleep -Seconds 30
        $Attempt++
    }
    
    Write-Error "Instance did not become ready within expected time"
    exit 1
}

# Upload application code
function Upload-Application {
    param([string]$InstanceIP, [string]$SSHKeyPath)
    
    Write-Status "Uploading application code to EC2 instance..."
    
    # Create temporary directory
    $TempDir = New-TemporaryFile | ForEach-Object { Remove-Item $_; New-Item -ItemType Directory -Path $_ }
    
    try {
        # Copy application files
        Copy-Item -Path "data" -Destination $TempDir -Recurse
        Copy-Item -Path "servers" -Destination $TempDir -Recurse
        Copy-Item -Path "openapi_specs" -Destination $TempDir -Recurse
        Copy-Item -Path "config_utils.py" -Destination $TempDir
        Copy-Item -Path "README.md" -Destination $TempDir
        Copy-Item -Path "requirements.txt" -Destination $TempDir
        
        # Upload files using scp
        scp -i $SSHKeyPath -o StrictHostKeyChecking=no -r "$TempDir\*" ubuntu@${InstanceIP}:/opt/sre-backend/
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Failed to upload application files"
            exit 1
        }
        
        Write-Success "Application code uploaded successfully!"
    }
    finally {
        # Cleanup
        Remove-Item -Path $TempDir -Recurse -Force
    }
}

# Configure and start services
function Start-Services {
    param([string]$InstanceIP, [string]$SSHKeyPath)
    
    Write-Status "Configuring and starting services..."
    
    $Commands = @'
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

# Start services with delays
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
'@
    
    ssh -i $SSHKeyPath -o StrictHostKeyChecking=no ubuntu@$InstanceIP $Commands
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to start services"
        exit 1
    }
    
    Write-Success "Services configured and started!"
}

# Verify deployment
function Test-Deployment {
    param([string]$InstanceIP, [string]$ALBDNS, [string]$SSHKeyPath)
    
    Write-Status "Verifying deployment..."
    
    # Test direct instance endpoints
    $Endpoints = @(
        "http://${InstanceIP}:8011/",
        "http://${InstanceIP}:8012/health",
        "http://${InstanceIP}:8013/health",
        "http://${InstanceIP}:8014/health"
    )
    
    $Services = @("K8s API", "Logs API", "Metrics API", "Runbooks API")
    
    Write-Status "Testing direct instance endpoints..."
    for ($i = 0; $i -lt $Endpoints.Length; $i++) {
        $Endpoint = $Endpoints[$i]
        $Service = $Services[$i]
        
        try {
            $Response = Invoke-WebRequest -Uri $Endpoint -TimeoutSec 10 -UseBasicParsing
            if ($Response.StatusCode -eq 200) {
                Write-Success "$Service is responding at $Endpoint"
            }
            else {
                Write-Warning "$Service returned status $($Response.StatusCode) at $Endpoint"
            }
        }
        catch {
            Write-Warning "$Service may not be ready yet at $Endpoint"
        }
    }
    
    # Test load balancer endpoint
    Write-Status "Testing load balancer endpoint..."
    try {
        $Response = Invoke-WebRequest -Uri "http://$ALBDNS/health" -TimeoutSec 10 -UseBasicParsing
        if ($Response.StatusCode -eq 200) {
            Write-Success "Load balancer is responding at http://$ALBDNS/health"
        }
    }
    catch {
        Write-Warning "Load balancer may not be ready yet"
    }
    
    # Run health check on instance
    Write-Status "Running comprehensive health check..."
    ssh -i $SSHKeyPath -o StrictHostKeyChecking=no ubuntu@$InstanceIP "sudo /opt/sre-backend/health-check.sh"
}

# Display deployment summary
function Show-Summary {
    param([string]$InstanceIP, [string]$ALBDNS, [string]$SSHKeyPath)
    
    Write-Success "🎉 SRE Agent Demo Backend deployment completed!"
    Write-Host ""
    Write-Host "📊 Deployment Summary:" -ForegroundColor Cyan
    Write-Host "======================"
    Write-Host "Instance IP:      $InstanceIP"
    Write-Host "Load Balancer:    $ALBDNS"
    Write-Host "SSH Key:          $SSHKeyPath"
    Write-Host ""
    Write-Host "🔗 API Endpoints:" -ForegroundColor Cyan
    Write-Host "================="
    Write-Host "K8s API:          http://${InstanceIP}:8011/"
    Write-Host "Logs API:         http://${InstanceIP}:8012/health"
    Write-Host "Metrics API:      http://${InstanceIP}:8013/health"
    Write-Host "Runbooks API:     http://${InstanceIP}:8014/health"
    Write-Host ""
    Write-Host "Via Load Balancer:" -ForegroundColor Cyan
    Write-Host "Health Check:     http://$ALBDNS/health"
    Write-Host "K8s API:          http://$ALBDNS/k8s/"
    Write-Host "Logs API:         http://$ALBDNS/logs/"
    Write-Host "Metrics API:      http://$ALBDNS/metrics/"
    Write-Host "Runbooks API:     http://$ALBDNS/runbooks/"
    Write-Host ""
    Write-Host "🔧 Management Commands:" -ForegroundColor Cyan
    Write-Host "======================"
    Write-Host "SSH to instance:  ssh -i $SSHKeyPath ubuntu@$InstanceIP"
    Write-Host "Health check:     ssh -i $SSHKeyPath ubuntu@$InstanceIP 'sudo /opt/sre-backend/health-check.sh'"
    Write-Host "View logs:        ssh -i $SSHKeyPath ubuntu@$InstanceIP 'sudo journalctl -u sre-k8s-api -f'"
    Write-Host ""
    Write-Host "🧹 Cleanup:" -ForegroundColor Cyan
    Write-Host "==========="
    Write-Host "To destroy:       cd terraform; terraform destroy"
    Write-Host ""
    Write-Success "Deployment completed successfully! 🚀"
}

# Main deployment function
function Main {
    Write-Host "🚀 SRE Agent Demo Backend - EC2 Deployment Script" -ForegroundColor Magenta
    Write-Host "==================================================" -ForegroundColor Magenta
    Write-Host ""
    
    Test-Prerequisites
    
    $SSHPublicKey = New-SSHKeyPair
    $SSHKeyPath = "$env:USERPROFILE\.ssh\sre-backend-key"
    
    $CurrentIP = New-TerraformVars -SSHPublicKey $SSHPublicKey
    
    $DeploymentResult = Deploy-Infrastructure
    $InstanceIP = $DeploymentResult.InstanceIP
    $ALBDNS = $DeploymentResult.ALBDNS
    
    Wait-ForInstance -InstanceIP $InstanceIP -SSHKeyPath $SSHKeyPath
    
    Upload-Application -InstanceIP $InstanceIP -SSHKeyPath $SSHKeyPath
    
    Start-Services -InstanceIP $InstanceIP -SSHKeyPath $SSHKeyPath
    
    # Wait for services to fully initialize
    Write-Status "Waiting for services to fully initialize..."
    Start-Sleep -Seconds 30
    
    Test-Deployment -InstanceIP $InstanceIP -ALBDNS $ALBDNS -SSHKeyPath $SSHKeyPath
    
    Show-Summary -InstanceIP $InstanceIP -ALBDNS $ALBDNS -SSHKeyPath $SSHKeyPath
}

# Run main function
try {
    Main
}
catch {
    Write-Error "Deployment failed: $($_.Exception.Message)"
    exit 1
}