#!/usr/bin/env python3
"""
Simple Metrics API Server for Demo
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
DATA_PATH = Path(__file__).parent.parent / "data" / "metrics_data"

class MetricsAPIHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        """Handle GET requests"""
        try:
            parsed_url = urlparse(self.path)
            path = parsed_url.path
            query_params = parse_qs(parsed_url.query)
            
            logger.info(f"Handling request: {path}")
            
            if path == "/health":
                self.send_json_response({"status": "healthy", "service": "metrics-api"})
            elif path == "/metrics/performance":
                self.handle_performance_metrics(query_params)
            elif path == "/metrics/availability":
                self.handle_availability_metrics(query_params)
            elif path == "/metrics/response_times":
                self.handle_response_times(query_params)
            elif path == "/metrics/error_rates":
                self.handle_error_rates(query_params)
            else:
                self.send_error(404, "Endpoint not found")
                
        except Exception as e:
            logger.error(f"Error handling request: {e}")
            self.send_error(500, str(e))
    
    def handle_performance_metrics(self, query_params):
        """Handle performance metrics requests"""
        try:
            with open(DATA_PATH / "response_times.json", "r") as f:
                metrics_data = json.load(f)
            self.send_json_response(metrics_data)
        except FileNotFoundError:
            self.send_error(404, "Performance metrics data not found")
    
    def handle_availability_metrics(self, query_params):
        """Handle availability metrics requests"""
        try:
            with open(DATA_PATH / "availability.json", "r") as f:
                availability_data = json.load(f)
            self.send_json_response(availability_data)
        except FileNotFoundError:
            self.send_error(404, "Availability metrics data not found")
    
    def handle_response_times(self, query_params):
        """Handle response times requests"""
        try:
            with open(DATA_PATH / "response_times.json", "r") as f:
                response_data = json.load(f)
            self.send_json_response(response_data)
        except FileNotFoundError:
            self.send_error(404, "Response times data not found")
    
    def handle_error_rates(self, query_params):
        """Handle error rates requests"""
        try:
            with open(DATA_PATH / "error_rates.json", "r") as f:
                error_data = json.load(f)
            self.send_json_response(error_data)
        except FileNotFoundError:
            self.send_error(404, "Error rates data not found")
    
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
    port = 8013
    server_address = ('localhost', port)
    
    logger.info(f"Starting Metrics API server on http://localhost:{port}")
    logger.info("Available endpoints:")
    logger.info("  GET /health - Health check")
    logger.info("  GET /metrics/performance - Performance metrics")
    logger.info("  GET /metrics/availability - Availability metrics")
    logger.info("  GET /metrics/response_times - Response times")
    logger.info("  GET /metrics/error_rates - Error rates")
    
    try:
        httpd = HTTPServer(server_address, MetricsAPIHandler)
        httpd.serve_forever()
    except KeyboardInterrupt:
        logger.info("Shutting down server...")
        httpd.shutdown()

if __name__ == "__main__":
    main()