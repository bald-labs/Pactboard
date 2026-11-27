# CurseForge listing notes

## Project setup

1. Create a CurseForge project for **WoW Forever** (or “Custom / Unsupported” if Forever isn’t a listed flavor). Interface version: **16001**.
2. Put the numeric project ID into all TOC files:

```
## X-Curse-Project-ID: <id>
```

3. Add repository secret `CF_API_KEY` for the GitHub Actions packager (`.github/workflows/release.yml`).
4. Tag a release (`v3.5.0`) or run `./scripts/package-pactboard.sh` and upload `dist/Pactboard-3.5.0.zip` manually.

## Suggested short description

> Guild desk for Mercenary Pact on WoW Forever — alts, crafts, trades, weekly ranks, and officer tools. Type /pact.

## Suggested long description

Pactboard is an in-game HQ for Mercenary Pact on **WoW Forever**.

- **Atlas** — verified main/alt links, specialties, online status
- **Craft / Trade** — guild boards with claim, pin, and stale cleanup
- **Week** — contribution ladder and digests
- **Lead** — officer ranks, policies, and purge tools
- Optional **Discord companion** for a dedicated webhook channel

Requires the Forever client (`Interface: 16001`). Not for retail or modern Classic Era.

## Categories

Guild · Auction & Economy · Roleplay (optional)

## Support

Guild Discord (invite set in Lead / `PactboardProfile.lua`).
