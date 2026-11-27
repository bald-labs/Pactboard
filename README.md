# Haven

Guild desk for **Mercenary Pact** on **WoW Forever** (`Interface: 16001`). Version **2.8.0**.

A focused in-game HQ: verified alts, craft queue, trade board, weekly contribution ranks, and officer tools — black and gold, built for Forever.

## Install

1. Remove any old `ThePact` folder from AddOns.
2. Copy `Haven/` into:

```
World of Warcraft\_forever_\Interface\AddOns\Haven
```

3. Restart → **`/pact`**

Saved data migrates from The Pact automatically.

## Features

| Tab | What it does |
| --- | --- |
| **Welcome** | Guild primer, live queue counts, recent activity, settings |
| **Atlas** | Verify alts (request → confirm on alt, or officer force-verify) |
| **Craft** | Post/claim/complete crafts from dropdowns; whisper; guild announce |
| **Trade** | List BoEs/mats with price presets; filters; whisper |
| **Week** | Progress bars, ladder, standings, recent contribution feed |
| **Lead** | Officers/leader: policies, weights, **rank editor** (add/rename/delete + guild map), bonuses, alt verify |

## Quality of life

- Roster / craft / trade **dropdowns** (searchable) — no typed-name typos
- **Whisper** from craft/trade cards; claim auto-whispers the requester
- Optional **guild chat announce** when posting (`/pact announce`)
- Filters: Open · Active · Mine · All
- Minimap button (toggle on Welcome)
- Shift-click item links into Craft/Trade
- Claim alerts when someone takes your post
- `/pact export` posts week standings to guild
- Keybinds for Toggle / Craft / Trade / Week
- Atlas specialty tags
- Claim toast + board sort + Say re-announce
- Guild Resync + last-sync status
- Post notes; trade Meet/Mail/COD; stale purge
- Specialty crafter hints; `/pact digest`; What's New
- Live sync over guild addon messages

## Discord

Forever addons cannot call Discord directly. Haven queues events; the **companion** posts them:

1. Create a Discord channel webhook
2. `cp companion/config.example.json companion/config.json` — set `webhookUrl` + `wowDir`
3. `node companion/haven-bridge.mjs` while you play
4. `/pact bridge test` then `/reload`

Craft/trade lines also go to **guild chat** (if announce is on). If Forever already links guild↔Discord, those lines show in Discord with no companion — use the companion for a dedicated Haven channel or when personal Discord linking isn’t wanted.

## Slash

```
/pact
/pact welcome|atlas|craft|trade|week|lead|discord|settings
/pact announce
/pact bridge [test|webhook-url]
/pact flush
/pact sync
/pact digest
/pact purge
/pact bonus Name 5
/pact promote Name
/pact verify Main Alt
/pact help
```

Alias: `/haven`

## CurseForge / packaging

- Folder name must be `Haven`
- TOC: `Haven.toc` (+ Forever/Camelot variants)
- SavedVariables: `HavenDB`
- License: All Rights Reserved (see `LICENSE`)
- Set `X-Curse-Project-ID` in the TOC when the Curse project exists
- Build a Curse-ready zip: `./scripts/package-haven.sh` → `dist/Haven-<ver>.zip`

## Officers

Edit live settings in **Lead**, or ship defaults in `HavenProfile.lua` (common crafts, prices, ranks, Discord invite).
