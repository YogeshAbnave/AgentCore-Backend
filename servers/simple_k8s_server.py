#!/usr/bin/env python3
"""
Simple K8s API Server for Demo
Serves static JSON data without authentication
"""

import json
import logging
from pathlib import Path
from http.server import HTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, parse_qs
import sys

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s"
)
logger = logging.getLogger(__name__)

# Data path
DATA_PATH = Path(__file__).parent.parent / "data" / "k8s_data"

class K8sAPIHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        """Handle GET requests"""
        try:
            parsed_url = urlparse(self.path)
            path = parsed_url.path
            query_params = parse_qs(parsed_url.query)
            
            logger.info(f"Handling request: {path}")
            
            if path == "/health":
                self.send_json_response({"status": "healthy", "service": "k8s-api"})
            elif path == "/pods/status":
                self.handle_pods_status(query_params)
            elif path == "/deployments/status":
                self.handle_deployments_status(query_params)
            elif path == "/events":
                self.handle_events(query_params)
            elif path == "/resource_usage":
                self.handle_resource_usage(query_params)
            elif path == "/nodes/status":
                self.handle_nodes_status(query_params)
            else:
                self.send_error(404, "Endpoint not found")
                
        except Exception as e:
            logger.error(f"Error handling request: {e}")
            self.send_error(500, str(e))
    
    def handle_pods_status(self, query_params):
        """Handle pods status requests"""
        try:
            with open(DATA_PATH / "pods.json", "r") as f:
                pods_data = json.load(f)
            self.send_json_response(pods_data)
        except FileNotFoundError:
            self.send_error(404, "Pods data not found")
    
    def handle_deployments_status(self, query_params):
        """Handle deployments status requests"""
        try:
            with open(DATA_PATH / "deployments.json", "r") as f:
                deployments_data = json.load(f)
            self.send_json_response(deployments_data)
        except FileNotFoundError:
            self.send_error(404, "Deployments data not found")
    
    def handle_events(self, query_params):
        """Handle events requests"""
        try:
            with open(DATA_PATH / "events.json", "r") as f:
                events_data = json.load(f)
            self.send_json_response(events_data)
        except FileNotFoundError:
            self.send_error(404, "Events data not found")
    
    def handle_resource_usage(self, query_params):
        """Handle resource usage requests"""
        try:
            with open(DATA_PATH / "resource_usage.json", "r") as f:
                resource_data = json.load(f)
            self.send_json_response(resource_data)
        except FileNotFoundError:
            self.send_error(404, "Resource usage data not found")
    
    def handle_nodes_status(self, query_params):
        """Handle nodes status requests"""
        try:
            with open(DATA_PATH / "nodes.json", "r") as f:
                nodes_data = json.load(f)
            self.send_json_response(nodes_data)
        except FileNotFoundError:
            self.send_error(404, "Nodes data not found")
    
    def send_json_response(self, data):
        """Send JSON response"""
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.end_headers()
        self.wfile.write(json.dumps(data, indent=2).encode())
    
    def log_message(self, format, *args):
        """Override to use our logger"""
        logger.info(f"{self.address_string()} - {format % args}")

def main():
    port = 8011
    server_address = ('localhost', port)
    
    logger.info(f"Starting K8s API server on http://localhost:{port}")
    logger.info("Available endpoints:")
    logger.info("  GET /health - Health check")
    logger.info("  GET /pods/status - Pod information")
    logger.info("  GET /deployments/status - Deployment status")
    logger.info("  GET /events - Cluster events")
    logger.info("  GET /resource_usage - Resource usage")
    logger.info("  GET /nodes/status - Node status")
    
    try:
        httpd = HTTPServer(server_address, K8sAPIHandler)
        httpd.serve_forever()
    except KeyboardInterrupt:
        logger.info("Shutting down server...")
        httpd.shutdown()

if __name__ == "__main__":
    main()