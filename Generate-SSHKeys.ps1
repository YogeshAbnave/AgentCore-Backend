# PowerShell SSH Key Generation Script for Windows

param(
    [string]$KeyName = "sre-backend-key"
)

# Function to write colored output
function Write-Info {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Blue
}

function Write-Success {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Yellow
}

Write-Info "🔑 SSH Key Generation for SRE Backend EC2 Deployment"
Write-Info "=================================================="

# Set key paths
$SSHDir = "$env:USERPROFILE\.ssh"
$PrivateKey = "$SSHDir\$KeyName"
$PublicKey = "$SSHDir\$KeyName.pub"

# Create .ssh directory if it doesn't exist
if (!(Test-Path $SSHDir)) {
    Write-Info "📁 Creating .ssh directory..."
    New-Item -ItemType Directory -Path $SSHDir -Force | Out-Null
}

# Generate SSH key pair if it doesn't exist
if (!(Test-Path $PrivateKey)) {
    Write-Info "🔐 Generating SSH key pair..."
    
    # Check if ssh-keygen is available
    try {
        $null = Get-Command ssh-keygen -ErrorAction Stop
        
        # Generate key using ssh-keygen
        $Comment = "sre-backend-ec2-$(Get-Date -Format 'yyyyMMdd')"
        ssh-keygen -t rsa -b 4096 -f $PrivateKey -N '""' -C $Comment
        
        Write-Success "✅ SSH key pair generated successfully!"
    }
    catch {
        Write-Warning "⚠️  ssh-keygen not found. Please install OpenSSH or Git for Windows."
        Write-Info "Alternative: Use PuTTYgen to generate keys manually."
        exit 1
    }
}
else {
    Write-Warning "⚠️  SSH key already exists at $PrivateKey"
}

Write-Host ""
Write-Info "📋 SSH Key Information:"
Write-Info "======================="
Write-Host "Private Key: $PrivateKey"
Write-Host "Public Key:  $PublicKey"
Write-Host ""

Write-Info "🔑 Your Public Key (copy this to terraform.tfvars):"
Write-Info "=================================================="
$PublicKeyContent = Get-Content $PublicKey -Raw
Write-Host $PublicKeyContent.Trim()
Write-Host ""

Write-Info "📝 Terraform Configuration:"
Write-Info "=========================="
Write-Host "Add this line to your terraform/terraform.tfvars file:"
Write-Host ""
Write-Host "ssh_public_key = `"$($PublicKeyContent.Trim())`""
Write-Host ""

Write-Info "🔗 SSH Connection Commands (after deployment):"
Write-Info "=============================================="
Write-Host "# Connect to EC2 instance:"
Write-Host "ssh -i `"$PrivateKey`" ubuntu@`$INSTANCE_IP"
Write-Host ""
Write-Host "# Copy files to EC2:"
Write-Host "scp -i `"$PrivateKey`" file.txt ubuntu@`$INSTANCE_IP:/home/ubuntu/"
Write-Host ""
Write-Host "# Copy files from EC2:"
Write-Host "scp -i `"$PrivateKey`" ubuntu@`$INSTANCE_IP:/path/to/file ."
Write-Host ""

# For Windows users, also show PuTTY commands
Write-Info "🪟 Windows PuTTY Alternative:"
Write-Info "============================="
Write-Host "If you prefer PuTTY:"
Write-Host "1. Convert private key to .ppk format using PuTTYgen"
Write-Host "2. Use PuTTY with the .ppk key file"
Write-Host "3. Host: ubuntu@`$INSTANCE_IP"
Write-Host ""

Write-Success "🎉 SSH key setup complete!"
Write-Host ""
Write-Warning "Next steps:"
Write-Host "1. Copy the public key above to terraform/terraform.tfvars"
Write-Host "2. Run the deployment script: .\Deploy-ToEC2.ps1"
Write-Host "3. Use the SSH commands shown above to connect"

# Also create a connection helper script
$ConnectionScript = @"
# SSH Connection Helper for SRE Backend
# Usage: .\Connect-ToEC2.ps1 -InstanceIP "YOUR_INSTANCE_IP"

param(
    [Parameter(Mandatory=`$true)]
    [string]`$InstanceIP
)

`$PrivateKey = "$PrivateKey"

Write-Host "🔗 Connecting to SRE Backend EC2 instance..." -ForegroundColor Blue
Write-Host "Instance IP: `$InstanceIP" -ForegroundColor Green
Write-Host "Private Key: `$PrivateKey" -ForegroundColor Green
Write-Host ""

# Connect via SSH
ssh -i "`$PrivateKey" ubuntu@`$InstanceIP
"@

$ConnectionScript | Out-File -FilePath "Connect-ToEC2.ps1" -Encoding UTF8
Write-Success "📝 Created Connect-ToEC2.ps1 helper script"