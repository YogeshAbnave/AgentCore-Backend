# PowerShell script to deploy SRE Backend application to EC2

$ErrorActionPreference = "Stop"

# Configuration
$EC2_IP = "13.218.147.204"
$SSH_KEY = "$env:USERPROFILE\.ssh\id_rsa"
$REMOTE_USER = "ubuntu"
$APP_DIR = "/opt/sre-backend"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "SRE Backend Application Deployment" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check if SSH key exists
if (-not (Test-Path $SSH_KEY)) {
    Write-Host "ERROR: SSH key not found at $SSH_KEY" -ForegroundColor Red
    exit 1
}

Write-Host "Step 1: Testing SSH connection..." -ForegroundColor Yellow
try {
    & ssh -i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10 "${REMOTE_USER}@${EC2_IP}" "echo 'SSH connection successful'"
    Write-Host "✓ SSH connection successful" -ForegroundColor Green
} catch {
    Write-Host "✗ SSH connection failed. Please check:" -ForegroundColor Red
    Write-Host "  - EC2 instance is running" -ForegroundColor Red
    Write-Host "  - Security group allows SSH from your IP" -ForegroundColor Red
    Write-Host "  - SSH key is correct" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "Step 2: Creating application directories on EC2..." -ForegroundColor Yellow
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo mkdir -p $APP_DIR/data $APP_DIR/servers $APP_DIR/openapi_specs $APP_DIR/scripts; sudo chown -R sre-backend:sre-backend $APP_DIR"
Write-Host "✓ Directories created" -ForegroundColor Green

Write-Host ""
Write-Host "Step 3: Copying application files to EC2..." -ForegroundColor Yellow

# Copy data directory
Write-Host "  - Copying data directory..." -ForegroundColor Gray
& scp -i $SSH_KEY -r data "${REMOTE_USER}@${EC2_IP}:/tmp/"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo cp -r /tmp/data/* $APP_DIR/data/; sudo chown -R sre-backend:sre-backend $APP_DIR/data"

# Copy servers directory
Write-Host "  - Copying servers directory..." -ForegroundColor Gray
& scp -i $SSH_KEY -r servers "${REMOTE_USER}@${EC2_IP}:/tmp/"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo cp -r /tmp/servers/* $APP_DIR/servers/; sudo chown -R sre-backend:sre-backend $APP_DIR/servers"

# Copy config files
Write-Host "  - Copying configuration files..." -ForegroundColor Gray
& scp -i $SSH_KEY config_utils.py requirements.txt "${REMOTE_USER}@${EC2_IP}:/tmp/"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo cp /tmp/config_utils.py /tmp/requirements.txt $APP_DIR/; sudo chown sre-backend:sre-backend $APP_DIR/config_utils.py $APP_DIR/requirements.txt"

# Copy .env if exists
if (Test-Path ".env") {
    Write-Host "  - Copying .env file..." -ForegroundColor Gray
    & scp -i $SSH_KEY .env "${REMOTE_USER}@${EC2_IP}:/tmp/"
    & ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo cp /tmp/.env $APP_DIR/; sudo chown sre-backend:sre-backend $APP_DIR/.env"
}

Write-Host "✓ Files copied successfully" -ForegroundColor Green

Write-Host ""
Write-Host "Step 4: Installing Python dependencies..." -ForegroundColor Yellow
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo -u sre-backend bash -c 'cd $APP_DIR; source venv/bin/activate; pip install -r requirements.txt'"
Write-Host "✓ Dependencies installed" -ForegroundColor Green

Write-Host ""
Write-Host "Step 5: Starting services..." -ForegroundColor Yellow
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo systemctl daemon-reload; sudo systemctl enable sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api; sudo systemctl restart sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api; sudo systemctl restart nginx"
Write-Host "✓ Services started" -ForegroundColor Green

Write-Host ""
Write-Host "Step 6: Checking service status..." -ForegroundColor Yellow
Start-Sleep -Seconds 5

& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "echo 'Service Status:'; echo '==============='; sudo systemctl status sre-k8s-api --no-pager | grep Active; sudo systemctl status sre-logs-api --no-pager | grep Active; sudo systemctl status sre-metrics-api --no-pager | grep Active; sudo systemctl status sre-runbooks-api --no-pager | grep Active"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Deployment Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Your API endpoints:" -ForegroundColor Yellow
Write-Host "  K8s API:      http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/k8s" -ForegroundColor White
Write-Host "  Logs API:     http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/logs" -ForegroundColor White
Write-Host "  Metrics API:  http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/metrics" -ForegroundColor White
Write-Host "  Runbooks API: http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/runbooks" -ForegroundColor White
Write-Host ""
Write-Host "Direct access (for testing):" -ForegroundColor Yellow
Write-Host "  http://${EC2_IP}:8011/" -ForegroundColor White
Write-Host "  http://${EC2_IP}:8012/health" -ForegroundColor White
Write-Host "  http://${EC2_IP}:8013/health" -ForegroundColor White
Write-Host "  http://${EC2_IP}:8014/health" -ForegroundColor White
Write-Host ""
Write-Host "To check logs:" -ForegroundColor Yellow
Write-Host "  ssh -i $SSH_KEY ${REMOTE_USER}@${EC2_IP}" -ForegroundColor White
Write-Host "  sudo journalctl -u sre-k8s-api -f" -ForegroundColor White
