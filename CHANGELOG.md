# Changelog

## 2.8.0
- Officers can add, rename, and delete Haven ranks on Lead
- Map each Haven rank to a guild roster rank; Import guild ranks
- Rank ladder syncs over guild addon messages
- Promote posts to guild chat + Discord queue; Week shows guild rank
- `/pact ranks` and `/pact ranks import`

## 2.7.1
- Forever-safe buttons: UIPanelButtonTemplate (fixes dead dropdowns/filters)
- Picker no longer uses nested ScrollFrame; channel-link webhook rejected with help

## 2.7.0
- Discord bridge: queue guild chat, crafts, trades, claims, digests for companion
- `companion/haven-bridge.mjs` posts webhooks (Forever addons cannot HTTP)
- `/pact bridge`, `/pact bridge test`, `/pact flush`; Welcome toggles + webhook field
- Richer guild announces for Forever’s built-in guild↔Discord link
- Toast when Request/List used with no item selected

## 2.6.1
- Fix Forever dead buttons (empty normal textures broke hit-testing)
- Raise card/action button frame levels; dismiss picker overlay on frame hide

## 2.6.0
- Guild sync status + Resync (Welcome / Lead / `/pact sync`)
- Optional notes on craft and trade posts
- Trade delivery: Meet / Mail / COD
- Stale badges + officer purge (`Lead` or `/pact purge`)
- Specialty crafter hints; `/pact digest`; What's New on upgrade
- Packaging script `scripts/package-haven.sh`

## 2.5.0
- Claim toast banner + optional sound/toast toggles
- Craft/Trade sort (Newest / Mine first / A–Z) + relative timestamps
- Say button re-announces your open posts to guild
- Atlas search + specialty filter; class-colored names on boards
- Welcome quick jumps; default-tab picker; richer week export

## 2.4.0
- Item icons + item-link tooltips on craft/trade cards
- Confirm prompts for cancel / reset week
- Atlas specialty picker (Enchanting, Alchemy, roles, …)
- Keybinds: Toggle Haven, Craft, Trade, Week (Key Bindings menu)
- Empty-board “Show Open” recovery

## 2.3.0
- Gold spade crest as logo + minimap button
- Shift-click item links into Craft/Trade (Other…)
- Claim alerts via addon messages + auto open the board
- Board search filter; class-colored roster names
- Draggable minimap button; export week standings to guild (`/pact export`)
- SYNCREQ pushes open crafts/trades to newcomers

## 2.2.0
- Whisper from craft/trade cards; claim auto-whispers the requester
- Online markers in roster pickers; searchable as before
- Real progress bars on Week; recent activity feed
- Settings: guild announce + minimap (Welcome); /pact announce
- CurseForge packaging polish (LICENSE, README feature table)

## 2.1.0
- Searchable pickers (filter long guild rosters); Esc / click-outside to close
- Craft & Trade filters: Open / Active / Mine / All
- Mats ready toggles with one click
- Lead: grant bonus points via roster + points pickers
- Welcome at-a-glance counts; boards sort open-first

## 2.0.0
- Renamed addon to **Haven** (folder `Haven/`, SavedVariables `HavenDB`)
- Primary slash command is **/pact** (alias `/haven`)
- Dropdown pickers for alts, crafts, mats, trade items/prices, officer verify
- Streamlined black/gold UI; shorter copy
- Migrates data from ThePactDB / older names

## 1.4.2
- Craft/Trade boards sync over guild addon messages
- Cancel buttons on open crafts and trades

## 1.4.1
- Custom black/gold chrome; Lead officer notes
- Alt EnsureSelf fix for verified alts

## 1.4.0
- Lead tab, alt verification, profile sync

## 1.3.0
- Polished Forever UI shell

## 1.2.2
- BackdropTemplate UI (fixes blank window on Forever)

## 1.2.1
- Forever Interface 16001 + Forever/Camelot TOC

## 1.2.0
- Renamed to The Pact

## 1.0.0
- Initial desk
