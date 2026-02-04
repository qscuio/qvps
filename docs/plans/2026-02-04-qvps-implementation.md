# QVPS Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Create a GitHub repository that automatically sets up a fresh Ubuntu/Debian VPS with tools, web server, and hardened security via GitHub Actions.

**Architecture:** Shell scripts organized by function, executed sequentially by a main orchestrator. GitHub Actions workflow SSHs to target server, copies files, runs setup. Configs are templated where needed.

**Tech Stack:** Bash, GitHub Actions, Nginx, Docker, UFW, fail2ban, Certbot, OpenSSL

---

### Task 1: Create Directory Structure

**Files:**
- Create: `.github/workflows/` directory
- Create: `scripts/` directory
- Create: `configs/nginx/sites-available/` directory
- Create: `services/welcome/` directory
- Create: `services/sample-app/` directory

**Step 1: Create all directories**

```bash
mkdir -p .github/workflows scripts configs/nginx/sites-available services/welcome services/sample-app
```

**Step 2: Verify structure**

Run: `find . -type d | grep -v ".git$" | sort`
Expected: All directories listed

**Step 3: Commit**

```bash
git add .
git commit -m "chore: create directory structure"
```

---

### Task 2: Create Main Orchestrator Script

**Files:**
- Create: `scripts/setup.sh`

**Step 1: Write the orchestrator script**

```bash
#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== QVPS Setup Starting ==="

echo "[1/7] Updating system and installing packages..."
bash "$SCRIPT_DIR/01-system-update.sh"

echo "[2/7] Configuring security..."
bash "$SCRIPT_DIR/02-security.sh"

echo "[3/7] Installing Docker..."
bash "$SCRIPT_DIR/03-docker.sh"

echo "[4/7] Installing Nginx..."
bash "$SCRIPT_DIR/04-nginx.sh"

echo "[5/7] Creating user..."
bash "$SCRIPT_DIR/05-user.sh"

echo "[6/7] Setting up swap..."
bash "$SCRIPT_DIR/06-swap.sh"

echo "[7/7] Configuring SSL certificates..."
bash "$SCRIPT_DIR/07-certs.sh"

echo "=== QVPS Setup Complete ==="
echo "SSH access: ssh -p 2222 qvps@$(hostname -I | awk '{print $1}')"
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/setup.sh
git add scripts/setup.sh
git commit -m "feat: add main orchestrator script"
```

---

### Task 3: Create System Update Script

**Files:**
- Create: `scripts/01-system-update.sh`

**Step 1: Write the system update script**

```bash
#!/bin/bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get upgrade -y

apt-get install -y \
    vim \
    curl \
    wget \
    git \
    htop \
    tmux \
    build-essential \
    ufw \
    fail2ban \
    unattended-upgrades \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release

# Enable unattended upgrades
cat > /etc/apt/apt.conf.d/20auto-upgrades << 'APTCONF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
APTCONF

echo "System update complete"
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/01-system-update.sh
git add scripts/01-system-update.sh
git commit -m "feat: add system update script"
```

---

### Task 4: Create Security Hardening Configs

**Files:**
- Create: `configs/sshd_config`
- Create: `configs/sysctl.conf`
- Create: `configs/jail.local`

**Step 1: Write SSH config**

```
# Hardened SSH Configuration
Port 2222
Protocol 2

PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys

MaxAuthTries 3
MaxSessions 3
LoginGraceTime 30

X11Forwarding no
AllowTcpForwarding no
AllowAgentForwarding no

UsePAM yes
PrintMotd no
AcceptEnv LANG LC_*

Subsystem sftp /usr/lib/openssh/sftp-server
```

**Step 2: Write sysctl security config**

```
# Network Security
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1

# IPv6 Security
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0

# Kernel Security
kernel.randomize_va_space = 2
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
```

**Step 3: Write fail2ban config**

```
[DEFAULT]
bantime = 600
findtime = 600
maxretry = 3
backend = systemd

[sshd]
enabled = true
port = 2222
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 600

[nginx-limit-req]
enabled = true
filter = nginx-limit-req
port = http,https
logpath = /var/log/nginx/error.log
maxretry = 5
bantime = 600
```

**Step 4: Commit configs**

```bash
git add configs/sshd_config configs/sysctl.conf configs/jail.local
git commit -m "feat: add security hardening configs"
```

---

### Task 5: Create Security Script

**Files:**
- Create: `scripts/02-security.sh`

**Step 1: Write the security script**

```bash
#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/configs"

# Configure UFW firewall
ufw default deny incoming
ufw default allow outgoing
ufw allow 2222/tcp comment 'SSH'
ufw allow 80/tcp comment 'HTTP'
ufw allow 443/tcp comment 'HTTPS'
echo "y" | ufw enable

# Apply sysctl settings
cp "$CONFIG_DIR/sysctl.conf" /etc/sysctl.d/99-security.conf
sysctl --system

# Configure fail2ban
cp "$CONFIG_DIR/jail.local" /etc/fail2ban/jail.local
systemctl enable fail2ban
systemctl restart fail2ban

# SSH will be configured after user creation (02-security runs before 05-user)
# We copy sshd_config but don't restart yet - that happens in 05-user.sh

echo "Security configuration complete"
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/02-security.sh
git add scripts/02-security.sh
git commit -m "feat: add security hardening script"
```

---

### Task 6: Create Docker Script

**Files:**
- Create: `scripts/03-docker.sh`

**Step 1: Write the Docker installation script**

```bash
#!/bin/bash
set -euo pipefail

# Add Docker GPG key
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

# Add Docker repository
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Enable and start Docker
systemctl enable docker
systemctl start docker

# Create web network for services
docker network create web || true

# Enable IP forwarding for Docker (override security sysctl)
echo "net.ipv4.ip_forward = 1" > /etc/sysctl.d/99-docker.conf
sysctl --system

echo "Docker installation complete"
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/03-docker.sh
git add scripts/03-docker.sh
git commit -m "feat: add Docker installation script"
```

---

### Task 7: Create Nginx Configs

**Files:**
- Create: `configs/nginx/nginx.conf`
- Create: `configs/nginx/sites-available/default`
- Create: `configs/nginx/sites-available/demo-app`

**Step 1: Write main nginx.conf with rate limiting**

```nginx
user www-data;
worker_processes auto;
pid /run/nginx.pid;
include /etc/nginx/modules-enabled/*.conf;

events {
    worker_connections 1024;
    multi_accept on;
}

http {
    # Basic Settings
    sendfile on;
    tcp_nopush on;
    types_hash_max_size 2048;
    server_tokens off;

    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    # Rate Limiting Zones
    limit_req_zone $binary_remote_addr zone=req_limit:10m rate=10r/s;
    limit_conn_zone $binary_remote_addr zone=conn_limit:10m;

    # Logging
    access_log /var/log/nginx/access.log;
    error_log /var/log/nginx/error.log;

    # Gzip
    gzip on;
    gzip_vary on;
    gzip_proxied any;
    gzip_comp_level 6;
    gzip_types text/plain text/css text/xml application/json application/javascript application/rss+xml application/atom+xml image/svg+xml;

    # Security Headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # Virtual Host Configs
    include /etc/nginx/conf.d/*.conf;
    include /etc/nginx/sites-enabled/*;
}
```

**Step 2: Write default site config**

```nginx
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    # Rate limiting
    limit_req zone=req_limit burst=20 nodelay;
    limit_conn conn_limit 10;

    root /var/www/html;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }

    # Security
    location ~ /\. {
        deny all;
    }
}
```

**Step 3: Write demo-app reverse proxy config**

```nginx
server {
    listen 80;
    server_name DEMO_APP_DOMAIN_PLACEHOLDER;

    # Rate limiting
    limit_req zone=req_limit burst=20 nodelay;
    limit_conn conn_limit 10;

    location / {
        proxy_pass http://demo-app:80;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
    }
}
```

**Step 4: Commit configs**

```bash
git add configs/nginx/
git commit -m "feat: add Nginx configs with rate limiting"
```

---

### Task 8: Create Nginx Script

**Files:**
- Create: `scripts/04-nginx.sh`

**Step 1: Write the Nginx installation script**

```bash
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
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/04-nginx.sh
git add scripts/04-nginx.sh
git commit -m "feat: add Nginx installation script"
```

---

### Task 9: Create User Script

**Files:**
- Create: `scripts/05-user.sh`

**Step 1: Write the user creation script**

```bash
#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/configs"
USERNAME="qvps"

# Create user if not exists
if ! id "$USERNAME" &>/dev/null; then
    useradd -m -s /bin/bash "$USERNAME"
    echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$USERNAME
    chmod 440 /etc/sudoers.d/$USERNAME
fi

# Add user to docker group
usermod -aG docker "$USERNAME"

# Copy SSH keys from root
mkdir -p /home/$USERNAME/.ssh
cp /root/.ssh/authorized_keys /home/$USERNAME/.ssh/authorized_keys
chown -R $USERNAME:$USERNAME /home/$USERNAME/.ssh
chmod 700 /home/$USERNAME/.ssh
chmod 600 /home/$USERNAME/.ssh/authorized_keys

# Now apply SSH config and restart (user exists now)
cp "$CONFIG_DIR/sshd_config" /etc/ssh/sshd_config

# Update AllowUsers in sshd_config
sed -i "s/^#AllowUsers.*/AllowUsers $USERNAME/" /etc/ssh/sshd_config
echo "AllowUsers $USERNAME" >> /etc/ssh/sshd_config

systemctl restart sshd

echo "User $USERNAME created with sudo access"
echo "WARNING: Root login is now disabled. Use: ssh -p 2222 $USERNAME@<ip>"
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/05-user.sh
git add scripts/05-user.sh
git commit -m "feat: add user creation script"
```

---

### Task 10: Create Swap Script

**Files:**
- Create: `scripts/06-swap.sh`

**Step 1: Write the swap creation script**

```bash
#!/bin/bash
set -euo pipefail

SWAP_SIZE="2G"
SWAP_FILE="/swapfile"

# Check if swap already exists
if [ -f "$SWAP_FILE" ]; then
    echo "Swap file already exists, skipping"
    exit 0
fi

# Create swap file
fallocate -l $SWAP_SIZE $SWAP_FILE
chmod 600 $SWAP_FILE
mkswap $SWAP_FILE
swapon $SWAP_FILE

# Add to fstab if not present
if ! grep -q "$SWAP_FILE" /etc/fstab; then
    echo "$SWAP_FILE none swap sw 0 0" >> /etc/fstab
fi

# Set swappiness
echo "vm.swappiness = 10" > /etc/sysctl.d/99-swap.conf
sysctl vm.swappiness=10

echo "Swap configured: $SWAP_SIZE"
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/06-swap.sh
git add scripts/06-swap.sh
git commit -m "feat: add swap creation script"
```

---

### Task 11: Create SSL Certificate Script

**Files:**
- Create: `scripts/07-certs.sh`

**Step 1: Write the certificate management script**

```bash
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
```

**Step 2: Make executable and commit**

```bash
chmod +x scripts/07-certs.sh
git add scripts/07-certs.sh
git commit -m "feat: add SSL certificate script"
```

---

### Task 12: Create Welcome Page

**Files:**
- Create: `services/welcome/index.html`

**Step 1: Write the welcome page**

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>QVPS - Server Ready</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            color: #fff;
        }
        .container {
            text-align: center;
            padding: 2rem;
        }
        h1 {
            font-size: 3rem;
            margin-bottom: 1rem;
            background: linear-gradient(90deg, #00d4ff, #00ff88);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
        }
        .status {
            display: inline-block;
            padding: 0.5rem 1.5rem;
            background: rgba(0, 255, 136, 0.1);
            border: 1px solid #00ff88;
            border-radius: 2rem;
            color: #00ff88;
            margin-bottom: 2rem;
        }
        .info {
            color: #888;
            max-width: 400px;
            line-height: 1.6;
        }
        .info code {
            background: rgba(255,255,255,0.1);
            padding: 0.2rem 0.5rem;
            border-radius: 4px;
            font-family: monospace;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>QVPS</h1>
        <div class="status">● Server Online</div>
        <p class="info">
            Your server has been automatically configured with security hardening,
            Docker, Nginx, and SSL. Access via <code>ssh -p 2222 qvps@ip</code>
        </p>
    </div>
</body>
</html>
```

**Step 2: Commit**

```bash
git add services/welcome/index.html
git commit -m "feat: add welcome page"
```

---

### Task 13: Create Sample App

**Files:**
- Create: `services/sample-app/docker-compose.yml`

**Step 1: Write docker-compose.yml**

```yaml
version: '3.8'

services:
  app:
    image: nginx:alpine
    container_name: demo-app
    restart: unless-stopped
    volumes:
      - ./html:/usr/share/nginx/html:ro
    networks:
      - web

networks:
  web:
    external: true
```

**Step 2: Create sample HTML for the app**

Create `services/sample-app/html/index.html`:

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Demo App</title>
    <style>
        body {
            font-family: sans-serif;
            display: flex;
            align-items: center;
            justify-content: center;
            min-height: 100vh;
            background: #0f0f23;
            color: #fff;
        }
        .card {
            background: #1a1a3e;
            padding: 2rem;
            border-radius: 8px;
            text-align: center;
        }
    </style>
</head>
<body>
    <div class="card">
        <h1>🚀 Demo App</h1>
        <p>Replace this with your application.</p>
    </div>
</body>
</html>
```

**Step 3: Commit**

```bash
mkdir -p services/sample-app/html
git add services/sample-app/
git commit -m "feat: add sample Docker app"
```

---

### Task 14: Create GitHub Actions Workflow

**Files:**
- Create: `.github/workflows/setup.yml`

**Step 1: Write the workflow**

```yaml
name: Setup VPS

on:
  workflow_dispatch:
    inputs:
      confirm:
        description: 'Type "yes" to confirm setup'
        required: true
        default: ''

jobs:
  setup:
    runs-on: ubuntu-latest
    if: github.event.inputs.confirm == 'yes'

    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Setup SSH key
        run: |
          mkdir -p ~/.ssh
          echo "${{ secrets.SSH_PRIVATE_KEY }}" > ~/.ssh/id_rsa
          chmod 600 ~/.ssh/id_rsa
          ssh-keyscan -H ${{ secrets.SERVER_IP }} >> ~/.ssh/known_hosts

      - name: Copy files to server
        run: |
          scp -r scripts configs services root@${{ secrets.SERVER_IP }}:/root/qvps-setup/

      - name: Run setup
        env:
          SERVER_DOMAIN: ${{ secrets.SERVER_DOMAIN }}
          DEMO_APP_DOMAIN: ${{ secrets.DEMO_APP_DOMAIN }}
        run: |
          ssh root@${{ secrets.SERVER_IP }} << 'ENDSSH'
            cd /root/qvps-setup
            export SERVER_DOMAIN="${SERVER_DOMAIN:-}"
            export DEMO_APP_DOMAIN="${DEMO_APP_DOMAIN:-}"
            bash scripts/setup.sh
          ENDSSH

      - name: Print summary
        run: |
          echo "=== Setup Complete ==="
          echo "SSH: ssh -p 2222 qvps@${{ secrets.SERVER_IP }}"
          echo "Web: https://${{ secrets.SERVER_IP }}"
          if [ -n "${{ secrets.SERVER_DOMAIN }}" ]; then
            echo "Domain: https://${{ secrets.SERVER_DOMAIN }}"
          fi
          if [ -n "${{ secrets.DEMO_APP_DOMAIN }}" ]; then
            echo "Demo App: https://${{ secrets.DEMO_APP_DOMAIN }}"
          fi
```

**Step 2: Commit**

```bash
git add .github/workflows/setup.yml
git commit -m "feat: add GitHub Actions workflow"
```

---

### Task 15: Create README

**Files:**
- Create: `README.md`

**Step 1: Write the README**

```markdown
# QVPS - Quick VPS Setup

Automated Ubuntu/Debian VPS setup with security hardening via GitHub Actions.

## Features

- **Security Hardened**: UFW firewall, fail2ban, SSH hardening, sysctl tuning
- **Web Ready**: Nginx with rate limiting, SSL certificates (Let's Encrypt or self-signed)
- **Docker Ready**: Docker + Compose with web network
- **User Setup**: Non-root `qvps` user with sudo access

## Quick Start

1. Fork this repository
2. Add secrets in Settings → Secrets → Actions:
   - `SERVER_IP` (required): Your server IP
   - `SSH_PRIVATE_KEY` (required): Private key for root SSH access
   - `SERVER_DOMAIN` (optional): Domain for main site
   - `DEMO_APP_DOMAIN` (optional): Domain for demo app
3. Go to Actions → Setup VPS → Run workflow
4. Type `yes` to confirm

## Post-Setup Access

```bash
ssh -p 2222 qvps@YOUR_SERVER_IP
```

## What Gets Installed

- vim, curl, wget, git, htop, tmux, build-essential
- Docker + Docker Compose
- Nginx + Certbot
- fail2ban + UFW
- Unattended security upgrades

## Security Configuration

- SSH on port 2222 (password auth disabled)
- UFW: Only 2222, 80, 443 open
- fail2ban: Auto-ban after 3 failed SSH attempts
- Nginx: 10 req/s rate limit per IP
- Auto security updates enabled

## License

MIT
```

**Step 2: Commit**

```bash
git add README.md
git commit -m "docs: add README"
```

---

### Task 16: Push to GitHub

**Step 1: Push all commits**

```bash
git push -u origin main
```

---

## Summary

| Task | Description |
|------|-------------|
| 1 | Create directory structure |
| 2 | Main orchestrator script |
| 3 | System update script |
| 4 | Security configs (SSH, sysctl, fail2ban) |
| 5 | Security script |
| 6 | Docker script |
| 7 | Nginx configs |
| 8 | Nginx script |
| 9 | User creation script |
| 10 | Swap script |
| 11 | SSL certificate script |
| 12 | Welcome page |
| 13 | Sample Docker app |
| 14 | GitHub Actions workflow |
| 15 | README |
| 16 | Push to GitHub |
