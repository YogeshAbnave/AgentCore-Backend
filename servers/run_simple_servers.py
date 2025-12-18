#!/usr/bin/env python3
"""
Run all simple demo servers concurrently
"""

import logging
import subprocess
import sys
import threading
import time
from pathlib import Path

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s"
)
logger = logging.getLogger(__name__)

def run_server(server_script, server_name):
    """Run a server script"""
    try:
        logger.info(f"Starting {server_name}...")
        process = subprocess.Popen(
            [sys.executable, server_script],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            universal_newlines=True,
            bufsize=1
        )
        
        # Stream output
        for line in process.stdout:
            if line.strip():
                logger.info(f"[{server_name}] {line.strip()}")
                
    except Exception as e:
        logger.error(f"Error running {server_name}: {e}")

def main():
    """Main function to start all servers"""
    servers = [
        ("simple_k8s_server.py", "K8s API"),
        ("simple_logs_server.py", "Logs API"),
        ("simple_metrics_server.py", "Metrics API"),
        ("simple_runbooks_server.py", "Runbooks API")
    ]
    
    logger.info("🚀 Starting SRE Agent Demo Backend (Simple Version)...")
    logger.info("=" * 60)
    
    threads = []
    
    # Start each server in its own thread
    for script, name in servers:
        thread = threading.Thread(
            target=run_server,
            args=(script, name),
            daemon=True
        )
        thread.start()
        threads.append(thread)
        time.sleep(1)  # Stagger startup
    
    logger.info("=" * 60)
    logger.info("✅ All servers started!")
    logger.info("📊 K8s API: http://localhost:8011")
    logger.info("📋 Logs API: http://localhost:8012")
    logger.info("📈 Metrics API: http://localhost:8013")
    logger.info("📚 Runbooks API: http://localhost:8014")
    logger.info("")
    logger.info("🔍 Test endpoints:")
    logger.info("  curl http://localhost:8011/health")
    logger.info("  curl http://localhost:8012/health")
    logger.info("  curl http://localhost:8013/health")
    logger.info("  curl http://localhost:8014/health")
    logger.info("")
    logger.info("Press Ctrl+C to stop all servers")
    logger.info("=" * 60)
    
    try:
        # Keep main thread alive
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        logger.info("\n🛑 Shutting down all servers...")
        logger.info("Servers will stop automatically.")

if __name__ == "__main__":
    main()