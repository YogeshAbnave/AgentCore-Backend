#!/bin/bash
# Single script to run AgentCore Backend on EC2
# This script handles virtual environment setup, dependencies, and server startup

set -e

echo "🚀 Starting AgentCore Backend Setup on EC2..."

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$SCRIPT_DIR"

# Default configuration
HOST="${HOST:-0.0.0.0}"
SSL_KEYFILE="${SSL_KEYFILE:-}"
SSL_CERTFILE="${SSL_CERTFILE:-}"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --host)
            HOST="$2"
            shift 2
            ;;
        --ssl-keyfile)
            SSL_KEYFILE="$2"
            shift 2
            ;;
        --ssl-certfile)
            SSL_CERTFILE="$2"
            shift 2
            ;;
        --help|-h)
            echo "Usage: $0 [--host HOSTNAME] [--ssl-keyfile PATH] [--ssl-certfile PATH]"
            echo "  --host HOSTNAME       Hostname to bind to (default: 0.0.0.0)"
            echo "  --ssl-keyfile PATH    Path to SSL private key file"
            echo "  --ssl-certfile PATH   Path to SSL certificate file"
            echo ""
            echo "Environment variables:"
            echo "  HOST                  Hostname to bind to"
            echo "  SSL_KEYFILE           SSL private key file path"
            echo "  SSL_CERTFILE          SSL certificate file path"
            exit 0
            ;;
        *)
            echo "Unknown argument: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

echo "📁 Working in directory: $PROJECT_ROOT"
echo "🌐 Host: $HOST"

# Check if we're in the right directory
if [ ! -f "$PROJECT_ROOT/requirements.txt" ]; then
    echo "❌ requirements.txt not found. Please run this script from the AgentCore-Backend directory"
    exit 1
fi

# Step 1: Create virtual environment if it doesn't exist
if [ ! -d "$PROJECT_ROOT/venv" ]; then
    echo "🔧 Creating Python virtual environment..."
    python3 -m venv "$PROJECT_ROOT/venv"
else
    echo "✅ Virtual environment already exists"
fi

# Step 2: Activate virtual environment
echo "🔌 Activating virtual environment..."
source "$PROJECT_ROOT/venv/bin/activate"

# Step 3: Install dependencies
echo "📦 Installing Python dependencies..."
pip install --upgrade pip
pip install -r "$PROJECT_ROOT/requirements.txt"

# Step 4: Create logs directory
mkdir -p "$PROJECT_ROOT/logs"

# Step 5: Check if data directory exists
if [ ! -d "$PROJECT_ROOT/data" ]; then
    echo "❌ Data directory not found. Please ensure the data/ directory exists with mock data"
    exit 1
fi

# Step 6: Prepare server arguments
SERVER_ARGS="--host $HOST"
if [ -n "$SSL_KEYFILE" ] && [ -n "$SSL_CERTFILE" ]; then
    SERVER_ARGS="$SERVER_ARGS --ssl-keyfile $SSL_KEYFILE --ssl-certfile $SSL_CERTFILE"
    echo "🔒 Using SSL certificates:"
    echo "   Host: $HOST"
    echo "   Key: $SSL_KEYFILE"
    echo "   Cert: $SSL_CERTFILE"
    PROTOCOL="https"
else
    echo "🌐 Running without SSL (HTTP mode)"
    PROTOCOL="http"
fi

# Step 7: Start all servers
echo "📊 Starting all FastAPI servers..."

cd "$PROJECT_ROOT/servers"

# Function to start a server in background
start_server() {
    local server_name=$1
    local server_script=$2
    local port=$3
    
    echo "🏗️  Starting $server_name on port $port..."
    nohup python3 "$server_script" $SERVER_ARGS > "$PROJECT_ROOT/logs/${server_name,,}_server.log" 2>&1 &
    local pid=$!
    echo $pid > "$PROJECT_ROOT/logs/${server_name,,}_server.pid"
    sleep 1
    
    # Check if server started successfully
    if kill -0 $pid 2>/dev/null; then
        echo "✅ $server_name started successfully (PID: $pid)"
    else
        echo "❌ Failed to start $server_name"
        return 1
    fi
}

# Start individual servers
start_server "K8s" "k8s_server.py" "8011"
start_server "Logs" "logs_server.py" "8012"
start_server "Metrics" "metrics_server.py" "8013"
start_server "Runbooks" "runbooks_server.py" "8014"

# Wait a moment for all servers to fully start
sleep 3

echo ""
echo "✅ AgentCore Backend started successfully!"
echo "📊 API Endpoints:"
echo "   K8s API:      $PROTOCOL://$HOST:8011"
echo "   Logs API:     $PROTOCOL://$HOST:8012"
echo "   Metrics API:  $PROTOCOL://$HOST:8013"
echo "   Runbooks API: $PROTOCOL://$HOST:8014"
echo ""
echo "📚 API Documentation:"
echo "   K8s Docs:      $PROTOCOL://$HOST:8011/docs"
echo "   Logs Docs:     $PROTOCOL://$HOST:8012/docs"
echo "   Metrics Docs:  $PROTOCOL://$HOST:8013/docs"
echo "   Runbooks Docs: $PROTOCOL://$HOST:8014/docs"
echo ""
echo "🧪 Test the APIs:"
echo "   curl -H 'X-API-Key: demo-api-key-12345' $PROTOCOL://$HOST:8011/"
echo "   curl -H 'X-API-Key: demo-api-key-12345' $PROTOCOL://$HOST:8012/"
echo "   curl -H 'X-API-Key: demo-api-key-12345' $PROTOCOL://$HOST:8013/"
echo "   curl -H 'X-API-Key: demo-api-key-12345' $PROTOCOL://$HOST:8014/"
echo ""
echo "📝 Logs are being written to: $PROJECT_ROOT/logs/"
echo "🛑 To stop all servers, run: ./stop_backend_ec2.sh"
echo ""
echo "🔑 API Key for testing: demo-api-key-12345"

# Create a simple stop script
cat > "$PROJECT_ROOT/stop_backend_ec2.sh" << 'EOF'
#!/bin/bash
# Stop all AgentCore Backend servers

echo "🛑 Stopping AgentCore Backend servers..."

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOGS_DIR="$SCRIPT_DIR/logs"

# Function to stop a server
stop_server() {
    local server_name=$1
    local pid_file="$LOGS_DIR/${server_name,,}_server.pid"
    
    if [ -f "$pid_file" ]; then
        local pid=$(cat "$pid_file")
        if kill -0 $pid 2>/dev/null; then
            echo "🔴 Stopping $server_name (PID: $pid)..."
            kill $pid
            sleep 2
            
            # Force kill if still running
            if kill -0 $pid 2>/dev/null; then
                echo "⚡ Force killing $server_name..."
                kill -9 $pid
            fi
            
            rm -f "$pid_file"
            echo "✅ $server_name stopped"
        else
            echo "⚠️  $server_name was not running"
            rm -f "$pid_file"
        fi
    else
        echo "⚠️  No PID file found for $server_name"
    fi
}

# Stop all servers
stop_server "K8s"
stop_server "Logs"
stop_server "Metrics"
stop_server "Runbooks"

# Also kill any remaining python processes running our servers
pkill -f "k8s_server.py" 2>/dev/null || true
pkill -f "logs_server.py" 2>/dev/null || true
pkill -f "metrics_server.py" 2>/dev/null || true
pkill -f "runbooks_server.py" 2>/dev/null || true

echo "✅ All servers stopped"
EOF

chmod +x "$PROJECT_ROOT/stop_backend_ec2.sh"

echo "📋 Setup complete! Backend is running and ready to serve requests."