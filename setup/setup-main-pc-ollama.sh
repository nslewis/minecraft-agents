#!/usr/bin/env bash
# ── Minecraft Agents — Main PC Ollama Exposure ──
#
# Configures Ollama on the main PC to accept LAN connections
# so the spare PC's Mindcraft bots can reach it.
#
# Usage:
#   chmod +x setup-main-pc-ollama.sh
#   ./setup-main-pc-ollama.sh

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

log()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
info() { echo -e "${BLUE}[i]${NC} $1"; }
err()  { echo -e "${RED}[✗]${NC} $1"; }

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║       Main PC — Expose Ollama to LAN                       ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# Check Ollama is installed
if ! command -v ollama &>/dev/null; then
    err "Ollama is not installed. Install it first: curl -fsSL https://ollama.com/install.sh | sh"
    exit 1
fi

# ── Configure Ollama to listen on all interfaces ──
OLLAMA_SERVICE="/etc/systemd/system/ollama.service"
OLLAMA_SERVICE_D="/etc/systemd/system/ollama.service.d"

if [[ -f "$OLLAMA_SERVICE" ]]; then
    # Check if already configured
    if grep -q "OLLAMA_HOST=0.0.0.0" "$OLLAMA_SERVICE" 2>/dev/null || \
       ([ -d "$OLLAMA_SERVICE_D" ] && grep -rq "OLLAMA_HOST=0.0.0.0" "$OLLAMA_SERVICE_D" 2>/dev/null); then
        log "Ollama is already configured to listen on 0.0.0.0"
    else
        info "Creating systemd override to expose Ollama on LAN..."

        sudo mkdir -p "$OLLAMA_SERVICE_D"
        sudo tee "$OLLAMA_SERVICE_D/lan-access.conf" > /dev/null <<EOF
[Service]
Environment="OLLAMA_HOST=0.0.0.0"
EOF

        sudo systemctl daemon-reload
        sudo systemctl restart ollama
        log "Ollama configured to listen on all interfaces (0.0.0.0:11434)"
    fi
else
    warn "Ollama systemd service not found at $OLLAMA_SERVICE"
    info "If you run Ollama manually, start it with:"
    echo "  OLLAMA_HOST=0.0.0.0 ollama serve"
fi

# ── Pull required models ──
info "Ensuring required models are available..."

if ! pgrep -x "ollama" > /dev/null; then
    warn "Ollama doesn't appear to be running. Waiting..."
    sleep 3
fi

MODELS=("llama3.1:8b" "nomic-embed-text")
for model in "${MODELS[@]}"; do
    if ollama list 2>/dev/null | grep -q "$model"; then
        log "Model already available: $model"
    else
        info "Pulling $model..."
        ollama pull "$model"
        log "Pulled: $model"
    fi
done

# ── Verify ──
echo ""
LAN_IP=$(hostname -I | awk '{print $1}')
info "Verifying Ollama is accessible..."

if curl -s "http://localhost:11434" > /dev/null 2>&1; then
    log "Ollama responding on localhost"
else
    warn "Ollama not responding on localhost — it may still be starting"
fi

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    Setup Complete                           ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
log "Ollama is exposed on: http://$LAN_IP:11434"
log "Models available: llama3.1:8b, nomic-embed-text"
echo ""
info "On the spare PC, set MAIN_PC_IP=$LAN_IP in .env"
info "Mindcraft profiles will connect to: http://$LAN_IP:11434"
echo ""
warn "Security note: Ollama is now accessible to all devices on your LAN."
warn "Do not expose port 11434 to the internet without authentication."
