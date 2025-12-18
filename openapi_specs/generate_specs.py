#!/usr/bin/env python3
"""
Generate OpenAPI specification files from templates
This script replaces template variables with actual values to create deployment-specific configs
"""

import os
import logging
from pathlib import Path
from typing import Optional

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s"
)
logger = logging.getLogger(__name__)

def load_backend_domain() -> str:
    """Load BACKEND_DOMAIN from environment or .env file"""
    
    # Default backend domain
    default_domain = "localhost"
    
    # Try to get from environment variable first
    backend_domain = os.getenv("BACKEND_DOMAIN")
    
    if backend_domain:
        logger.info(f"✅ Using backend domain from environment variable: {backend_domain}")
        return backend_domain
    
    # Check if there's a .env file in the backend directory
    script_dir = Path(__file__).parent
    env_file = script_dir.parent / ".env"
    
    if env_file.exists():
        logger.info(f"📋 Loading backend domain from {env_file}...")
        try:
            with open(env_file, 'r') as f:
                for line in f:
                    line = line.strip()
                    if line.startswith("BACKEND_DOMAIN="):
                        domain_from_file = line.split("=", 1)[1].strip().strip('"\'')
                        if domain_from_file:
                            backend_domain = domain_from_file
                            logger.info(f"✅ Using backend domain from .env: {backend_domain}")
                            return backend_domain
        except Exception as e:
            logger.warning(f"Error reading .env file: {e}")
    
    # If no domain found yet, use default and check for gateway config
    backend_domain = default_domain
    if backend_domain == default_domain:
        gateway_config = script_dir.parent.parent / "gateway" / "config.yaml"
        if gateway_config.exists():
            logger.info("📋 Checking gateway config for backend domain...")
            try:
                with open(gateway_config, 'r') as f:
                    for line in f:
                        if line.strip().startswith("gateway_name:"):
                            gateway_name = line.split(":", 1)[1].strip().strip('"\'')
                            if gateway_name and gateway_name != "YOUR_GATEWAY_NAME":
                                # Generate domain from gateway name
                                potential_domain = gateway_name.lower().replace(" ", "-")
                                potential_domain = "".join(c for c in potential_domain if c.isalnum() or c == "-")
                                backend_domain = f"{potential_domain}.example.com"
                                logger.info(f"ℹ️  Generated domain from gateway name: {backend_domain}")
                                break
            except Exception as e:
                logger.warning(f"Error reading gateway config: {e}")
    
    return backend_domain

def generate_spec_from_template(template_path: Path, output_path: Path, backend_domain: str) -> bool:
    """Generate OpenAPI spec from template"""
    try:
        with open(template_path, 'r') as f:
            template_content = f.read()
        
        # Replace template variables
        spec_content = template_content.replace("{{BACKEND_DOMAIN}}", backend_domain)
        
        with open(output_path, 'w') as f:
            f.write(spec_content)
        
        logger.info(f"   📄 {template_path.name} → {output_path.name}")
        return True
        
    except Exception as e:
        logger.error(f"❌ Error processing {template_path.name}: {e}")
        return False

def main():
    """Main function to generate all OpenAPI specs"""
    script_dir = Path(__file__).parent
    
    # Load backend domain
    backend_domain = load_backend_domain()
    
    logger.info("")
    logger.info("🏗️  Generating OpenAPI specifications...")
    logger.info(f"   Backend Domain: {backend_domain}")
    logger.info("")
    
    # List of template files to process
    templates = [
        "k8s_api.yaml.template",
        "logs_api.yaml.template",
        "metrics_api.yaml.template",
        "runbooks_api.yaml.template"
    ]
    
    success_count = 0
    
    # Process each template
    for template_name in templates:
        template_path = script_dir / template_name
        output_name = template_name.replace(".template", "")
        output_path = script_dir / output_name
        
        if not template_path.exists():
            logger.error(f"❌ Template file not found: {template_name}")
            continue
        
        if generate_spec_from_template(template_path, output_path, backend_domain):
            success_count += 1
    
    logger.info("")
    if success_count == len(templates):
        logger.info("✅ OpenAPI specifications generated successfully!")
    else:
        logger.warning(f"⚠️  Generated {success_count}/{len(templates)} specifications")
    
    logger.info("")
    logger.info("💡 To customize the backend domain:")
    logger.info("   export BACKEND_DOMAIN=your-actual-domain.com")
    logger.info("   Or add BACKEND_DOMAIN=your-actual-domain.com to backend/.env")
    logger.info("")
    logger.info("📁 Generated files:")
    
    for template_name in templates:
        output_name = template_name.replace(".template", "")
        output_path = script_dir / output_name
        if output_path.exists():
            logger.info(f"   ✓ {output_name}")

if __name__ == "__main__":
    main()