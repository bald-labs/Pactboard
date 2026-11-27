# Guildhaven

Functional World of Warcraft **guild desk** addon for CurseForge / WowUp / manual install.

**Welcome · Atlas · Craft · Trade · This Week** — contribution ranks, Discord invite, officer promotes.

Web preview (sample data): see [`web/`](web/).

## Install (players)

### CurseForge / WowUp
1. Create/publish the project on CurseForge (officers — see below).
2. Install **Guildhaven** with the CurseForge app or WowUp.
3. `/reload` or restart the client.
4. Type `/guildhaven` or `/gh`.

### Manual zip
1. Copy the `Guildhaven/` folder into:
   - Retail: `World of Warcraft/_retail_/Interface/AddOns/`
   - Classic Era: `World of Warcraft/_classic_era_/Interface/AddOns/`
   - (Same pattern for Cata / MoP clients.)
2. Folder must be named exactly `Guildhaven` and contain `Guildhaven.toc`.
3. Enable it on the character select AddOns screen if needed.

## What it does

| Tab | Purpose |
| --- | --- |
| **Welcome** | Guild guide + Discord (opens first by default) |
| **Atlas** | Mains / alts so credit sticks to the person |
| **Craft** | Request / claim / complete crafts → contribution |
| **Trade** | BoE / mat listings → contribution (Free to guild pays more) |
| **This Week** | Standings, lifetime rank progress, officer **Promote** |

Leader rule: **more activity and contribution = rank up.**

Discord button copies `https://discord.gg/NftGBw9r`.

## Commands

| Command | Action |
| --- | --- |
| `/guildhaven` `/gh` `/haven` | Open desk |
| `/gh welcome\|atlas\|craft\|trade\|week` | Jump to tab |
| `/gh discord` | Copy Discord invite |
| `/gh bonus Name 5 [reason]` | Officer contribution bonus |
| `/gh promote Name` | Officer: apply earned rank |
| `/gh resetweek` | Officer: clear weekly board (lifetime kept) |

## Officer setup

1. Edit `Guildhaven/GuildProfile.lua` — guild name, policies, rank thresholds, Discord, welcome pages.
2. Align `blizzardIndex` values with your real guild ranks (or leave nil).
3. Redistribute via CurseForge update or zip.

## Publish to CurseForge (maintainers)

1. Create an addon project on [CurseForge](https://www.curseforge.com/) (WoW).
2. Set `## X-Curse-Project-ID:` in `Guildhaven/Guildhaven.toc` to your project id.
3. Add repo secret `CF_API_KEY` (CurseForge API token).
4. Tag a release, e.g. `git tag 1.1.0 && git push origin 1.1.0`  
   — GitHub Action **Package Addon** runs BigWigs packager (`-d Guildhaven`) and uploads.

Manual package without CI:

```bash
# zip the folder players drop into AddOns
cd Guildhaven/.. && zip -r Guildhaven-1.1.0.zip Guildhaven -x '*.DS_Store'
```

Upload that zip on the CurseForge project’s Files page.

## Version

**1.1.0** — see [CHANGELOG.md](CHANGELOG.md).
