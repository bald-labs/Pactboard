# Pactboard Discord bridge

**Guild members only install the Pactboard addon.** They do not run this bridge or set `wowDir`.

One always-on bridge for the guild handles Discord verify + `!pact invite`. Forever’s guild↔Discord sync carries invite lines into the game; Pactboard puts them on **Atlas → Invite** for everyone online.

## Members (install addon only)

1. Install Pactboard (WowUp / zip)
2. Discord verify: `/pact` → Verify → paste `!pact Name CODE` in `#get-verified`
3. Alt invite: on the alt (or phone) paste `!pact invite AltName` in Discord → guildmates open **Atlas → Invite**

## Officers / host (one machine)

1. Create a Discord bot with **Manage Roles**, **View Channel**, **Read Message History**, **Send Messages**
2. Enable **Message Content Intent**
3. `cp config.example.json config.json` and fill:

| Field | Purpose |
|---|---|
| `botToken` | Bot token |
| `guildId` | Discord server id |
| `verifyChannelId` | `#get-verified` channel id |
| `memberRoleId` | Role granted on verify |
| `pendingRoleId` | Optional role removed on verify |
| `verifySecret` | Must match in-game Lead / `PactboardProfile` |
| `inviteChannelId` | Optional; auto-finds `#mercenary-pactboard` / `#get-verified` by name |
| `webhookUrl` | Channel Forever syncs with guild chat (plain `[Pactboard] Need guild invite…` lines) |
| `wowDir` | Optional — craft/trade queue + heartbeat only; **not required for invites** |

4. `node pactboard-bridge.mjs` (keep running)

### Forever sync tip

Point `webhookUrl` at the Discord channel your Forever client mirrors into **guild Discord chat**. Invites post as plain text so the game receives them; every Pactboard user then sees **Atlas → Invite**.

## Commands

```
!pact Name CODE          Discord verify
!pact invite AltName     alt guild invite (also !invite AltName)
```
