# architecture.md -- minecraft-agents

## Overview

Port the Phase 1 embodied agent system into Minecraft using Mindcraft as the bot framework. Two-machine deployment: spare PC runs the MC server and Mindcraft bots, main PC runs Ollama for LLM inference over LAN. A planned emotional sidecar will inject Phase 1 psychological states into Mindcraft's prompt system.

---

## Two-Machine Architecture (Config B)

```
Spare PC (Ubuntu 22.04)                    LAN                Main PC (Linux)
┌─────────────────────────────┐                          ┌──────────────────────┐
│                             │                          │                      │
│  Paper MC Server (Docker)   │                          │  Ollama              │
│    itzg/minecraft-server    │                          │    llama3.1:8b       │
│    MC 1.21.4, 4GB RAM       │                          │    nomic-embed-text  │
│    port 25565               │                          │    4070 Super 12GB   │
│                             │                          │    OLLAMA_HOST=0.0.0.0│
│  Mindcraft (Node.js v20)    │   HTTP POST :11434       │    port 11434        │
│    Bot instances ───────────│──────────────────────────→│                      │
│    profiles/*.json          │                          └──────────────────────┘
│    settings.js              │
│                             │         Fallback (main PC off)
│  Ollama 3B Fallback         │         ┌──────────────────────┐
│    llama3.2:3b (1660 Super) │←────────│ fallback-local.json  │
│    nomic-embed-text         │         └──────────────────────┘
│                             │
│  Emotional Sidecar (P2-2)   │
│    Python process (planned) │
│    PsychologicalState/agent │
│    MC events → emotions     │
│    Injects into prompts     │
│                             │
└─────────────────────────────┘
         │
         │ Tailscale (100.x.y.z:25565)
         │ or playit.gg (*.joinmc.link)
         ▼
    Friends connect
```

---

## LLM Routing

Mindcraft profiles specify the Ollama endpoint directly:

```json
{
  "model": {
    "api": "ollama",
    "model": "llama3.1:8b",
    "url": "http://192.168.x.x:11434"
  }
}
```

**Primary path:** Spare PC → LAN HTTP → Main PC Ollama (8B model, 12GB VRAM)
**Fallback path:** Spare PC → localhost Ollama (3B model, 6GB VRAM on 1660 Super)

The setup script checks main PC reachability and configures profiles accordingly.

---

## Mindcraft Integration

### How Mindcraft Works

Mindcraft is a Node.js application that:
1. Connects bots to MC server via Mineflayer
2. Sends game state + conversation to an LLM
3. Parses LLM responses into Mineflayer actions
4. Manages skills, memory, and multi-agent coordination

### Our Layer on Top

We add:
- **Persona profiles** — custom system prompts derived from Phase 1 persona templates
- **Emotional state injection** — `{{emotional_state}}` placeholder in prompts, filled by sidecar
- **Profile generator** — `generate_profiles.py` converts YAML personas to Mindcraft JSON

### Profile Structure

```json
{
  "name": "Marcus",
  "model": { "api": "ollama", "model": "llama3.1:8b", "url": "..." },
  "embedding": { "api": "ollama", "model": "nomic-embed-text", "url": "..." },
  "conversing": "<persona prompt with {{emotional_state}} injection point>",
  "modes": { "self_preservation": true, "self_defense": true, ... }
}
```

---

## Sensory Adapter (Planned — P2-2)

Maps Minecraft events to the same embodied description format used in Phase 1.

| Minecraft Event | Embodied Description |
|-----------------|---------------------|
| Damage (attack) | Impact force on body, pain intensity, direction of source |
| Fall | Vertical deceleration force, impact magnitude |
| Swim / water | Buoyancy force, drag, reduced movement speed |
| Burn / lava | Temperature spike, damage rate |
| Block break | Resistance force, material hardness feedback |
| Weather (rain) | Moisture on body, reduced visibility, ambient sound |
| Nearby entities | Spatial awareness -- distance, direction, entity type |
| Chat messages | Heard speech from direction of speaker |
| Hunger | Stomach discomfort, weakness, urgency to find food |
| Night/darkness | Reduced visibility, increased alertness, vulnerability |

---

## Emotional Sidecar (Planned — P2-2)

A Python process running alongside Mindcraft that:

1. **Listens** to Mindcraft events via its Socket.io web UI
2. **Maintains** `PsychologicalState` per agent (from `embodied-world/agents/emotions.py`)
3. **Translates** MC events → emotional updates using PAD model
4. **Injects** updated emotional descriptions into Mindcraft's prompt system

```
Mindcraft Events → Sensory Adapter → PsychologicalState → describe_inner_state() → {{emotional_state}}
```

This reuses the Phase 1 emotional system directly:
- PAD dimensional model (Pleasure-Arousal-Dominance)
- Maslow-inspired needs (safety, belonging, esteem, etc.)
- Big Five personality traits influence emotional responses
- Conscience/moral reasoning from Thomistic framework

---

## Sound Propagation in Minecraft

Minecraft has block types with known material properties. Sound propagation from `../embodied-world/` applies here:

- Block materials have approximate STC (Sound Transmission Class) ratings
- Stone vs wood vs glass vs air -- different attenuation
- Ray casting through blocks to compute per-agent hearing buffers
- Produces descriptions like "muffled mining sounds through stone, 20 blocks north"

---

## Multi-Agent Coordination

- Multiple AI villagers operate simultaneously via Mindcraft's multi-profile system
- One Ollama instance, different personas per bot
- Bots communicate via in-game chat (`chat_bot_messages: true` in settings)
- Role specialization from persona templates: engineer, merchant, builder, farmer
- Player issues natural language commands in chat

---

## Friend Access

### Tailscale (Primary)
- Zero port forwarding, WireGuard-encrypted P2P mesh
- Friends install Tailscale, join tailnet, connect to `100.x.y.z:25565`
- Free tier: up to 100 devices

### playit.gg (Fallback)
- Docker container alongside MC server
- Provides public `*.joinmc.link` address
- No client-side install needed
- Free tier: 4 tunnels

---

## MC Server Configuration

Paper server via `itzg/minecraft-server` Docker image:

| Setting | Value | Rationale |
|---------|-------|-----------|
| MC Version | 1.21.4 | Stable Paper build, Mindcraft-compatible |
| Server Type | Paper | Performance optimizations for modded play |
| RAM | 4 GB | Sufficient for 10-20 players + bots |
| View Distance | 10 | Balanced for i7-4790 |
| Simulation Distance | 8 | Reduced CPU load |
| Online Mode | FALSE | Bots connect without MS auth |
| RCON | Enabled | Remote admin commands |

---

## Key Adaptations from Phase 1

| Phase 1 Component | Minecraft Adaptation |
|-------------------|---------------------|
| Custom physics engine | Replaced by Minecraft's built-in physics |
| Sensory translation layer | Sensory adapter maps MC events to same output format |
| Spatial grid world state | Minecraft's block world (effectively a voxel grid) |
| CLI interface | Minecraft client (you play alongside agents) |
| Agent manager | Mindcraft handles bot management; we add persona/emotional layer |
| Ollama client | Mindcraft's built-in Ollama provider, pointed at main PC |
| PersonaTemplate | `generate_profiles.py` converts YAML → Mindcraft JSON |

---

## File Structure

```
minecraft-agents/
├── CLAUDE.md                # Project scope, status, hardware
├── architecture.md          # This file
├── CREDITS.md               # Attribution and licenses
├── pyproject.toml           # Python deps (profile generator, future sidecar)
├── generate_profiles.py     # YAML persona → Mindcraft JSON converter
├── settings.js              # Mindcraft settings (pre-configured)
├── profiles/                # Mindcraft bot profiles
│   ├── marcus.json          # Roman engineer
│   ├── chen_wei.json        # Song Dynasty merchant
│   ├── james.json           # Victorian industrialist
│   ├── imhotep.json         # Egyptian scribe
│   ├── tezca.json           # Aztec engineer
│   └── fallback-local.json  # 3B fallback (no main PC needed)
├── setup/                   # Deployment scripts
│   ├── README.md            # Setup guide
│   ├── setup-spare-pc.sh    # One-shot Ubuntu 22.04 installer
│   ├── setup-main-pc-ollama.sh  # Expose Ollama to LAN
│   ├── docker-compose.yml   # Paper MC server + optional playit.gg
│   └── .env.example         # Configuration template
├── sensory_adapter.py       # (Planned) MC events → embodied descriptions
├── emotional_sidecar.py     # (Planned) Runtime emotional state manager
└── logs/                    # (Planned) Interaction logs → ../meta-agent/
```

---

## Cross-References

- Agent system source: `../embodied-world/`
- Persona templates: `../embodied-world/agents/persona_templates/`
- Emotional model: `../embodied-world/agents/emotions.py`
- Meta-agent consumer: `../meta-agent/`
- Sound propagation: `../embodied-world/` acoustics module
- MCAP format: `../shared/mcap/`
- Mindcraft: github.com/kolbytn/mindcraft
- Mineflayer: github.com/PrismarineJS/mineflayer
- MC server image: github.com/itzg/docker-minecraft-server
