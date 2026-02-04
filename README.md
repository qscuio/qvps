# QVPS - Quick VPS Setup

Automated Ubuntu/Debian VPS setup with security hardening via GitHub Actions.

## Features

- **Security Hardened**: UFW firewall, fail2ban, SSH hardening, sysctl tuning
- **Web Ready**: Nginx with rate limiting, SSL certificates (Let's Encrypt or self-signed)
- **Docker Ready**: Docker + Compose with web network
- **User Setup**: Non-root `qvps` user with sudo access

## Quick Start

1. Fork this repository
2. Add secrets in Settings > Secrets > Actions:
   - `SERVER_IP` (required): Your server IP
   - `SSH_PRIVATE_KEY` (required): Private key for root SSH access
   - `SERVER_DOMAIN` (optional): Domain for main site
   - `DEMO_APP_DOMAIN` (optional): Domain for demo app
3. Go to Actions > Setup VPS > Run workflow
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
