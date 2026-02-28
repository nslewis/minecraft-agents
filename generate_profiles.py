#!/usr/bin/env python3
"""Generate Mindcraft JSON profiles from embodied-world persona YAML templates.

Reads persona templates from ../embodied-world/agents/persona_templates/
and writes Mindcraft-compatible JSON profiles to ./profiles/

Usage:
    uv run generate_profiles.py
    uv run generate_profiles.py --ollama-url http://192.168.1.100:11434
    uv run generate_profiles.py --persona roman_engineer
"""

import argparse
import json
import sys
from pathlib import Path

import yaml


PERSONA_DIR = Path(__file__).parent / ".." / "embodied-world" / "agents" / "persona_templates"
PROFILES_DIR = Path(__file__).parent / "profiles"

# Map persona YAML filenames to Minecraft bot names
PERSONA_NAMES = {
    "roman_engineer": "Marcus",
    "song_dynasty_merchant": "ChenWei",
    "victorian_industrialist": "James",
    "egyptian_scribe": "Imhotep",
    "aztec_engineer": "Tezca",
}

# Persona-specific Mindcraft mode overrides
PERSONA_MODES = {
    "roman_engineer": {
        "self_preservation": True,
        "self_defense": True,
        "hunting": False,
        "item_collecting": True,
        "torch_placing": True,
        "idle_staring": False,
        "cheat": False,
    },
    "song_dynasty_merchant": {
        "self_preservation": True,
        "self_defense": False,
        "hunting": False,
        "item_collecting": True,
        "torch_placing": True,
        "idle_staring": False,
        "cheat": False,
    },
    "victorian_industrialist": {
        "self_preservation": True,
        "self_defense": True,
        "hunting": False,
        "item_collecting": True,
        "torch_placing": True,
        "idle_staring": False,
        "cheat": False,
    },
    "egyptian_scribe": {
        "self_preservation": True,
        "self_defense": False,
        "hunting": False,
        "item_collecting": True,
        "torch_placing": True,
        "idle_staring": False,
        "cheat": False,
    },
    "aztec_engineer": {
        "self_preservation": True,
        "self_defense": False,
        "hunting": False,
        "item_collecting": True,
        "torch_placing": True,
        "idle_staring": False,
        "cheat": False,
    },
}


def load_persona(yaml_path: Path) -> dict:
    """Load a persona YAML template."""
    with open(yaml_path) as f:
        return yaml.safe_load(f)


def persona_to_system_prompt(persona: dict) -> str:
    """Convert persona data to a Mindcraft-compatible system prompt.

    Mirrors PersonaTemplate.to_system_prompt() from embodied-world but adds
    the {{emotional_state}} injection point for the Phase 2 emotional sidecar.
    """
    name = persona["name"]
    role = persona["role"]
    era = persona["era"]
    cultural_context = persona.get("cultural_context", "").strip()
    knowledge = "\n".join(f"- {k}" for k in persona.get("knowledge_base", []))
    tendencies = "\n".join(f"- {t}" for t in persona.get("behavioral_tendencies", []))
    speech = persona.get("speech_style", "").strip()

    return (
        f"You are {name}, a {role} from {era}.\n\n"
        f"{cultural_context}\n\n"
        f"Your knowledge includes:\n{knowledge}\n\n"
        f"Your behavioral tendencies:\n{tendencies}\n\n"
        f"Speech style: {speech}\n\n"
        "You exist in a physical world. You have a body. You feel forces, hear sounds, "
        "see your surroundings, and sense your own physical state. Your decisions should "
        "reflect your cultural background and what your senses tell you about the world.\n\n"
        "{{emotional_state}}\n\n"
        "When you speak, speak in character. When you act, act as your persona would."
    )


def generate_profile(
    persona: dict,
    persona_key: str,
    ollama_url: str,
    model: str,
    embedding_model: str,
) -> dict:
    """Generate a Mindcraft profile from a persona template."""
    bot_name = PERSONA_NAMES.get(persona_key, persona["name"].split()[0])
    modes = PERSONA_MODES.get(persona_key, PERSONA_MODES["roman_engineer"])

    return {
        "name": bot_name,
        "model": {
            "api": "ollama",
            "model": model,
            "url": ollama_url,
        },
        "embedding": {
            "api": "ollama",
            "model": embedding_model,
            "url": ollama_url,
        },
        "conversing": persona_to_system_prompt(persona),
        "modes": modes,
    }


def main():
    parser = argparse.ArgumentParser(
        description="Generate Mindcraft profiles from persona templates"
    )
    parser.add_argument(
        "--ollama-url",
        default="http://<MAIN_PC_IP>:11434",
        help="Ollama API URL (default: http://<MAIN_PC_IP>:11434)",
    )
    parser.add_argument(
        "--model",
        default="llama3.1:8b",
        help="LLM model name (default: llama3.1:8b)",
    )
    parser.add_argument(
        "--embedding-model",
        default="nomic-embed-text",
        help="Embedding model name (default: nomic-embed-text)",
    )
    parser.add_argument(
        "--persona",
        help="Generate only this persona (e.g., roman_engineer). Default: all.",
    )
    parser.add_argument(
        "--persona-dir",
        type=Path,
        default=PERSONA_DIR,
        help=f"Path to persona YAML templates (default: {PERSONA_DIR})",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=PROFILES_DIR,
        help=f"Output directory for JSON profiles (default: {PROFILES_DIR})",
    )
    args = parser.parse_args()

    persona_dir = args.persona_dir.resolve()
    output_dir = args.output_dir.resolve()

    if not persona_dir.exists():
        print(f"Error: Persona directory not found: {persona_dir}", file=sys.stderr)
        print("Make sure embodied-world/agents/persona_templates/ exists.", file=sys.stderr)
        sys.exit(1)

    output_dir.mkdir(parents=True, exist_ok=True)

    yaml_files = sorted(persona_dir.glob("*.yaml"))
    if not yaml_files:
        print(f"Error: No YAML files found in {persona_dir}", file=sys.stderr)
        sys.exit(1)

    if args.persona:
        yaml_files = [f for f in yaml_files if f.stem == args.persona]
        if not yaml_files:
            print(f"Error: Persona '{args.persona}' not found.", file=sys.stderr)
            available = [f.stem for f in persona_dir.glob("*.yaml")]
            print(f"Available: {', '.join(available)}", file=sys.stderr)
            sys.exit(1)

    generated = []
    for yaml_path in yaml_files:
        persona_key = yaml_path.stem
        persona = load_persona(yaml_path)

        profile = generate_profile(
            persona=persona,
            persona_key=persona_key,
            ollama_url=args.ollama_url,
            model=args.model,
            embedding_model=args.embedding_model,
        )

        bot_name = profile["name"].lower()
        output_path = output_dir / f"{bot_name}.json"
        with open(output_path, "w") as f:
            json.dump(profile, f, indent=2, ensure_ascii=False)

        generated.append((persona_key, bot_name, output_path))
        print(f"  {persona_key} -> {output_path.name}")

    print(f"\nGenerated {len(generated)} profiles in {output_dir}/")
    if "<MAIN_PC_IP>" in args.ollama_url:
        print("\nNote: Profiles contain <MAIN_PC_IP> placeholder.")
        print("The setup script replaces this automatically, or run with --ollama-url.")


if __name__ == "__main__":
    main()
