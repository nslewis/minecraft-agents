#!/usr/bin/env bash
# ── Minecraft Agents — Spare PC Setup (Ubuntu 22.04) ──
#
# One-shot installer for the spare PC that runs:
#   - Paper Minecraft server (Docker)
#   - Mindcraft bots (Node.js)
#   - Ollama 3B fallback (when main PC is off)
#   - Tailscale (optional, for friend access)
#
# Usage:
#   chmod +x setup-spare-pc.sh
#   ./setup-spare-pc.sh
#
# The main PC runs Ollama with the primary LLM (llama3.1:8b).
# This script sets up everything else on the spare PC.

set -euo pipefail

# ── Colors ──
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
err()  { echo -e "${RED}[✗]${NC} $1"; }
info() { echo -e "${BLUE}[i]${NC} $1"; }

# ── Pre-flight checks ──
if [[ $EUID -eq 0 ]]; then
    err "Do not run as root. The script will use sudo when needed."
    exit 1
fi

if ! grep -qi "ubuntu" /etc/os-release 2>/dev/null; then
    warn "This script is designed for Ubuntu 22.04. Other distros may work but are untested."
fi

INSTALL_DIR="$HOME/minecraft-agents"
MINDCRAFT_DIR="$INSTALL_DIR/mindcraft"
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║          Minecraft Agents — Spare PC Setup                  ║"
echo "║          Ubuntu 22.04 · Paper MC · Mindcraft · Ollama       ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# ── Load .env if present ──
if [[ -f "$SETUP_DIR/.env" ]]; then
    log "Loading configuration from .env"
    set -a
    # shellcheck source=/dev/null
    source "$SETUP_DIR/.env"
    set +a
else
    warn "No .env file found. Copy .env.example to .env and configure it first."
    warn "Using defaults — you'll need to set MAIN_PC_IP later."
    MAIN_PC_IP="${MAIN_PC_IP:-192.168.1.100}"
    OLLAMA_FALLBACK_MODEL="${OLLAMA_FALLBACK_MODEL:-llama3.2:3b}"
    OLLAMA_EMBEDDING_MODEL="${OLLAMA_EMBEDDING_MODEL:-nomic-embed-text}"
    TAILSCALE_AUTHKEY="${TAILSCALE_AUTHKEY:-}"
    ENABLE_PLAYIT="${ENABLE_PLAYIT:-false}"
fi

# ══════════════════════════════════════════════════════════════
# Step 1: System packages
# ══════════════════════════════════════════════════════════════
info "Step 1/10: Installing system packages..."

sudo apt-get update -qq
sudo apt-get install -y -qq \
    curl \
    git \
    build-essential \
    ca-certificates \
    gnupg \
    lsb-release \
    unzip \
    jq \
    python3 \
    python3-pip

log "System packages installed"

# ══════════════════════════════════════════════════════════════
# Step 2: Docker + Docker Compose
# ══════════════════════════════════════════════════════════════
info "Step 2/10: Installing Docker..."

if command -v docker &>/dev/null; then
    log "Docker already installed: $(docker --version)"
else
    # Add Docker's official GPG key and repository
    sudo install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    sudo chmod a+r /etc/apt/keyrings/docker.gpg

    echo \
        "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
        $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

    sudo apt-get update -qq
    sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-compose-plugin

    # Add current user to docker group
    sudo usermod -aG docker "$USER"
    log "Docker installed. You may need to log out and back in for group changes."
fi

# ══════════════════════════════════════════════════════════════
# Step 3: Node.js v20 LTS (via NodeSource)
# ══════════════════════════════════════════════════════════════
info "Step 3/10: Installing Node.js v20 LTS..."

if command -v node &>/dev/null; then
    NODE_VER=$(node --version)
    if [[ "$NODE_VER" == v20.* ]] || [[ "$NODE_VER" == v18.* ]]; then
        log "Node.js already installed: $NODE_VER"
    else
        warn "Node.js $NODE_VER found. Mindcraft requires v18 or v20 (NOT v24+)."
        warn "Installing Node.js v20 via NodeSource..."
        curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
        sudo apt-get install -y -qq nodejs
    fi
else
    curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
    sudo apt-get install -y -qq nodejs
fi

log "Node.js: $(node --version), npm: $(npm --version)"

# ══════════════════════════════════════════════════════════════
# Step 4: Ollama (local 3B fallback)
# ══════════════════════════════════════════════════════════════
info "Step 4/10: Installing Ollama..."

if command -v ollama &>/dev/null; then
    log "Ollama already installed"
else
    curl -fsSL https://ollama.com/install.sh | sh
    log "Ollama installed"
fi

# ══════════════════════════════════════════════════════════════
# Step 5: Tailscale (optional, for friend access)
# ══════════════════════════════════════════════════════════════
info "Step 5/10: Tailscale setup..."

if [[ -n "$TAILSCALE_AUTHKEY" ]]; then
    if command -v tailscale &>/dev/null; then
        log "Tailscale already installed"
    else
        curl -fsSL https://tailscale.com/install.sh | sh
        log "Tailscale installed"
    fi

    # Connect with auth key
    sudo tailscale up --authkey="$TAILSCALE_AUTHKEY" --accept-routes
    TAILSCALE_IP=$(tailscale ip -4 2>/dev/null || echo "unknown")
    log "Tailscale connected. IP: $TAILSCALE_IP"
    info "Friends connect to: $TAILSCALE_IP:25565"
else
    warn "Skipping Tailscale (no TAILSCALE_AUTHKEY in .env)"
    info "Set TAILSCALE_AUTHKEY later to enable friend access via Tailscale"
fi

# ══════════════════════════════════════════════════════════════
# Step 6: Clone Mindcraft
# ══════════════════════════════════════════════════════════════
info "Step 6/10: Cloning Mindcraft..."

mkdir -p "$INSTALL_DIR"

if [[ -d "$MINDCRAFT_DIR" ]]; then
    log "Mindcraft directory exists, pulling latest..."
    cd "$MINDCRAFT_DIR" && git pull
else
    git clone https://github.com/kolbytn/mindcraft.git "$MINDCRAFT_DIR"
    log "Mindcraft cloned to $MINDCRAFT_DIR"
fi

cd "$MINDCRAFT_DIR"
npm install
log "Mindcraft dependencies installed"

# ══════════════════════════════════════════════════════════════
# Step 7: Pull Ollama models (3B fallback + embedding)
# ══════════════════════════════════════════════════════════════
info "Step 7/10: Pulling Ollama models for local fallback..."

# Start ollama if not running
if ! pgrep -x "ollama" > /dev/null; then
    ollama serve &
    sleep 3
fi

ollama pull "$OLLAMA_FALLBACK_MODEL"
log "Pulled fallback model: $OLLAMA_FALLBACK_MODEL"

ollama pull "$OLLAMA_EMBEDDING_MODEL"
log "Pulled embedding model: $OLLAMA_EMBEDDING_MODEL"

# ══════════════════════════════════════════════════════════════
# Step 8: Set up MC server (Docker Compose)
# ══════════════════════════════════════════════════════════════
info "Step 8/10: Setting up Minecraft server..."

MC_DIR="$INSTALL_DIR/server"
mkdir -p "$MC_DIR"

# Copy docker-compose and .env
cp "$SETUP_DIR/docker-compose.yml" "$MC_DIR/docker-compose.yml"
if [[ -f "$SETUP_DIR/.env" ]]; then
    cp "$SETUP_DIR/.env" "$MC_DIR/.env"
else
    cp "$SETUP_DIR/.env.example" "$MC_DIR/.env"
fi

# Enable playit.gg if requested
if [[ "$ENABLE_PLAYIT" == "true" ]]; then
    info "Enabling playit.gg tunnel..."
    # Uncomment playit service in docker-compose
    sed -i 's/^  # playit:/  playit:/' "$MC_DIR/docker-compose.yml"
    sed -i 's/^  #   /    /g' "$MC_DIR/docker-compose.yml"
    log "playit.gg tunnel enabled in docker-compose.yml"
fi

# Start the MC server
cd "$MC_DIR"
docker compose up -d
log "Minecraft server starting (Paper ${MC_VERSION:-1.21.4})"
info "First start takes a few minutes to download and generate the world."

# ══════════════════════════════════════════════════════════════
# Step 9: Copy Mindcraft profiles
# ══════════════════════════════════════════════════════════════
info "Step 9/10: Setting up Mindcraft profiles..."

PROFILES_SRC="$(dirname "$SETUP_DIR")/profiles"
if [[ -d "$PROFILES_SRC" ]]; then
    # Copy profiles, replacing placeholder IP with actual main PC IP
    mkdir -p "$MINDCRAFT_DIR/profiles"
    for profile in "$PROFILES_SRC"/*.json; do
        if [[ -f "$profile" ]]; then
            sed "s|<MAIN_PC_IP>|$MAIN_PC_IP|g" "$profile" > "$MINDCRAFT_DIR/profiles/$(basename "$profile")"
        fi
    done
    log "Profiles copied to Mindcraft (MAIN_PC_IP=$MAIN_PC_IP)"
else
    warn "No profiles directory found at $PROFILES_SRC"
    info "Run generate_profiles.py to create profiles from persona templates"
fi

# Copy settings.js if present
SETTINGS_SRC="$(dirname "$SETUP_DIR")/settings.js"
if [[ -f "$SETTINGS_SRC" ]]; then
    sed "s|<MAIN_PC_IP>|$MAIN_PC_IP|g" "$SETTINGS_SRC" > "$MINDCRAFT_DIR/settings.js"
    log "settings.js configured"
fi

# ══════════════════════════════════════════════════════════════
# Step 10: Systemd services for auto-start
# ══════════════════════════════════════════════════════════════
info "Step 10/10: Creating systemd services..."

# MC server auto-start
sudo tee /etc/systemd/system/minecraft-server.service > /dev/null <<EOF
[Unit]
Description=Minecraft Paper Server (Docker)
After=docker.service
Requires=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
User=$USER
WorkingDirectory=$MC_DIR
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
TimeoutStartSec=120

[Install]
WantedBy=multi-user.target
EOF

# Ollama auto-start (if not already managed by its own service)
if [[ ! -f /etc/systemd/system/ollama.service ]]; then
    info "Ollama service already managed by its installer"
fi

sudo systemctl daemon-reload
sudo systemctl enable minecraft-server.service
log "Minecraft server will auto-start on boot"

# ══════════════════════════════════════════════════════════════
# Summary
# ══════════════════════════════════════════════════════════════
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    Setup Complete                           ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
log "Minecraft server: localhost:25565 (Paper ${MC_VERSION:-1.21.4})"
log "Mindcraft: $MINDCRAFT_DIR"
log "Ollama fallback: $OLLAMA_FALLBACK_MODEL (local 3B)"
log "Main PC Ollama: http://$MAIN_PC_IP:11434"

if [[ -n "$TAILSCALE_AUTHKEY" ]]; then
    TAILSCALE_IP=$(tailscale ip -4 2>/dev/null || echo "check 'tailscale ip'")
    log "Tailscale: Friends connect to $TAILSCALE_IP:25565"
fi

echo ""
info "Next steps:"
echo "  1. Verify MC server is running:  docker compose -f $MC_DIR/docker-compose.yml logs -f"
echo "  2. Start Mindcraft:              cd $MINDCRAFT_DIR && node main.js --profiles profiles/marcus.json"
echo "  3. Ensure main PC Ollama is exposed: OLLAMA_HOST=0.0.0.0 (see setup-main-pc-ollama.sh)"
echo ""
info "To add yourself to the whitelist:"
echo "  docker exec mc-server rcon-cli whitelist add YourMinecraftName"
echo ""
warn "If this is a fresh login, log out and back in for Docker group permissions."
