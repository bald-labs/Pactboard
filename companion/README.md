# Pactboard Discord bridge

**Guild members only install the Pactboard addon.** They never run this bridge.

One always-on bridge machine for the guild handles Discord verify + `!pact invite`. When someone asks for an alt invite, the bridge writes `InviteDrop.lua` into Forever’s `Interface/AddOns/Pactboard/` folder. In-game Pactboard picks that up and puts **Atlas → Invite** on everyone’s board (via guild sync).

## Members

1. Install Pactboard
2. Verify: `/pact` → Verify → paste in Discord `#get-verified`
3. Alt invite: Discord `!pact invite AltName` → guildmates use **Atlas → Invite**

## Bridge host (one machine — you)

1. Discord bot with **Manage Roles**, **View Channel**, **Read Message History**, **Send Messages**, **Message Content Intent**
2. `cp config.example.json config.json`
3. Set at least:

```json
"wowDir": "C:\\Program Files (x86)\\World of Warcraft\\_forever_"
```

(or `"addonDir": "C:\\...\\_forever_\\Interface\\AddOns\\Pactboard"`)

Without this path, Discord invites **cannot** reach Atlas.

4. Fill `botToken`, `guildId`, `verifyChannelId`, `memberRoleId`, `verifySecret` (must match in-game)
5. `node pactboard-bridge.mjs` — leave it running

On startup the bridge prints the AddOns path(s) it will write. You should see:

```
InviteDrop.lua → C:\...\Interface\AddOns\Pactboard
```

After `!pact invite`, open Atlas (or `/pact invites`). If the drop file is new and disk-read isn’t live, `/reload` once on the bridge host seeds the whole guild.

## Commands

```
!pact Name CODE          Discord verify
!pact invite AltName     alt guild invite (also !invite AltName)
```
