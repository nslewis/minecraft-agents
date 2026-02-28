# Minecraft Agents — Setup

Two-machine deployment for embodied AI agents in Minecraft.

## Architecture

```
Spare PC (Ubuntu 22.04)              Main PC (Linux)
┌──────────────────────┐             ┌──────────────────┐
│ Paper MC Server      │             │ Ollama           │
│   (Docker)           │             │  llama3.1:8b     │
│                      │  LAN HTTP   │  nomic-embed-text│
│ Mindcraft Bots       │────────────→│  (4070 Super)    │
│   (Node.js v20)      │  :11434     │                  │
│                      │             └──────────────────┘
│ Ollama 3B Fallback   │
│   (1660 Super)       │
└──────────────────────┘
```

## Quick Start

### 1. Main PC (runs LLM inference)

```bash
chmod +x setup-main-pc-ollama.sh
./setup-main-pc-ollama.sh
```

This exposes Ollama to LAN and pulls `llama3.1:8b` + `nomic-embed-text`.

### 2. Spare PC (runs MC server + bots)

```bash
# Configure
cp .env.example .env
nano .env  # Set MAIN_PC_IP, optionally TAILSCALE_AUTHKEY

# Install everything
chmod +x setup-spare-pc.sh
./setup-spare-pc.sh
```

### 3. Start Mindcraft

```bash
cd ~/minecraft-agents/mindcraft
node main.js --profiles profiles/marcus.json
```

## Friend Access

**Tailscale (recommended):** Set `TAILSCALE_AUTHKEY` in `.env`. Friends install Tailscale, join your tailnet, connect to `100.x.y.z:25565`.

**playit.gg (fallback):** Set `ENABLE_PLAYIT=true` in `.env`. Gives a public `*.joinmc.link` address.

## Files

| File | Purpose |
|------|---------|
| `setup-spare-pc.sh` | One-shot Ubuntu 22.04 installer |
| `setup-main-pc-ollama.sh` | Expose Ollama to LAN on main PC |
| `docker-compose.yml` | Paper MC server config |
| `.env.example` | Configuration template |
