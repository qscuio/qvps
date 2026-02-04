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
