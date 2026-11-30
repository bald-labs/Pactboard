# Pactboard Discord bridge

**Guild members only install the Pactboard addon.**

The bridge is guild infrastructure (one PC). It must know where Forever lives so `!pact invite` can write `InviteDrop.lua` into the real AddOns folder. Without that path, Discord invites never appear on Atlas.

## Bridge host — do this once

### Option A (recommended)

1. Install Pactboard into Forever (`Interface\AddOns\Pactboard`)
2. Open a terminal **in the game folder**:

```bat
cd /d "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\Pactboard\companion"
copy config.example.json config.json
notepad config.json
node setup-wowdir.mjs
node pactboard-bridge.mjs
```

`setup-wowdir.mjs` finds Forever and saves `wowDir`. Startup must print:

```
Atlas InviteDrop target(s) [Forever AddOns]:
  C:\...\Interface\AddOns\Pactboard
```

If you see `Atlas sync OFF`, wowDir is still wrong.

### Option B (repo / Desktop copy)

If you run the bridge from a Desktop/repo checkout, set `wowDir` manually in `config.json`:

```json
"wowDir": "C:\\Program Files (x86)\\World of Warcraft\\_forever_"
```

That folder must contain `Interface\AddOns\Pactboard\Pactboard.toc`.

Or:

```bat
node setup-wowdir.mjs "C:\Program Files (x86)\World of Warcraft\_forever_"
```

## Bot commands

| Command | What it does |
|---|---|
| `!pact help` | Command list |
| `!pact status` | Bridge / Atlas sync health |
| `!pact roster` / `!roster` | Guild roster from Forever (online; `all` for everyone) |
| `!pact who Name` / `!who Name` | Character lookup (rank, class, specialty, alts) |
| `!pact CharacterName CODE` | Discord verify (from `/pact verify` in game) |
| `!pact invite CharacterName` | Queue a guild invite on Atlas (also `!invite Name`) |
| `!pact invites` | List open invite requests |
| `!pact cancel CharacterName` | Dismiss an open invite (`!pact done Name` works too) |
| `!pact clear` | Dismiss every open invite |

Roster data comes from the **bridge host’s in-game guild list** (Pactboard exports `RosterDrop.lua`). No Guildlume-style second character signup.

Open invites auto-expire after **6 hours**. Duplicate invites for the same alt are rejected with a pointer to the existing card.

## Config fields

| Field | Required | Purpose |
|---|---|---|
| `wowDir` | **Yes for Atlas invites** | Forever root (`_forever_`) |
| `botToken` / `guildId` / `verifyChannelId` / `memberRoleId` | Yes for Discord | Bot verify + invites |
| `verifySecret` | Yes | Must match in-game Lead secret |
| `webhookUrl` | Optional | Extra Discord posts |
| `addonDir` | Optional | Full path to `...\Interface\AddOns\Pactboard` |

## Members

1. Install Pactboard  
2. `!pact invite AltName` in Discord  
3. Open **Atlas → Invite**

## Test

```bat
node bot-commands.test.mjs
node pactboard-bridge.mjs
```

Then in Discord: `!pact help` and `!pact invite Testname`  
Bridge log should show `InviteDrop.lua → ...\AddOns\Pactboard`  
In game: `/pact invites` or open Atlas ( `/reload` once if needed on the bridge host ).
