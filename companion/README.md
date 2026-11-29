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

1. Create a Discord bot, invite it with **Manage Roles**, **View Channel**, **Read Message History**, **Send Messages**
2. In Developer Portal → **Bot** → Privileged Gateway Intents → turn **Message Content Intent** **ON** (required or the bot cannot read `!pact …`)
3. Put the bot’s role **above** Mercenary Pact + Pending Verify in Server Settings → Roles  
4. `cp config.example.json config.json` and set:

| Field | Value |
| --- | --- |
| `botToken` | Bot token |
| `guildId` | Server ID |
| `verifyChannelId` | `#get-verified` channel ID |
| `inviteChannelId` | Optional snowflake for `#mercenary-pactboard` (or leave blank — auto-resolved by name) |
| `inviteChannelNames` | Channel names to poll for invites (default: `mercenary-pactboard`, `get-verified`) |
| `invitePingRoleId` | Optional role to @ when someone needs a guild invite |
| `memberRoleId` | Mercenary Pact role ID |
| `pendingRoleId` | Pending Verify role ID |
| `verifySecret` | Same string as in-game (**Lead → Discord verify secret**). Default `MercPactVerify` |

5. Run and leave running (Node.js **22+** recommended so the bot shows Online):
   ```bash
   node pactboard-bridge.mjs
   ```
   You should see `verify bot: ON`, `token OK`, and `discord: ONLINE as …`.
   If it says `bot token FAILED`, reset the token in the Discord Developer Portal and update `config.json`.
   If it says **EMPTY message content**, Message Content Intent is still off — flip it on and restart.

Members only need the addon. They never install the companion.

### Member flow

1. `/pact verify` (or Settings → Verify Discord)
2. Paste the copied line in `#get-verified`
3. Done — no `/reload` needed for verify

---

## Alt guild invite (Discord-first)

When you're **on the alt** (not in guild yet), you can't use Pactboard on your main. Ask from Discord:

```
!pact invite YourAltName
```

Paste that in `#mercenary-pactboard` (or `#get-verified`). The bot replies and pings the guild. Online members with invite rights:

- In-game **Atlas → Invite**, or
- `/ginvite YourAltName`

With `wowDir` set (Forever folder path in `config.json`), the companion writes the request into SavedVariables so Atlas shows **Invite** after logout/login (or when the SV file is loaded).

**If Atlas stays empty:** your `wowDir` is blank. Either set it and restart the bridge, or anyone online can type `/pact invite AltName` to put the request on everyone's Atlas. `/ginvite` still works as a fallback.

Optional: from your **main** in-game, Atlas still has a Request form (queues Discord + guild chat).

---

## Optional: craft/trade webhook

`webhookUrl` + `wowDir` are only for posting craft/trade/guild lines from SavedVariables.  
Verify / `!pact invite` do **not** need them (invite board sync is nicer with `wowDir`).
