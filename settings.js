// Mindcraft settings for Minecraft Agents (Phase 2)
// Configured for two-machine setup: spare PC (MC + bots) + main PC (Ollama)

export default {
    // Minecraft server connection
    "host": "127.0.0.1",
    "port": 25565,
    "auth": "offline",  // ONLINE_MODE=FALSE on server; use "microsoft" for online servers

    // Profiles to load — each is a separate bot
    // Start with one, add more as needed
    "profiles": [
        "./profiles/marcus.json"
    ],

    // Base behavior profile
    "base_profile": "survival",

    // Bot communication
    "chat_bot_messages": true,      // Bots hear each other's chat
    "only_chat_with": [],           // Empty = chat with everyone

    // LLM settings
    "max_commands": 15,             // Max actions per response
    "verbose_commands": true,       // Log actions to console
    "narrate_behavior": true,       // Bots narrate what they're doing

    // World interaction
    "allow_insecure_coding": false, // Don't let bots write arbitrary code
    "code_timeout_mins": 10,        // Timeout for code execution

    // Web UI
    "show_bot_views": false         // Set true to see bot POV in browser
}
