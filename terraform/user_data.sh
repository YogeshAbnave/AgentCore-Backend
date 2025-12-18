#!/bin/bash
# User Data Script for SRE Agent Demo Backend EC2 Instance

set -e

# Update system
apt-get update -y
apt-get upgrade -y

# Install required packages
apt-get install -y \
    python3 \
    python3-pip \
    python3-venv \
    git \
    curl \
    wget \
    unzip \
    nginx \
    supervisor \
    awscli \
    htop \
    tree

# Create application user
useradd -m -s /bin/bash sre-backend
usermod -aG sudo sre-backend

# Create application directory
mkdir -p /opt/sre-backend
chown sre-backend:sre-backend /opt/sre-backend

# Switch to application user for setup
sudo -u sre-backend bash << 'EOF'
cd /opt/sre-backend

# Create Python virtual environment
python3 -m venv venv
source venv/bin/activate

# Install Python dependencies
pip install --upgrade pip
pip install \
    fastapi \
    uvicorn[standard] \
    pydantic \
    boto3 \
    botocore \
    pyyaml \
    click

# Create application structure
mkdir -p {data,servers,openapi_specs,scripts,logs}

# Create requirements.txt for future reference
cat > requirements.txt << 'REQUIREMENTS'
fastapi==0.104.1
uvicorn[standard]==0.24.0
pydantic==2.5.0
boto3==1.34.0
botocore==1.34.0
PyYAML==6.0.1
click==8.1.7
REQUIREMENTS

EOF

# Copy application files (this would be done via git clone or file transfer in real deployment)
# For now, we will create a placeholder structure

# Create systemd service files for each API server
cat > /etc/systemd/system/sre-k8s-api.service << 'EOF'
[Unit]
Description=SRE K8s API Server
After=network.target

[Service]
Type=simple
User=sre-backend
WorkingDirectory=/opt/sre-backend
Environment=PATH=/opt/sre-backend/venv/bin
Environment=BACKEND_DOMAIN=${backend_domain}
ExecStart=/opt/sre-backend/venv/bin/python servers/k8s_server.py --host 0.0.0.0
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/sre-logs-api.service << 'EOF'
[Unit]
Description=SRE Logs API Server
After=network.target

[Service]
Type=simple
User=sre-backend
WorkingDirectory=/opt/sre-backend
Environment=PATH=/opt/sre-backend/venv/bin
Environment=BACKEND_DOMAIN=${backend_domain}
ExecStart=/opt/sre-backend/venv/bin/python servers/logs_server.py --host 0.0.0.0
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/sre-metrics-api.service << 'EOF'
[Unit]
Description=SRE Metrics API Server
After=network.target

[Service]
Type=simple
User=sre-backend
WorkingDirectory=/opt/sre-backend
Environment=PATH=/opt/sre-backend/venv/bin
Environment=BACKEND_DOMAIN=${backend_domain}
ExecStart=/opt/sre-backend/venv/bin/python servers/metrics_server.py --host 0.0.0.0
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/sre-runbooks-api.service << 'EOF'
[Unit]
Description=SRE Runbooks API Server
After=network.target

[Service]
Type=simple
User=sre-backend
WorkingDirectory=/opt/sre-backend
Environment=PATH=/opt/sre-backend/venv/bin
Environment=BACKEND_DOMAIN=${backend_domain}
ExecStart=/opt/sre-backend/venv/bin/python servers/runbooks_server.py --host 0.0.0.0
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# Create nginx configuration for reverse proxy
cat > /etc/nginx/sites-available/sre-backend << 'EOF'
server {
    listen 80;
    server_name _;

    # Health check endpoint
    location /health {
        return 200 "SRE Backend is healthy\n";
        add_header Content-Type text/plain;
    }

    # K8s API proxy
    location /k8s/ {
        proxy_pass http://localhost:8011/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Logs API proxy
    location /logs/ {
        proxy_pass http://localhost:8012/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Metrics API proxy
    location /metrics/ {
        proxy_pass http://localhost:8013/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Runbooks API proxy
    location /runbooks/ {
        proxy_pass http://localhost:8014/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Default location
    location / {
        return 200 "SRE Agent Demo Backend - Use /k8s/, /logs/, /metrics/, or /runbooks/ endpoints\n";
        add_header Content-Type text/plain;
    }
}
EOF

# Enable nginx site
ln -sf /etc/nginx/sites-available/sre-backend /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# Test nginx configuration
nginx -t

# Create deployment script
cat > /opt/sre-backend/deploy.sh << 'EOF'
#!/bin/bash
# Deployment script for SRE Backend

set -e

echo "Starting SRE Backend deployment..."

# Activate virtual environment
source /opt/sre-backend/venv/bin/activate

# Create .env file with backend domain
echo "BACKEND_DOMAIN=${backend_domain}" > /opt/sre-backend/.env

# Note: In a real deployment, you would:
# 1. Clone the repository: git clone <repo-url> .
# 2. Install dependencies: pip install -r requirements.txt
# 3. Copy configuration files
# 4. Set up database connections if needed

echo "Deployment preparation complete!"
echo "Next steps:"
echo "   1. Upload your application code to /opt/sre-backend/"
echo "   2. Run: sudo systemctl daemon-reload"
echo "   3. Run: sudo systemctl enable sre-*-api"
echo "   4. Run: sudo systemctl start sre-*-api"
echo "   5. Run: sudo systemctl restart nginx"
EOF

chmod +x /opt/sre-backend/deploy.sh
chown sre-backend:sre-backend /opt/sre-backend/deploy.sh

# Create health check script
cat > /opt/sre-backend/health-check.sh << 'EOF'
#!/bin/bash
# Health check script for all SRE Backend services

echo "SRE Backend Health Check"
echo "========================"

# Check each service individually
echo -n "Checking sre-k8s-api (port 8011): "
if systemctl is-active --quiet "sre-k8s-api"; then
    if curl -s -f "http://localhost:8011/health" > /dev/null 2>&1 || \
       curl -s -f "http://localhost:8011/" > /dev/null 2>&1; then
        echo "HEALTHY"
    else
        echo "SERVICE RUNNING BUT NOT RESPONDING"
    fi
else
    echo "NOT RUNNING"
fi

echo -n "Checking sre-logs-api (port 8012): "
if systemctl is-active --quiet "sre-logs-api"; then
    if curl -s -f "http://localhost:8012/health" > /dev/null 2>&1 || \
       curl -s -f "http://localhost:8012/" > /dev/null 2>&1; then
        echo "HEALTHY"
    else
        echo "SERVICE RUNNING BUT NOT RESPONDING"
    fi
else
    echo "NOT RUNNING"
fi

echo -n "Checking sre-metrics-api (port 8013): "
if systemctl is-active --quiet "sre-metrics-api"; then
    if curl -s -f "http://localhost:8013/health" > /dev/null 2>&1 || \
       curl -s -f "http://localhost:8013/" > /dev/null 2>&1; then
        echo "HEALTHY"
    else
        echo "SERVICE RUNNING BUT NOT RESPONDING"
    fi
else
    echo "NOT RUNNING"
fi

echo -n "Checking sre-runbooks-api (port 8014): "
if systemctl is-active --quiet "sre-runbooks-api"; then
    if curl -s -f "http://localhost:8014/health" > /dev/null 2>&1 || \
       curl -s -f "http://localhost:8014/" > /dev/null 2>&1; then
        echo "HEALTHY"
    else
        echo "SERVICE RUNNING BUT NOT RESPONDING"
    fi
else
    echo "NOT RUNNING"
fi

echo ""
echo "Nginx status:"
if systemctl is-active --quiet nginx; then
    echo "Nginx is running"
else
    echo "Nginx is not running"
fi

echo ""
echo "Test URLs:"
echo "  Direct K8s API:      http://$(curl -s ifconfig.me):8011/"
echo "  Direct Logs API:     http://$(curl -s ifconfig.me):8012/health"
echo "  Direct Metrics API:  http://$(curl -s ifconfig.me):8013/health"
echo "  Direct Runbooks API: http://$(curl -s ifconfig.me):8014/health"
echo ""
echo "  Via Load Balancer:   http://${backend_domain}/"
EOF

chmod +x /opt/sre-backend/health-check.sh
chown sre-backend:sre-backend /opt/sre-backend/health-check.sh

# Reload systemd and start nginx
systemctl daemon-reload
systemctl enable nginx
systemctl start nginx

# Create log directory
mkdir -p /var/log/sre-backend
chown sre-backend:sre-backend /var/log/sre-backend

# Set up log rotation
cat > /etc/logrotate.d/sre-backend << 'EOF'
/var/log/sre-backend/*.log {
    daily
    missingok
    rotate 14
    compress
    delaycompress
    notifempty
    create 644 sre-backend sre-backend
    postrotate
        systemctl reload sre-*-api
    endscript
}
EOF

echo "SRE Backend EC2 instance setup complete!"
echo "Next steps:"
echo "   1. Upload your application code"
echo "   2. Run the deployment script: /opt/sre-backend/deploy.sh"
echo "   3. Start the services"
echo "   4. Run health checks: /opt/sre-backend/health-check.sh"