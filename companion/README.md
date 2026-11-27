# Haven Discord bridge

WoW Forever addons **cannot** call Discord directly. Haven queues guild chat, crafts, and trades into `Haven.lua` SavedVariables. This companion reads that file and posts to a Discord webhook.

## Setup

1. In Discord: **Server settings → Integrations → Webhooks → New Webhook** (pick a `#guild-chat` or `#haven` channel) → Copy URL.
2. Copy config:
   ```bash
   cp config.example.json config.json
   ```
3. Edit `config.json`:
   - `webhookUrl` — paste the webhook
   - `wowDir` — your Forever install (folder that contains `WTF`)
4. Run while you play:
   ```bash
   node haven-bridge.mjs
   ```
5. In game: `/pact bridge test` then `/reload` — you should see a test embed in Discord.

You can also set the webhook in-game (officers): `/pact bridge <webhook-url>`. The companion prefers `config.json`, then the in-game value.

## What gets posted

| Source | Toggle (Welcome / `/pact bridge`) |
| --- | --- |
| Guild chat | mirror guild |
| Craft posts / claims | mirror craft |
| Trade posts / claims | mirror trade |
| Digests | mirror digest |

**Already using Forever’s built-in guild↔Discord link?** Craft/trade lines that hit guild chat already appear there. Use this companion for a **dedicated** Haven channel, richer embeds, or if personal Discord linking isn’t what you want for readers.

## Flush timing

WoW writes SavedVariables on **`/reload` or logout**. Play normally; the companion picks up the queue within a couple seconds of a reload. `/pact flush` shows how many events are waiting.

## Security

Keep `config.json` private — it holds your webhook URL. Do not commit it.
