# QVPS - Automated VPS Setup

## Overview

GitHub repository that automatically sets up a fresh Ubuntu/Debian VPS with essential tools, web server stack, and hardened security via GitHub Actions.

## Repository Structure

```
qvps/
├── .github/
│   └── workflows/
│       └── setup.yml              # Main GitHub Actions workflow
├── scripts/
│   ├── setup.sh                   # Main orchestrator script
│   ├── 01-system-update.sh        # Update & install base packages
│   ├── 02-security.sh             # SSH hardening, UFW, fail2ban, sysctl
│   ├── 03-docker.sh               # Docker installation
│   ├── 04-nginx.sh                # Nginx + rate limiting
│   ├── 05-user.sh                 # Create qvps user with sudo
│   ├── 06-swap.sh                 # Create swap file
│   └── 07-certs.sh                # SSL certificate management
├── configs/
│   ├── sshd_config                # Hardened SSH config (port 2222)
│   ├── sysctl.conf                # Security kernel parameters
│   ├── jail.local                 # fail2ban config
│   └── nginx/
│       ├── nginx.conf             # Main config with rate limiting
│       └── sites-available/
│           ├── default            # Welcome page site
│           └── demo-app           # Sample app reverse proxy
├── services/
│   ├── welcome/
│   │   └── index.html             # Default welcome page
│   └── sample-app/
│       ├── docker-compose.yml     # Template Docker Compose
│       └── nginx-proxy.conf       # Reverse proxy config
├── docs/
│   └── plans/
└── README.md
```

## GitHub Secrets

| Secret | Required | Description |
|--------|----------|-------------|
| `SERVER_IP` | Yes | Target server IP address |
| `SSH_PRIVATE_KEY` | Yes | Private key for root access |
| `SERVER_DOMAIN` | No | Domain for welcome page (e.g., `example.com`) |
| `DEMO_APP_DOMAIN` | No | Domain for sample app (e.g., `app.example.com`) |

## Tools & Services Installed

### Base Packages
- vim, curl, wget, git, htop, tmux
- build-essential
- unattended-upgrades

### Docker
- Docker Engine
- Docker Compose plugin
- `web` network for service communication

### Web Stack
- Nginx (with rate limiting)
- Certbot (Let's Encrypt)
- fail2ban

## Security Configuration

### SSH Hardening (`configs/sshd_config`)
- Port: `2222`
- `PermitRootLogin no`
- `PasswordAuthentication no`
- `PubkeyAuthentication yes`
- `MaxAuthTries 3`
- `AllowUsers qvps`

### Firewall (UFW)
- Allow SSH on port 2222
- Allow HTTP (80)
- Allow HTTPS (443)
- Deny all other incoming traffic

### fail2ban (`configs/jail.local`)
- SSH jail: ban after 3 failed attempts, 10 minute ban
- Nginx rate limit jail: ban IPs hitting 429 errors repeatedly

### Sysctl Hardening (`configs/sysctl.conf`)
- Disable IP forwarding (enabled only for Docker)
- Enable SYN flood protection
- Ignore ICMP redirects
- Log martian packets
- Disable source routing

### Nginx Rate Limiting
- `limit_req_zone`: 10 requests/second per IP
- `limit_conn_zone`: 10 concurrent connections per IP
- Returns 429 when exceeded

### Unattended Upgrades
- Auto-install security updates
- Auto-reboot disabled (manual control)

## SSL Certificate Logic

For each service:
1. If domain secret is provided → Certbot obtains Let's Encrypt certificate
2. If domain is empty → Generate self-signed certificate (allows HTTPS testing)

## User Creation

- Username: `qvps`
- Sudo access: Yes (passwordless)
- SSH key: Copied from root's authorized_keys

## Swap File

- Creates 2GB swap file at `/swapfile`
- Sets appropriate permissions (600)
- Configures swappiness to 10

## Workflow Trigger

Manual only via `workflow_dispatch` - click "Run workflow" in GitHub Actions.

## Post-Setup Access

- SSH: `ssh -p 2222 qvps@SERVER_IP`
- Welcome page: `https://SERVER_DOMAIN` or `https://SERVER_IP`
- Demo app: `https://DEMO_APP_DOMAIN`
