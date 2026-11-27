# The Pact

World of Warcraft guild desk addon for **Mercenary Pact** — distinct from CurseForge’s “Guild Haven.”

**Welcome · Atlas · Craft · Trade · This Week** — contribution ranks, Discord invite, officer promotes.

Web preview: [`web/`](web/).

## Install

### Manual
1. Copy the `ThePact/` folder into `Interface/AddOns/`.
2. Folder must be named exactly `ThePact` and contain `ThePact.toc`.
3. `/reload` → type `/thepact` or `/pact`.

### CurseForge / WowUp
1. Create the CurseForge project as **The Pact**.
2. Set `## X-Curse-Project-ID:` in `ThePact/ThePact.toc`.
3. Add repo secret `CF_API_KEY`, then tag a release (packager uses `-d ThePact`).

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

Edit `ThePact/ThePactProfile.lua` — guild name stays **Mercenary Pact**, policies, ranks, Discord (`https://discord.gg/NftGBw9r`).

## Version

**1.2.0** — see [CHANGELOG.md](CHANGELOG.md).
