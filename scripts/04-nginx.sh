#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/configs"
SERVICES_DIR="$(dirname "$SCRIPT_DIR")/services"

# Install Nginx and Certbot
apt-get install -y nginx certbot python3-certbot-nginx

# Backup and replace nginx.conf
cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.backup
cp "$CONFIG_DIR/nginx/nginx.conf" /etc/nginx/nginx.conf

# Setup default site
cp "$CONFIG_DIR/nginx/sites-available/default" /etc/nginx/sites-available/default

# Copy welcome page
mkdir -p /var/www/html
cp "$SERVICES_DIR/welcome/index.html" /var/www/html/index.html

# Setup demo-app site (will be configured with domain later)
cp "$CONFIG_DIR/nginx/sites-available/demo-app" /etc/nginx/sites-available/demo-app

# Enable sites
ln -sf /etc/nginx/sites-available/default /etc/nginx/sites-enabled/default
rm -f /etc/nginx/sites-enabled/demo-app  # Will be enabled when domain is configured

# Test and reload
nginx -t
systemctl enable nginx
systemctl reload nginx

echo "Nginx installation complete"
