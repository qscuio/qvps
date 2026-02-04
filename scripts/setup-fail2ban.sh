#!/bin/bash
# Setup fail2ban with nginx and SSH protection
# Ban time: 1 month for all violations

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/configs/fail2ban"

echo "=== Setting up fail2ban ==="

# Install fail2ban if not present
if ! command -v fail2ban-client &> /dev/null; then
    echo "Installing fail2ban..."
    apt-get update
    apt-get install -y fail2ban
fi

# Backup existing config
if [ -d /etc/fail2ban ]; then
    echo "Backing up existing fail2ban config..."
    cp -r /etc/fail2ban /etc/fail2ban.backup.$(date +%Y%m%d%H%M%S) 2>/dev/null || true
fi

# Copy custom filters
echo "Installing custom filters..."
cp "$CONFIG_DIR/filter.d/"*.conf /etc/fail2ban/filter.d/

# Copy jail configuration
echo "Installing jail configuration..."
cp "$CONFIG_DIR/jail.d/"*.conf /etc/fail2ban/jail.d/

# Test configuration
echo "Testing fail2ban configuration..."
fail2ban-client -t

# Restart fail2ban
echo "Restarting fail2ban..."
systemctl restart fail2ban
systemctl enable fail2ban

# Show status
echo ""
echo "=== Fail2ban Status ==="
fail2ban-client status

echo ""
echo "=== Active Jails ==="
fail2ban-client status | grep "Jail list" | sed 's/.*://' | tr ',' '\n' | while read jail; do
    jail=$(echo "$jail" | xargs)
    if [ -n "$jail" ]; then
        echo "--- $jail ---"
        fail2ban-client status "$jail" 2>/dev/null || true
    fi
done

echo ""
echo "Setup complete! Ban time is set to 1 month (30 days) for all jails."
echo ""
echo "Useful commands:"
echo "  fail2ban-client status                    # Show all jails"
echo "  fail2ban-client status nginx-sensitive-files  # Show specific jail"
echo "  fail2ban-client set nginx-sensitive-files unbanip <IP>  # Unban IP"
echo "  fail2ban-client set nginx-sensitive-files banip <IP>    # Ban IP manually"
