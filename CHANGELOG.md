# Changelog

## 3.4.1
- Fix online detection: cache guild roster on `GUILD_ROSTER_UPDATE` (Forever/Classic async)
- Safe online map lookups (no `false or …` Lua pitfall)
- Atlas header shows online count · `/pact who online` lists online members

## 3.4.0
- New **Settings** tab: Discord bridge, webhook, mirrors, preferences
- Welcome cleaned up (desk + checklist only)
- Fix tab bleed: chrome hide now works on Forever userdata frames
- Fix clipped Specialty/Roster labels (content inset)

## 3.3.0
- `/pact who Name` and `/pact find Specialty` for fast member lookup
- Keyboard `1`–`6` switches tabs while the board is open
- Trade **Free** filter, FREE badge, Free-first sort
- Welcome First Steps tracks real progress (alts, contribution)
- Week: **Copy** standings to clipboard · officer **Bump stale** re-announces

## 3.2.0
- Welcome **Your Desk** (my posts / claims / stale shortcuts) + officer digest button
- Tab labels show open Craft/Trade counts and pending Atlas confirms
- Minimap tooltip shows live board glance
- Craft/Trade filters: Pinned + Stale
- Compact cards, remember last tab, optional jump-to-board on claim (off by default)
- Week standings: online dots + Whisper

## 3.1.0
- Pin / unpin crafts and trades (poster or officer); pinned sync over guild messages
- Atlas online/offline indicators, Online/Offline filter, Whisper from roster cards
- Live board search as you type
- Default contribution ranks: Hireling → Bound → Blade → Veteran → Elite → Pactsworn
- Lead: **Pact names** applies thematic names without wiping thresholds

## 3.0.0
- Renamed addon to **Pactboard** (folder `Pactboard/`, SavedVariables `PactboardDB`)
- Migrates `HavenDB` and older DBs on load
- Slash: `/pact` · `/pactboard` · legacy `/haven`
- Companion `companion/pactboard-bridge.mjs` reads `Pactboard.lua` (still accepts `Haven.lua`)
- Comm prefix `Pact1` (still accepts `Haven1` / ThePact prefixes)

## 2.8.0
- Officers can add, rename, and delete ranks on Lead
- Map each rank to a guild roster rank; Import guild ranks
- Rank ladder syncs over guild addon messages
- Promote posts to guild chat + Discord queue; Week shows guild rank
- `/pact ranks` and `/pact ranks import`

## 2.7.1
- Forever-safe buttons: UIPanelButtonTemplate (fixes dead dropdowns/filters)
- Picker no longer uses nested ScrollFrame; channel-link webhook rejected with help

## 2.7.0
- Discord bridge: queue guild chat, crafts, trades, claims, digests for companion
- Companion posts webhooks (Forever addons cannot HTTP)
- `/pact bridge`, `/pact bridge test`, `/pact flush`; Welcome toggles + webhook field
- Richer guild announces for Forever’s built-in guild↔Discord link
- Toast when Request/List used with no item selected

## 2.6.1
- Forever click hit-testing on board / filter / picker buttons

## 2.6.0
- Resync + last-sync status on Welcome
- Optional notes on craft/trade posts
- Trade delivery: Mail / Meet / COD
- Stale badges + officer purge on Lead
- Specialty crafter hints · `/pact digest`

## 2.5.0
- Claim toast + board sort + Say re-announce
- Atlas search and specialty filter

## 2.4.x
- Packaging script; keybinds; crest / minimap
- Earlier Haven branding generations
