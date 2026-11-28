# Changelog

## 3.7.2
- Atlas lists the **full guild roster** (online first); dedupes duplicate character cards (e.g. two Balds)
- Tenure tracks automatically from first roster sighting (shared across the guild); Lead override is optional only
- Officers get chat/toast alerts when members hit next-rank day or contribution thresholds

## 3.7.1
- First Steps checklist uses ASCII `[x]` / `[ ]` (Forever was blanking Unicode into boxes)
- UI keeps scroll position when roster/comm refreshes (no more jump-to-top while reading)
- Lead access allowlist on Lead (`Bald,Nist`) — Guild Leader always; empty = all game officers
- `/pact manual` + `MANUAL.md` member/officer guide

## 3.7.0
- Rank ladder defaults: Hireling → **Sworn Blade** (Discord) → **Sellsword** (~30 days) → **Mercenary** (~60 days); higher ranks are officer-appointed
- `/pact verified` (or Settings → Got role) marks Discord link in-game so officers can promote
- Lead: **Discord → Sworn Blade** queue + `/pact sworn Name`; Apply ladder / Apply tenure buttons
- Import guild ranks auto-stamps tenure/discord rules by rank name

## 3.6.2
- `/pact verify` is Discord character verify; `/pact verify Main Alt` remains officer alt verify

## 3.6.1
- Discord verify is guild-wide: shared secret codes (`!pact Name CODE`); one always-on companion bot; no per-player wowDir
- Lead: Discord verify secret field (must match companion config)

## 3.6.0
- Discord character verify: in-addon button → `!pact CODE` in Discord; companion bot adds Mercenary Pact role, removes Pending Verify
- Guild tenure tracking (first seen + officer-set days) and offline duration on Atlas/Week
- Rank ladder supports optional `minDays` tenure gates (Lead: life | days columns) — leave 0 until you decide timing

## 3.5.1
- Fix dropdowns: click outside (or Esc) closes the picker
- Officers can unlink alts and clear officer notes (Atlas cards + Lead + `/pact unlink`)
- Alt can Decline a pending link; public note Clear button

## 3.5.0 — CurseForge release candidate
- **Guild sync overhaul**: staggered + rate-limited SYNCREQ replies (no more full-guild stampede)
- **Atlas sync**: specialties, notes, and alts broadcast as `PERSON` — newcomers see the roster after Resync
- Long craft/trade item links truncate to plain names on the wire (keeps peers in sync under the 240-byte limit)
- Week reset now syncs guild-wide; export standings are staggered to avoid chat mute
- Online roster cache (from 3.4.1) + safer PlayerKey for Forever name APIs
- Officer verify detaches alts from other mains; claim can't self-claim crafts
- `/pact version` diagnostics · Discord “joined” checklist · Atlas/Settings keybinds
- Localization stub (`Loc.lua`) · LICENSE/CHANGELOG/README shipped inside the zip
- Classic specialties: First Aid / Cooking / Fishing (dropped Jewelcrafting)

## 3.4.1
- Fix online detection: cache guild roster on `GUILD_ROSTER_UPDATE` (Forever/Classic async)
- Safe online map lookups (no `false or …` Lua pitfall)
- Atlas header shows online count · `/pact who online` lists online members

## 3.4.0
- New Settings tab — Discord webhook, mirrors, and toggles moved off Welcome
- Fix: leftover Lead/Atlas labels no longer bleed across tabs
- Fix: Specialty/Roster text no longer clipped on the left

## 3.3.0
- `/pact who` / `/pact find` · keys 1–7 · Trade Free filter · live First Steps · copy standings · bump stale

## 3.2.0
- Your Desk · tab counts · pinned/stale filters · claim toast · Week online dots

## 3.1.0
- Pin crafts & trades · Atlas online filter · live search · Mercenary Pact rank names

## 3.0.0
- Renamed to Pactboard · migrates HavenDB · companion reads Pactboard.lua
