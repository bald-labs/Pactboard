# Pactboard Discord bridge

WoW Forever addons **cannot** call Discord directly. Pactboard queues guild chat, crafts, and trades into `Pactboard.lua` SavedVariables. This companion reads that file and posts to a Discord webhook.

## Setup

1. In Discord: **Server settings → Integrations → Webhooks → New Webhook** (pick a `#guild-chat` or `#pactboard` channel) → Copy URL.
2. Copy config:
   ```bash
   cp config.example.json config.json
   ```
3. Edit `config.json`:
   - `webhookUrl` — paste the webhook
   - `wowDir` — your Forever install (folder that contains `WTF`)
4. Run while you play:
   ```bash
   node pactboard-bridge.mjs
   ```
5. In game: `/pact bridge test` then `/reload` — you should see a test embed in Discord.

You can also set the webhook in-game (officers): `/pact bridge <webhook-url>`. The companion prefers `config.json`, then the in-game value.

Legacy `Haven.lua` / `HavenDB` files are still accepted if you have not logged in since the rename.

## What gets posted

| Source | Toggle (Welcome / `/pact bridge`) |
| --- | --- |
| Guild chat | mirror guild |
| Craft posts / claims | mirror craft |
| Trade posts / claims | mirror trade |
| Digests | mirror digest |

**Already using Forever’s built-in guild↔Discord link?** Craft/trade lines that hit guild chat already appear there. Use this companion for a **dedicated** Pactboard channel, richer embeds, or if personal Discord linking isn’t what you want for readers.
