# SRE Agent Demo Backend - Setup Complete! 🎉

## What We've Built

I've successfully set up the SRE Agent demo backend infrastructure with the following components:

### ✅ Demo Servers Running
- **K8s API Server**: `http://localhost:8011` - Kubernetes cluster data
- **Logs API Server**: `http://localhost:8012` - Application logs and patterns  
- **Metrics API Server**: `http://localhost:8013` - Performance and availability metrics
- **Runbooks API Server**: `http://localhost:8014` - Operational procedures and guides

### ✅ Mock Data Available
- **K8s Data**: Pods, deployments, events, nodes, resource usage
- **Logs Data**: Log patterns, search results, error counts
- **Metrics Data**: Response times, availability, error rates, throughput
- **Runbooks Data**: Incident playbooks, troubleshooting guides, escalation procedures

### ✅ OpenAPI Specifications Generated
- Complete API documentation for all services
- Proper endpoint definitions and schemas
- Ready for integration with SRE Agent

## 🚀 Quick Start

### Current Status
The demo backend is **CURRENTLY RUNNING** with all 4 servers active!

### Test the APIs
```bash
# Health checks
curl http://localhost:8011/health
curl http://localhost:8012/health  
curl http://localhost:8013/health
curl http://localhost:8014/health

# Sample data endpoints
curl http://localhost:8011/pods/status
curl http://localhost:8012/logs/patterns
curl http://localhost:8013/metrics/availability
curl http://localhost:8014/runbooks/incident
```

### Start/Stop Commands

**To start the demo backend:**
```bash
cd SRE-agent/backend/servers
python run_simple_servers.py
```

**To stop the servers:**
- Press `Ctrl+C` in the terminal running the servers

## 📊 Available Endpoints

### K8s API (Port 8011)
- `GET /health` - Health check
- `GET /pods/status` - Pod information and status
- `GET /deployments/status` - Deployment health
- `GET /events` - Cluster events and warnings
- `GET /resource_usage` - Resource consumption metrics
- `GET /nodes/status` - Node health status

### Logs API (Port 8012)
- `GET /health` - Health check
- `GET /logs/search` - Search application logs
- `GET /logs/patterns` - Log patterns and anomalies

### Metrics API (Port 8013)
- `GET /health` - Health check
- `GET /metrics/performance` - Performance metrics
- `GET /metrics/availability` - Availability metrics
- `GET /metrics/response_times` - Response time data
- `GET /metrics/error_rates` - Error rate statistics

### Runbooks API (Port 8014)
- `GET /health` - Health check
- `GET /runbooks/search` - Search operational runbooks
- `GET /runbooks/incident` - Incident response playbooks
- `GET /runbooks/troubleshooting` - Troubleshooting guides

## 🔧 Technical Details

### Architecture
- **Simple HTTP Servers**: Built with Python's built-in `http.server`
- **No Authentication**: Simplified for demo purposes (no AWS dependencies)
- **JSON Data**: Serves realistic mock data from JSON files
- **CORS Enabled**: Ready for web-based frontends

### Data Structure
```
backend/
├── data/
│   ├── k8s_data/          # Kubernetes mock data
│   ├── logs_data/         # Application logs
│   ├── metrics_data/      # Performance metrics
│   └── runbooks_data/     # Operational procedures
├── openapi_specs/         # API documentation
└── servers/               # Server implementations
    ├── simple_*.py        # Demo server scripts
    └── run_simple_servers.py  # Startup script
```

## 🎯 Next Steps

The demo backend is now ready for:
1. **SRE Agent Integration** - Connect your SRE agent to these APIs
2. **Frontend Development** - Build dashboards using these endpoints  
3. **Testing Scenarios** - Use the realistic mock data for testing
4. **API Documentation** - Reference the OpenAPI specs for integration

## 🐛 Troubleshooting

**If servers won't start:**
- Check if ports 8011-8014 are available
- Ensure Python 3.12+ is installed
- Verify you're in the correct directory

**If data endpoints return 404:**
- Check that JSON data files exist in `backend/data/`
- Verify file permissions

**To check server logs:**
- Server output is displayed in the terminal
- Each request is logged with timestamp and endpoint

---

**Status**: ✅ Demo backend is fully operational and ready for use!