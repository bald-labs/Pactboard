# Pactboard

Guild desk for **Mercenary Pact** on **WoW Forever** (`Interface: 16001`). Version **3.4.1**.

A focused in-game HQ: verified alts, craft queue, trade board, weekly contribution ranks, and officer tools — black and gold, built for Forever.

## Install

1. Download or clone this repo.
2. Copy `Pactboard/` into:

```
World of Warcraft\_forever_\Interface\AddOns\Pactboard
```

3. Restart the client (or `/reload` if already loaded).
4. Type `/pact` (also `/pactboard` or legacy `/haven`).

## Features

- **Welcome** — guild intro + Discord bridge status
- **Atlas** — main/alt linking, online dots, officer verify
- **Craft** — request queue, claim, pin, specialty filters
- **Trade** — BoE / mats board with delivery notes and pins
- **Week** — contribution ladder and digests
- **Lead** — officer tools: ranks CRUD, Pact names, import guild ranks, pending alts, purge

## Discord bridge

Forever addons cannot call Discord directly. Pactboard queues events; the **companion** posts them:

1. Create a Discord webhook for your channel
2. `cp companion/config.example.json companion/config.json` and set `webhookUrl` + `wowDir`
3. `node companion/pactboard-bridge.mjs` while you play
4. In game: `/pact bridge test` then `/reload`

Craft/trade lines also go to **guild chat** (if announce is on). If Forever already links guild↔Discord, those lines show in Discord with no companion — use the companion for a dedicated Pactboard channel or when personal Discord linking isn’t wanted.

## Slash commands

Primary: `/pact`

```
/pact                  open board
/pact welcome|atlas|craft|trade|week|settings|lead|discord
/pact who Name · /pact find Specialty
/pact bonus Name 5
/pact promote Name
/pact verify Main Alt
/pact announce · /pact export [n|copy] · /pact copy · /pact digest · /pact bump · /pact sync · /pact purge
/pact bridge [test|webhook-url] · /pact flush
/pact ranks · /pact ranks import · /pact ranks names
```

With the board open, keys **1–7** switch tabs.

Aliases: `/pactboard`, `/haven`

## Packaging notes

- Folder name must be `Pactboard`
- TOC: `Pactboard.toc` (+ Forever/Camelot variants)
- SavedVariables: `PactboardDB` (migrates `HavenDB` / older names on load)
- Comm prefix: `Pact1` (still accepts `Haven1` / ThePact prefixes)
- Build a Curse-ready zip: `./scripts/package-pactboard.sh` → `dist/Pactboard-<ver>.zip`

## Profile

Edit live settings in **Lead**, or ship defaults in `PactboardProfile.lua` (common crafts, prices, ranks, Discord invite).
