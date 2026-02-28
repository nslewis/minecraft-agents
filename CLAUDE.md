# CLAUDE.md -- minecraft-agents

## Project Status

- **Status:** INFRASTRUCTURE READY (Config B deployed)
- **Phase:** 2 of 4
- **Priority:** HIGH -- first 3D integration, $0 cost
- **Tier:** 1 (fully local, no API needed)
- **Blocked by:** Phase 1 (embodied-world/) must be functional first
- **Framework:** [Mindcraft](https://github.com/kolbytn/mindcraft) (MIT License)

---

## What This Is

Port Phase 1 agents from `../embodied-world/` into Minecraft using Mindcraft as the bot framework. Two-machine setup:
- **Spare PC** (i7-4790, 1660 Super 6GB, 32GB RAM, Ubuntu 22.04): MC server + Mindcraft bots
- **Main PC** (Ryzen 9700X, 4070 Super 12GB, 32GB RAM, Linux): Ollama LLM inference over LAN

You play as a human alongside AI villagers who mine, build, trade, and specialize. The agents retain their embodied sensory system -- Minecraft events (damage, fall, swim, burn) are mapped to the same physics-grounded descriptions used in Phase 1.

---

## Hardware Requirements (Two-Machine Config B)

### Spare PC (MC Server + Bots)
| Resource | Requirement | Notes |
|----------|-------------|-------|
| CPU | i7-4790 or better | Paper MC server is CPU-heavy |
| GPU VRAM | ~3 GB | Ollama 3B fallback only (when main PC is off) |
| RAM | ~8-12 GB | MC server (4GB) + Node.js Mindcraft + Ollama |
| Disk | ~5 GB | MC world data, Mindcraft, Ollama models |

### Main PC (LLM Inference)
| Resource | Requirement | Notes |
|----------|-------------|-------|
| GPU VRAM | ~5-6 GB | Ollama llama3.1:8b q4_K_M |
| Network | LAN access | OLLAMA_HOST=0.0.0.0 on port 11434 |

---

## Setup Instructions

### Quick Start

```bash
# 1. Main PC — expose Ollama to LAN
cd setup/
./setup-main-pc-ollama.sh

# 2. Spare PC — full install
cp setup/.env.example setup/.env
nano setup/.env  # Set MAIN_PC_IP
./setup/setup-spare-pc.sh

# 3. Start bots
cd ~/minecraft-agents/mindcraft
node main.js --profiles profiles/marcus.json
```

See `setup/README.md` for detailed instructions.

### Profile Generator

Generate Mindcraft profiles from embodied-world persona templates:

```bash
uv run generate_profiles.py --ollama-url http://192.168.1.100:11434
```

---

## Concurrency Rules

- **Spare PC:** MC server + Mindcraft run concurrently (server is CPU, bots are I/O)
- **Main PC:** Ollama serves inference; cannot run alongside embodied-world LLM sim
- **Monitor with:** `nvidia-smi` on main PC
- **Fallback:** 3B model on spare PC's 1660 Super when main PC is off

---

## Key Tasks (Phase 2)

| Task | Description | Priority | Status |
|------|-------------|----------|--------|
| P2-0 | Infrastructure setup (Config B, Mindcraft, Docker) | HIGH | DONE |
| P2-1 | Validate Mindcraft + Ollama remote inference | HIGH | NEXT |
| P2-2 | Build MC event → embodied sensory description adapter | HIGH | — |
| P2-3 | Port Phase 1 persona and memory system into Mindcraft prompts | HIGH | — |
| P2-4 | Integrate Mindcraft skill library | HIGH | — |
| P2-5 | Build command interface -- player issues NL commands | NORMAL | — |
| P2-6 | Multi-agent coordination -- communication, labor division | NORMAL | — |
| P2-7 | Test railway construction task | NORMAL | — |
| P2-8 | Test village management -- autonomous resource gathering | NORMAL | — |
| P2-9 | Log all interactions for Phase 3 meta-agent analysis | NORMAL | — |

---

## File Structure

```
minecraft-agents/
├── CLAUDE.md              # This file
├── architecture.md        # Technical architecture
├── CREDITS.md             # Attribution and licenses
├── pyproject.toml         # Python deps (profile generator)
├── generate_profiles.py   # YAML persona → Mindcraft JSON converter
├── settings.js            # Mindcraft settings (pre-configured)
├── profiles/              # Mindcraft bot profiles
│   ├── marcus.json        # Roman engineer
│   ├── chen_wei.json      # Song Dynasty merchant
│   ├── james.json         # Victorian industrialist
│   ├── imhotep.json       # Egyptian scribe
│   ├── tezca.json         # Aztec engineer
│   └── fallback-local.json # 3B fallback (no main PC needed)
└── setup/                 # Deployment scripts
    ├── README.md           # Setup guide
    ├── setup-spare-pc.sh   # One-shot Ubuntu 22.04 installer
    ├── setup-main-pc-ollama.sh  # Expose Ollama to LAN
    ├── docker-compose.yml  # Paper MC server
    └── .env.example        # Configuration template
```

---

## For Claude Code Subagents

1. **Read `architecture.md` first.** It covers the two-machine setup, Mindcraft integration, LLM routing, and how Phase 1 components transfer.
2. The emotional sidecar (P2-2) is the critical new component -- it maps Minecraft events to embodied descriptions and injects emotional state into Mindcraft prompts.
3. Most agent logic (persona, memory, goals, communication) comes from `../embodied-world/`.
4. Mindcraft handles the Mineflayer bridge (Node.js). Our layer is the emotional/persona integration.
5. Profiles use `{{emotional_state}}` placeholder in the `conversing` field for runtime injection.

---

## Cross-References

- Phase 1 agent system: `../embodied-world/` (persona, memory, sensory layer)
- Logs feed into: `../meta-agent/` (Phase 3 self-improving meta-agent)
- Extended in: `../godot-3d-world/` (Phase 4, custom 3D world)
- Mindcraft: github.com/kolbytn/mindcraft (MIT License)
- Mineflayer: github.com/PrismarineJS/mineflayer
- MC server image: github.com/itzg/docker-minecraft-server
