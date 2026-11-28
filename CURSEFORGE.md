# CurseForge / WowUp listing notes

## Forever players (recommended)

1. **WowUp** → **Install from URL** → `https://github.com/bald-labs/Pactboard`
2. Pick the **Forever** flavor (`Interface: 16001`).
3. After the first install, **fully restart** the Forever client (not only `/reload`).
4. In game: `/pact version` should match the latest GitHub release tag.

Releases ship `Pactboard-<ver>-forever.zip` plus `release.json` so WowUp Forever can map the flavor.

## Manual zip

1. Download `Pactboard-*-forever.zip` from [GitHub Releases](https://github.com/bald-labs/Pactboard/releases).
2. Extract so the folder is `Interface/AddOns/Pactboard/` (name must match).
3. Restart the client.

## CurseForge project setup (optional)

1. Create a CurseForge project for **WoW Forever** (or “Custom / Unsupported” if Forever isn’t listed). Interface version: **16001**.
2. Put the numeric project ID into all TOC files:

```
## X-Curse-Project-ID: <id>
```

3. Add repository secret `CF_API_KEY` for the GitHub Actions packager (`.github/workflows/release.yml`).
4. Tag a release or run `./scripts/package-pactboard.sh` and upload `dist/Pactboard-*.zip`.

## Suggested short description

> Guild desk for Mercenary Pact on WoW Forever — alts, crafts, trades, groups, weekly ranks, Discord verify. Type /pact.

## Suggested long description

Pactboard is an in-game HQ for Mercenary Pact on **WoW Forever**.

- **Atlas** — verified main/alt links, specialties, online filter
- **Craft / Trade** — guild boards with claim (stays on the tab), pin, and stale cleanup
- **Groups** — LFM/LFG with role caps
- **Week** — contribution ladder in plain English
- **Lead** — officer inbox, ranks, policies
- Optional **Discord companion** for verify + webhook mirrors

Requires the Forever client (`Interface: 16001`). Not for retail or modern Classic Era.

## Categories

Guild · Auction & Economy · Roleplay (optional)

## Support

Guild Discord (invite set in Lead / `PactboardProfile.lua`).
