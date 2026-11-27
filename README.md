# Guildhaven

Premier private guild addon for World of Warcraft: **Atlas**, **Craft**, **Trade**, **Welcome**, and **This Week** — with **contribution-based rank-ups**.

Discord can keep voice and scheduling. Haven is the in-game guild desk.

A browser preview of the desk lives in [`web/`](web/) (`npm run dev` there). Discord invite: https://discord.gg/NftGBw9r

## Leader rule

**More activity and contribution = rank up.**

Lifetime scoreboard points (and lifetime totals) come from:

| Action | Default points |
| --- | --- |
| Craft fulfilled | +3 |
| Free-to-guild trade completed | +2 |
| Priced trade completed | +1 |
| Officer bonus (`/gh bonus`) | custom |

Cross a lifetime threshold → unlock the next Haven rank → officers promote from the **This Week** tab (or `/gh promote Name`).

## Install

1. Copy this folder into `World of Warcraft/_retail_/Interface/AddOns/Guildhaven/`  
   (or your Classic client’s `Interface/AddOns/Guildhaven/`).
2. Restart the client (or `/reload`).
3. Type `/guildhaven` or `/gh`.

The folder name must be `Guildhaven` (matching `Guildhaven.toc`).

## First officer setup

Edit `GuildProfile.lua` before distributing:

- `guildName`, `tagline`, welcome pages
- `discordInvite` — your `https://discord.gg/...` link (powers the Discord button)
- `craftPolicy` / `tradePolicy`
- `weekWeights` — point values
- `ranks` — ladder names, `minLifetime` thresholds, optional `blizzardIndex` mapping to your real guild ranks

Redistribute the zip whenever you change the profile so everyone stays aligned.

### Example rank ladder (defaults)

| Rank | Lifetime |
| --- | --- |
| Recruit | 0 |
| Member | 25 |
| Regular | 75 |
| Veteran | 150 |
| Elite | 300 |
| Core | 500 |

Tune numbers to how hard your guild plays. Map `blizzardIndex` to **your** roster ranks (safe cap via `promoteMaxBlizzardIndex`).

## Member commands

| Command | What it does |
| --- | --- |
| `/guildhaven` / `/gh` | Open the desk |
| `/gh atlas\|craft\|trade\|welcome\|week` | Jump to a tab |
| `/gh discord` | Copy / show the guild Discord invite |
| `/haven` | Alias (from profile) |

## Officer commands

| Command | What it does |
| --- | --- |
| `/gh bonus Name 5 [reason]` | Grant contribution |
| `/gh promote Name` | Mark promoted / apply mapped in-game rank |
| `/gh resetweek` | Clear weekly board (lifetime kept) |

## Tabs

1. **Atlas** — mains/alts so credit sticks to the person  
2. **Craft** — request / claim / complete (completion awards points)  
3. **Trade** — list / claim / complete BoEs & mats  
4. **Welcome** — your guild’s first-hour guide  
5. **This Week** — standings, personal progress bar, promotion queue  

## Privacy / distribution

Designed as a **private guild addon** (zip or private CurseForge project), not a public one-size marketplace product. No external server; guild addon messages sync contribution snapshots.

## Version

1.0.0
