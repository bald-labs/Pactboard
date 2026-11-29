# Pactboard

<p align="center">
  <img src="docs/logo.png" alt="Pactboard logo" width="160" />
</p>

Guild desk for **Mercenary Pact** on **WoW Forever** (`Interface: 16001`). Version **3.23.2**.

A focused in-game HQ: verified alts, craft queue, trade board, layer hops, weekly ranks, and officer tools — black and gold, built for Forever.

> **Client:** WoW Forever (and compatible Classic/1.12-style clients that load Interface `16001`). Not retail or modern Classic Era.

## Install

### WowUp (Forever) — recommended

1. WowUp → **Install from URL** → `https://github.com/bald-labs/Pactboard`
2. Choose the **Forever** flavor (`Interface: 16001`)
3. Fully **restart** the Forever client after the first install
4. In game: `/pact version` should match the latest [GitHub release](https://github.com/bald-labs/Pactboard/releases)

### Manual zip

1. Download `Pactboard-<version>-forever.zip` from [Releases](https://github.com/bald-labs/Pactboard/releases)
2. Extract so the folder is exactly:

```
World of Warcraft\_forever_\Interface\AddOns\Pactboard
```

3. Restart the client (not only `/reload` on first install)
4. Type `/pact` (also `/pactboard` or legacy `/haven`)

CurseForge store copy, categories, and reviewer checklist: **[`CURSEFORGE.md`](CURSEFORGE.md)**  
Store thumbnail: [`docs/curseforge-logo.png`](docs/curseforge-logo.png)

### From this repo

Copy the `Pactboard/` folder into `Interface\AddOns\` as above.

```bash
./scripts/package-pactboard.sh
# → dist/Pactboard-3.23.2.zip (+ -forever.zip) + release.json
```

## Features

| Tab | What it does |
|---|---|
| **Home** | Board glance, checklist, **Needs you** attention |
| **Atlas** | Main/alt linking, specialties, tenure, alt invites |
| **Craft** | Request queue — claim / release / pin |
| **Trade** | BoE / mats board — Mail / Meet / COD |
| **Group** | LFM/LFG with roles; Join pings Invite+ |
| **Layer** | Guild layer swap — Ask / Host Invite / auto-leave |
| **Recruit** | Zone-themed guild recruitment lines for chat paste |
| **Ranks** | Contribution ladder, digests, copy/export |
| **Prefs** | Minimap, alerts, stale days, Discord companion doctor |
| **Lead** | Officers: ranks, tenure, policies, pending alts, purge |

## Quick start for a new member

1. `/pact` → skim Home
2. **Atlas** → set specialty · link alts (confirm on the alt)
3. **Craft** / **Trade** → post or claim
4. Join Discord (button copies the invite)
5. Officers: **Prefs** → Discord companion doctor if using the bridge

## Discord bridge

Forever addons cannot call Discord directly. Pactboard queues events; the **companion** posts them:

1. Create a Discord webhook for your channel
2. `cp companion/config.example.json companion/config.json` and set `webhookUrl` + `wowDir`
3. `node companion/pactboard-bridge.mjs` while you play
4. In game: `/pact bridge test` then `/reload`

Craft/trade lines also go to **guild chat** (if announce is on). If Forever already links guild↔Discord, those lines show in Discord with no companion.

## Slash commands

Primary: `/pact`

```
/pact                  open board
/pact welcome|atlas|craft|trade|groups|layer|recruit|week|settings|lead
/pact who [online|Name] · /pact find Specialty
/pact bonus Name 5 · /pact promote Name · /pact verify Main Alt
/pact announce · /pact export [n|copy] · /pact copy · /pact digest · /pact bump
/pact sync · /pact purge · /pact version · /pact verify · /pact tenure Name [days]
/pact bridge [test|webhook-url] · /pact flush
/pact ranks · /pact ranks import · /pact ranks names
/pact layer [ask|cancel|host]
```

With the board open, keys **1-9** switch tabs (**0** = Lead for officers). Key Bindings: Toggle, Atlas, Craft, Trade, Ranks, Prefs.

Aliases: `/pactboard`, `/haven`

## Guild sync

Members running Pactboard share open crafts/trades, ranks, profile strings, and Atlas cards over the guild addon channel (`Pact1`). Use **Prefs → Resync** (or `/pact sync`) after a reload — “Last sync” updates when peer data arrives.

## Packaging

- Folder name must be `Pactboard`
- TOC: `Pactboard.toc` (+ Forever/Camelot variants)
- SavedVariables: `PactboardDB` (migrates `HavenDB` / older names on load)
- Comm prefix: `Pact1` (still accepts `Haven1` / ThePact prefixes)
- License: All Rights Reserved (see `LICENSE`) — official CurseForge / WowUp distribution authorized by maintainers
- Set `X-Curse-Project-ID` in the TOC once the CurseForge project exists, then tag a release

## Profile

Edit live settings in **Lead**, or ship defaults in `PactboardProfile.lua` (common crafts, prices, ranks, Discord invite).
