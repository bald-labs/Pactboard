# Pactboard Discord bridge

## Character verify (works for every guild member)

One officer (or a small always-on PC/VPS) runs the companion **bot**.  
Every member with Pactboard can verify — **no `wowDir` required** for verify.

### How it works

1. Member clicks **Verify Discord** in Pactboard
2. Addon copies `!pact CharacterName CODE` (code from a shared guild secret)
3. Member pastes that in Discord `#get-verified`
4. Bot adds **Mercenary Pact**, removes **Pending Verify**

### Officer setup (once)

1. Create a Discord bot, invite it, put its role **above** Mercenary Pact + Pending Verify  
2. `cp config.example.json config.json` and set:

| Field | Value |
| --- | --- |
| `botToken` | Bot token |
| `guildId` | Server ID |
| `verifyChannelId` | `#get-verified` channel ID |
| `memberRoleId` | Mercenary Pact role ID |
| `pendingRoleId` | Pending Verify role ID |
| `verifySecret` | Same string as in-game (**Lead → Discord verify secret**). Default `MercPactVerify` |

3. Run and leave running (Node.js **22+** recommended so the bot shows Online):
   ```bash
   node pactboard-bridge.mjs
   ```
   You should see `verify bot: ON`, `token OK`, and `discord: ONLINE as …`.
   If it says `bot token FAILED`, reset the token in the Discord Developer Portal and update `config.json`.

Members only need the addon. They never install the companion.

### Member flow

1. `/pact verify` (or Settings → Verify Discord)
2. Paste the copied line in `#get-verified`
3. Done — no `/reload` needed for verify

---

## Optional: craft/trade webhook

`webhookUrl` + `wowDir` are only for posting craft/trade/guild lines from SavedVariables.  
Verify does **not** need them.
