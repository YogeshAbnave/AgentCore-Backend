#!/usr/bin/env python3
"""
Simple Logs API Server for Demo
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
DATA_PATH = Path(__file__).parent.parent / "data" / "logs_data"

class LogsAPIHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        """Handle GET requests"""
        try:
            parsed_url = urlparse(self.path)
            path = parsed_url.path
            query_params = parse_qs(parsed_url.query)
            
            logger.info(f"Handling request: {path}")
            
            if path == "/health":
                self.send_json_response({"status": "healthy", "service": "logs-api"})
            elif path == "/logs/search":
                self.handle_logs_search(query_params)
            elif path == "/logs/patterns":
                self.handle_log_patterns(query_params)
            else:
                self.send_error(404, "Endpoint not found")
                
        except Exception as e:
            logger.error(f"Error handling request: {e}")
            self.send_error(500, str(e))
    
    def handle_logs_search(self, query_params):
        """Handle log search requests"""
        try:
            # For demo, return log counts data
            with open(DATA_PATH / "log_counts.json", "r") as f:
                logs_data = json.load(f)
            self.send_json_response(logs_data)
        except FileNotFoundError:
            self.send_error(404, "Log search data not found")
    
    def handle_log_patterns(self, query_params):
        """Handle log patterns requests"""
        try:
            with open(DATA_PATH / "log_patterns.json", "r") as f:
                patterns_data = json.load(f)
            self.send_json_response(patterns_data)
        except FileNotFoundError:
            self.send_error(404, "Log patterns data not found")
    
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
    port = 8012
    server_address = ('localhost', port)
    
    logger.info(f"Starting Logs API server on http://localhost:{port}")
    logger.info("Available endpoints:")
    logger.info("  GET /health - Health check")
    logger.info("  GET /logs/search - Search logs")
    logger.info("  GET /logs/patterns - Log patterns")
    
    try:
        httpd = HTTPServer(server_address, LogsAPIHandler)
        httpd.serve_forever()
    except KeyboardInterrupt:
        logger.info("Shutting down server...")
        httpd.shutdown()

if __name__ == "__main__":
    main()