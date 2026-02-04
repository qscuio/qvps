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
