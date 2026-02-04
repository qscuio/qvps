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
