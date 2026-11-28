# CurseForge / WowUp listing

Logo asset for the store thumbnail: `docs/curseforge-logo.png`  
Transparent logo: `docs/logo.png`

Paste the short / long descriptions below into the CurseForge project page. Interface version: **16001** (WoW Forever).

---

## Short description

```
Guild desk for WoW Forever — alts, crafts, trades, groups, layers, ranks, Discord. Type /pact
```

---

## Long description (Markdown / HTML-friendly)

```markdown
# Pactboard

In-game guild HQ for **WoW Forever** (`Interface: 16001`). Built for Mercenary Pact — black and gold, made for Forever.

Type **`/pact`** (also `/pactboard`).

## What you get

| Tab | Purpose |
|---|---|
| **Home** | Board glance, checklist, **Needs you** attention |
| **Atlas** | Main/alt links, specialties, tenure, alt invites |
| **Craft** | Enchant / craft queue — claim, release, pin |
| **Trade** | BoE / mats board — Mail / Meet / COD |
| **Group** | LFM/LFG with Tank/Heal/DPS caps |
| **Layer** | Guild layer hop — Ask / Host Invite / auto-leave |
| **Recruit** | Zone-themed recruitment lines ready to paste |
| **Ranks** | Weekly contribution ladder |
| **Prefs** | Minimap, alerts, Discord companion doctor |
| **Lead** | Officers: ranks, tenure, policies, inbox |

## Install (WowUp Forever — recommended)

1. WowUp → **Install from URL** → `https://github.com/bald-labs/Pactboard`
2. Choose the **Forever** flavor (`Interface: 16001`)
3. Fully **restart** the Forever client after first install
4. In game: `/pact version` should match the latest [GitHub release](https://github.com/bald-labs/Pactboard/releases)

## Manual zip

1. Download `Pactboard-<ver>-forever.zip` from [Releases](https://github.com/bald-labs/Pactboard/releases)
2. Extract to:

```
World of Warcraft\_forever_\Interface\AddOns\Pactboard
```

3. Restart the client (not only `/reload` on first install)

## Discord companion (optional)

Forever addons cannot call Discord APIs. The optional Node companion posts verify / invite / board mirrors via webhook. See `companion/README.md` in the repo.

## Not for

Retail · Cataclysm Classic · Era flavors that are not Interface **16001**.

## Support

Guild Discord (invite configured in Lead / `PactboardProfile.lua`).  
Issues: [GitHub](https://github.com/bald-labs/Pactboard/issues)
```

---

## Categories

- Guild
- Auction & Economy (craft/trade boards)
- Chat & Communication (optional — recruit pastes / Discord)

## Forever install checklist (for reviewers)

- [ ] Folder name is exactly `Pactboard`
- [ ] TOC `## Interface: 16001`
- [ ] `/pact` opens the desk
- [ ] Minimap button is circular with attention badge
- [ ] Atlas shows guild roster pages
- [ ] First install requires full client restart

## CurseForge project setup

1. Create a project for **WoW Forever** (or Custom / Unsupported if Forever isn’t listed). Interface: **16001**.
2. Upload `docs/curseforge-logo.png` as the project logo / thumbnail.
3. Put the numeric project ID into every TOC:

```
## X-Curse-Project-ID: <id>
```

4. Add repository secret `CF_API_KEY` if you wire a packager workflow later.
5. Upload `dist/Pactboard-<ver>.zip` (or the `-forever.zip`) from `./scripts/package-pactboard.sh`.

## WowUp Forever notes

Releases include:

- `Pactboard-<ver>-forever.zip`
- `release.json` (flavor map for WowUp Forever)

Install from URL: `https://github.com/bald-labs/Pactboard`
