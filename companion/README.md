# Pactboard Discord bridge

WoW Forever addons **cannot** call Discord directly. Pactboard queues events into `Pactboard.lua` SavedVariables. This companion reads that file and:

1. Posts guild / craft / trade lines to a **webhook**
2. Optionally runs **character verify** with a Discord **bot** (assign Mercenary Pact, remove Pending Verify)

## Setup (webhook)

1. Discord → **Server settings → Integrations → Webhooks → New Webhook** → Copy URL
2. `cp config.example.json config.json`
3. Set `webhookUrl` + `wowDir` (Forever folder that contains `WTF`)
4. `node pactboard-bridge.mjs`
5. In game: `/pact bridge test` then `/reload`

## Character verify (bot)

Players click **Verify Discord** in Pactboard (Settings / Welcome). That creates a one-time code. They paste `!pact CODE` in your verify channel. The companion bot then:

- Adds the **Mercenary Pact** role (`memberRoleId`)
- Removes the **Pending Verify** role (`pendingRoleId`)

### Discord bot setup

1. https://discord.com/developers/applications → New Application → Bot → Reset Token → copy into `botToken`
2. OAuth2 → URL Generator → scopes: `bot` · permissions: **Manage Roles**, **Read Messages**, **Send Messages**, **Read Message History**
3. Invite the bot to your server
4. Enable **Server Members Intent** is not required for role PUT by user id from a message author
5. Put the bot’s role **above** Mercenary Pact and Pending Verify in the role list
6. Fill `config.json`:

| Field | What |
| --- | --- |
| `guildId` | Server ID (Discord → Settings → Advanced → Developer Mode → right-click server → Copy ID) |
| `verifyChannelId` | `#verify` channel ID |
| `memberRoleId` | Mercenary Pact role ID |
| `pendingRoleId` | Pending Verify role ID (optional but recommended) |

### Player flow

1. In game: **Settings → Verify Discord** (or `/pact verify-discord`)
2. `/reload` (flushes the queue to disk for the companion)
3. In Discord verify channel: `!pact ABC123`
4. Bot replies and flips roles

## What gets posted

| Source | Toggle |
| --- | --- |
| Guild chat | mirror guild |
| Craft / trade | mirror craft / trade |
| Digests / alerts | mirror digest / alerts |
| Verify starts | always when bridge enabled |

Legacy `Haven.lua` / `HavenDB` files are still accepted.
