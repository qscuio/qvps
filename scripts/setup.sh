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
