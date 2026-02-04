#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/configs"

generate_self_signed() {
    local domain=$1
    local cert_dir="/etc/ssl/qvps"

    mkdir -p "$cert_dir"

    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout "$cert_dir/$domain.key" \
        -out "$cert_dir/$domain.crt" \
        -subj "/CN=$domain/O=QVPS/C=US"

    echo "Self-signed certificate generated for $domain"
}

configure_ssl_nginx() {
    local domain=$1
    local site_config=$2
    local cert_path=$3
    local key_path=$4

    # Add SSL configuration to site
    cat >> "/etc/nginx/sites-available/$site_config" << SSLCONF

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name $domain;

    ssl_certificate $cert_path;
    ssl_certificate_key $key_path;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384;
    ssl_prefer_server_ciphers off;
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 1d;

    # Rate limiting
    limit_req zone=req_limit burst=20 nodelay;
    limit_conn conn_limit 10;

    root /var/www/html;
    index index.html;

    location / {
        try_files \$uri \$uri/ =404;
    }
}
SSLCONF
}

# SERVER_DOMAIN - Welcome page
if [ -n "${SERVER_DOMAIN:-}" ]; then
    echo "Configuring SSL for $SERVER_DOMAIN..."

    # Update default site with domain
    sed -i "s/server_name _;/server_name $SERVER_DOMAIN;/" /etc/nginx/sites-available/default

    # Try Let's Encrypt first
    if certbot --nginx -d "$SERVER_DOMAIN" --non-interactive --agree-tos --email admin@$SERVER_DOMAIN --redirect; then
        echo "Let's Encrypt certificate obtained for $SERVER_DOMAIN"
    else
        echo "Let's Encrypt failed, generating self-signed certificate..."
        generate_self_signed "$SERVER_DOMAIN"
        configure_ssl_nginx "$SERVER_DOMAIN" "default" "/etc/ssl/qvps/$SERVER_DOMAIN.crt" "/etc/ssl/qvps/$SERVER_DOMAIN.key"
    fi
else
    echo "SERVER_DOMAIN not set, generating self-signed certificate for localhost..."
    generate_self_signed "localhost"
    configure_ssl_nginx "localhost" "default" "/etc/ssl/qvps/localhost.crt" "/etc/ssl/qvps/localhost.key"
fi

# DEMO_APP_DOMAIN - Sample app
if [ -n "${DEMO_APP_DOMAIN:-}" ]; then
    echo "Configuring SSL for $DEMO_APP_DOMAIN..."

    # Update demo-app site with domain
    sed -i "s/DEMO_APP_DOMAIN_PLACEHOLDER/$DEMO_APP_DOMAIN/" /etc/nginx/sites-available/demo-app

    # Enable the site
    ln -sf /etc/nginx/sites-available/demo-app /etc/nginx/sites-enabled/demo-app

    # Try Let's Encrypt first
    if certbot --nginx -d "$DEMO_APP_DOMAIN" --non-interactive --agree-tos --email admin@$DEMO_APP_DOMAIN --redirect; then
        echo "Let's Encrypt certificate obtained for $DEMO_APP_DOMAIN"
    else
        echo "Let's Encrypt failed, generating self-signed certificate..."
        generate_self_signed "$DEMO_APP_DOMAIN"
    fi
fi

# Reload Nginx
nginx -t && systemctl reload nginx

echo "SSL configuration complete"
