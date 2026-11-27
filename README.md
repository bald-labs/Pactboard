# The Pact

World of Warcraft **Forever** guild desk for **Mercenary Pact**.

**Welcome · Atlas · Craft · Trade · This Week** — contribution ranks, Discord, officer promotes.

Built for Forever (`Interface: 16001`). Classic Era TOCs will show as incompatible.

## Install (WoW Forever)

1. Copy the `ThePact` folder into:
   ```
   World of Warcraft\_forever_\Interface\AddOns\ThePact
   ```
   Battle.net → WoW Forever → Show in Explorer if you need the path.
2. Inside that folder you must see `ThePact.toc` (and `ThePact_Forever.toc`).
3. On the character select screen, open **AddOns** and make sure **The Pact** is enabled (not red/out of date).
4. Log in → type `/thepact` or `/pact`.

If it still says incompatible, confirm the TOC has `## Interface: 16001` and you installed under `_forever_`, not `_classic_era_` or `_retail_`.

## Commands

| Command | Action |
| --- | --- |
| `/thepact` `/pact` `/tp` | Open desk |
| `/tp welcome\|atlas\|craft\|trade\|week` | Jump to tab |
| `/tp discord` | Copy Discord invite |
| `/tp bonus Name 5 [reason]` | Officer contribution bonus |
| `/tp promote Name` | Officer: apply earned rank |
| `/tp resetweek` | Officer: clear weekly board |

## Officer setup

Edit `ThePact/ThePactProfile.lua` — guild name, policies, ranks, Discord.

## CurseForge

Create project **The Pact**, set `X-Curse-Project-ID` in the TOC, add `CF_API_KEY`, tag a release (packager `-d ThePact`). Filter flavor **Forever**.

## Version

**1.2.1** — Forever interface 16001.
