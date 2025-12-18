#!/usr/bin/env python3
"""
Simple Runbooks API Server for Demo
Serves static JSON data without authentication
"""

import json
import logging
from pathlib import Path
from http.server import HTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, parse_qs

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s"
)
logger = logging.getLogger(__name__)

# Data path
DATA_PATH = Path(__file__).parent.parent / "data" / "runbooks_data"

class RunbooksAPIHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        """Handle GET requests"""
        try:
            parsed_url = urlparse(self.path)
            path = parsed_url.path
            query_params = parse_qs(parsed_url.query)
            
            logger.info(f"Handling request: {path}")
            
            if path == "/health":
                self.send_json_response({"status": "healthy", "service": "runbooks-api"})
            elif path == "/runbooks/search":
                self.handle_runbooks_search(query_params)
            elif path == "/runbooks/incident":
                self.handle_incident_playbooks(query_params)
            elif path == "/runbooks/troubleshooting":
                self.handle_troubleshooting_guides(query_params)
            else:
                self.send_error(404, "Endpoint not found")
                
        except Exception as e:
            logger.error(f"Error handling request: {e}")
            self.send_error(500, str(e))
    
    def handle_runbooks_search(self, query_params):
        """Handle runbooks search requests"""
        try:
            with open(DATA_PATH / "troubleshooting_guides.json", "r") as f:
                runbooks_data = json.load(f)
            self.send_json_response(runbooks_data)
        except FileNotFoundError:
            self.send_error(404, "Runbooks search data not found")
    
    def handle_incident_playbooks(self, query_params):
        """Handle incident playbooks requests"""
        try:
            with open(DATA_PATH / "incident_playbooks.json", "r") as f:
                playbooks_data = json.load(f)
            self.send_json_response(playbooks_data)
        except FileNotFoundError:
            self.send_error(404, "Incident playbooks data not found")
    
    def handle_troubleshooting_guides(self, query_params):
        """Handle troubleshooting guides requests"""
        try:
            with open(DATA_PATH / "troubleshooting_guides.json", "r") as f:
                guides_data = json.load(f)
            self.send_json_response(guides_data)
        except FileNotFoundError:
            self.send_error(404, "Troubleshooting guides data not found")
    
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
    port = 8014
    server_address = ('localhost', port)
    
    logger.info(f"Starting Runbooks API server on http://localhost:{port}")
    logger.info("Available endpoints:")
    logger.info("  GET /health - Health check")
    logger.info("  GET /runbooks/search - Search runbooks")
    logger.info("  GET /runbooks/incident - Incident playbooks")
    logger.info("  GET /runbooks/troubleshooting - Troubleshooting guides")
    
    try:
        httpd = HTTPServer(server_address, RunbooksAPIHandler)
        httpd.serve_forever()
    except KeyboardInterrupt:
        logger.info("Shutting down server...")
        httpd.shutdown()

if __name__ == "__main__":
    main()