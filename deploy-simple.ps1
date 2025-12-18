# Simple deployment script for SRE Backend

$EC2_IP = "13.218.147.204"
$SSH_KEY = "$env:USERPROFILE\.ssh\id_rsa"
$REMOTE_USER = "ubuntu"

Write-Host "Deploying SRE Backend to EC2..." -ForegroundColor Cyan

# Test SSH connection
Write-Host "Testing SSH connection..." -ForegroundColor Yellow
& ssh -i $SSH_KEY -o StrictHostKeyChecking=no "${REMOTE_USER}@${EC2_IP}" "echo 'Connected successfully'"

# Create directories
Write-Host "Creating directories..." -ForegroundColor Yellow
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo mkdir -p /opt/sre-backend/data /opt/sre-backend/servers; sudo chown -R sre-backend:sre-backend /opt/sre-backend"

# Copy files
Write-Host "Copying data directory..." -ForegroundColor Yellow
& scp -i $SSH_KEY -r data "${REMOTE_USER}@${EC2_IP}:/tmp/"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo cp -r /tmp/data/* /opt/sre-backend/data/"

Write-Host "Copying servers directory..." -ForegroundColor Yellow
& scp -i $SSH_KEY -r servers "${REMOTE_USER}@${EC2_IP}:/tmp/"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo cp -r /tmp/servers/* /opt/sre-backend/servers/"

Write-Host "Copying config files..." -ForegroundColor Yellow
& scp -i $SSH_KEY config_utils.py requirements.txt "${REMOTE_USER}@${EC2_IP}:/tmp/"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo cp /tmp/config_utils.py /tmp/requirements.txt /opt/sre-backend/"

# Fix permissions
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo chown -R sre-backend:sre-backend /opt/sre-backend"

# Install dependencies
Write-Host "Installing dependencies..." -ForegroundColor Yellow
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo -u sre-backend bash -c 'cd /opt/sre-backend; source venv/bin/activate; pip install -r requirements.txt'"

# Start services
Write-Host "Starting services..." -ForegroundColor Yellow
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "sudo systemctl daemon-reload; sudo systemctl enable sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api; sudo systemctl restart sre-k8s-api sre-logs-api sre-metrics-api sre-runbooks-api nginx"

Write-Host "Deployment complete!" -ForegroundColor Green
Write-Host "Testing endpoints in 10 seconds..." -ForegroundColor Yellow
Start-Sleep -Seconds 10

# Test endpoints
Write-Host "Testing API endpoints..." -ForegroundColor Yellow
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "curl -s http://localhost:8011/ | head -n 1"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "curl -s http://localhost:8012/health"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "curl -s http://localhost:8013/health"
& ssh -i $SSH_KEY "${REMOTE_USER}@${EC2_IP}" "curl -s http://localhost:8014/health"

Write-Host ""
Write-Host "Your endpoints are ready:" -ForegroundColor Green
Write-Host "K8s API: http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/k8s" -ForegroundColor White
Write-Host "Logs API: http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/logs" -ForegroundColor White
Write-Host "Metrics API: http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/metrics" -ForegroundColor White
Write-Host "Runbooks API: http://sre-backend-alb-dev-1220648262.us-east-1.elb.amazonaws.com/runbooks" -ForegroundColor White