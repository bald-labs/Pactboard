# Changelog

## 3.28.2
- Fix: `!pact roster` empty snapshot — more reliable export, clearer push+/reload steps, bridge materializes RosterDrop from SavedVariables

## 3.28.1
- Fix: bridge stops spamming `Posted 2 · queue 80` — drains quietly, drops stale entries, shrinks SavedVariables queue
- `/pact queue clear` in game, or `node pactboard-bridge.mjs --clear-queue` on the bridge host

## 3.28.0
- Discord: `!pact roster` / `!roster` and `!pact who Name` — pull the Forever guild roster into Discord
- Roster exports from the bridge host’s Pactboard (live `RosterDrop.lua`); includes specialty + alts when set on Atlas
- In game: `/pact roster push` forces a fresh export for the bot

## 3.27.1
- Fix verify Discord notice to include character name + code
- Companion heartbeat reports open Atlas invite count; Doctor shows it

## 3.27.0
- Discord bot: `!pact help`, `status`, `invites`, `cancel`, `clear` (+ better verify/invite replies)
- Duplicate alt invites rejected; Discord cancel writes InviteDone so Atlas stays clear
- Safer name validation; verify accepts space/hyphen name variants
- Companion unit tests for command parsing

## 3.26.6
- Fix: Cancel on Discord alt-invite cards actually sticks (InviteDrop no longer resurrects them)
- Anyone can Cancel; Atlas has Clear all; `/pact invites clear`
- Open invites auto-expire after 6h; bridge stops rewriting stale drop rows
- Safe InviteDrop disk poll so new Discord invites can appear without a full /reload

## 3.26.5
- Fix: opening Pactboard no longer freezes/crashes (Pull→Refresh re-entry + loadstring disk read removed)

## 3.26.4
- Bridge: Discord webhook rate-limit backoff (fixes 429 spam); slower queue flush; quieter InviteDrop

## 3.26.3
- Quieter bridge: hide registry miss noise; stop spam-writing InviteDrop every 2s

## 3.26.2
- Fix: PowerShell UTF-8 BOM in config.json no longer clears botToken (silent JSON parse failure)

## 3.26.1
- Bridge prints exact config.json path + which bot fields are missing

## 3.26.0
- Fix Atlas Discord invites: bridge only writes InviteDrop into real Forever AddOns path; auto-detect/save wowDir; `setup-wowdir.mjs` helper
- Companion ships inside the addon zip (`Interface/AddOns/Pactboard/companion`) so path discovery works
- Loud console + Discord warning when wowDir is missing (root cause of empty Atlas)

## 3.25.0
- Fix: Discord `!pact invite` writes `InviteDrop.lua` into Forever AddOns — Atlas populates for the guild (members still only install the addon)
- Bridge auto-finds Forever/`addonDir`; in-game pulls drop on login, Atlas open, and every few seconds
- `/pact invites` lists open Discord alt invites

## 3.24.1
- In-game alt-invite Discord queue uses the same Atlas board line format

## 3.24.0
- Members only need the addon: Discord `!pact invite` posts a plain `[Pactboard] Need guild invite…` line Forever syncs into game chat → Atlas for everyone
- No `wowDir` / companion setup for guildmates; bridge is guild infrastructure only
- Stronger Discord-bridge chat listeners + Atlas toast when an invite lands

## 3.23.2
- Fix: Discord `!pact invite` now seeds Atlas for the guild (broadcast on ingest + parse guild/Discord-bridge chat)
- Companion: clearer invite reply when `wowDir` is missing; webhook posts `[Pactboard] Need guild invite…` line
- Workaround: anyone online can `/pact invite AltName` to put it on everyone's Atlas

## 3.23.1
- Fix: minimap double gold ring — SpadeMini is spade-only; Forever tracking border is the single rim
- Welcome whisper / verify copy: `#get-verified` is labeled as Discord

## 3.23.0
- New black-and-gold spade logo (minimap, header, CurseForge thumbnail)
- CurseForge / WowUp listing pack: full description, Forever install notes, store assets in `docs/`

## 3.22.3
- Fix: Atlas/Layer empty crash (`addEmpty` called `addCard` before it existed — Lua local scope)
- Fix: off-center yellow frame — replace WHITE8X8 edgeFile with tooltip border
- Fix: circular minimap badge (no red square) + header/minimap SpadeMini icon

## 3.22.2
- Fix: circular minimap icon — new SpadeMini asset with transparent corners + LibDBIcon layout (no dark square)

## 3.22.1
- Fix: minimap button crash (`SetNormalTexture(nil)` on Forever) - circular button builds again

## 3.22.0
- Performance: stop full UI rebuilds on login/logout; cheaper presence diffs; soft GuildRoster on open
- Atlas: full roster again with 20-per-page pager (no folded empties); lighter cards
- Recruit: rewritten generic + zone lines; Prefs toggles equal width; circular minimap button

## 3.21.0
- Attention badge on minimap + Home "Needs you" card (claims, alts, layers, Lead)
- Layer leave safety: default 15s, Delay 8/15/20, Leave now / Stay
- Lead hotkey `0` for officers; Prefs nudge toggle for stale claims/posts

## 3.20.1
- Visibility polish: brighter muted text, status-colored card accents/badges, clearer active filters `[Open]`
- Shared page headers, empty states, wider desk, stronger active tab underline + toasts

## 3.20.0
- Dedicated **Layer** tab (Ask / Host Invite / quick prefs) - removed from Group
- Auto-leave party ~8s after accepting a layer invite (Prefs: Layer leave)
- `/pact layer` opens the tab; key **6**

## 3.19.0
- Guild layer swap: Ask guild / Host Invite on Group tab (Forever has no readable layer IDs - party invite is the swap)
- Prefs: Layer host + Layer chat; `/pact layer` / `cancel` / `host`

## 3.18.2
- Further cut login/logout lag: online-only roster diffs (no LastOnline scan), skip UI redraw on presence flips

## 3.18.1
- Fix hitching when guildmates log in/out: coalesce roster rebuilds, stop GuildRoster request loops, skip duplicate member ingest, light UI updates

## 3.18.0
- Go-live polish: clearer tabs (Home / Group / Ranks / Prefs), tooltips on hover
- Buttons fit Forever fonts (wider auto-size); shortened clipped labels across Lead/Prefs
- Empty states for Recruit / Ranks / Groups; frame widened; TOC notes ASCII-safe

## 3.17.0
- Fix duplicate roster names (`Bald Templar-` vs `Bald Templar`) via FoldName + member key merge
- Tenure list is current guild roster only (no unguilded / invite ghosts like Magus)
- Member lists paginate: Lead tenure, Week standings, roster pickers (Prev / Next)
- Welcome: checklist, rank path tips, jump buttons, week/life on the desk card

## 3.16.2
- Companion: auto-find `#mercenary-pactboard` (and `#get-verified`) by name for `!pact invite` — no need to hardcode `inviteChannelId`
- Fix UI crash: `attempt to index local 'w' (a number value)` when switching tabs (chrome `_secRuleI` counter)

## 3.16.1
- Companion: more reliable `!pact invite` / `!invite` handling, clearer logs, reply fallback

## 3.16.0
- Strip Forever-unfriendly Unicode (arrows, em dashes, middle dots) that showed as empty squares
- Card/chrome buttons auto-size to fit labels; roomier cards and frame
- Lead: "Add a ladder step" renamed to **Add a new rank** with plain-English help
- Section headers get a light gold rule; Discord-to-Sworn wording clarified

## 3.15.0
- Alt guild invites are **Discord-first**: `!pact invite AltName` in Discord (works while on the alt)
- Companion bot pings the guild; optional `inviteChannelId` / `invitePingRoleId`; writes Atlas board when `wowDir` is set
- In-game Atlas Request still works from main and mirrors to Discord

## 3.14.0
- Atlas: **Guild invite for alts** — request an invite for an alt not yet in guild; any member can Invite (`/pact invite AltName`)
- Open invite requests sync across the guild; Welcome/Atlas badges show the count

## 3.13.0
- Craft/Trade: Release returns a claim to Open; Done confirms and toasts Week life points
- Welcome: Got role finishes Discord verify without leaving the desk
- Groups: Join notifies the poster (toast + Invite+ nudge); joiner whisper updated
- Lead/Atlas: easier tenure — searchable member list with Set / 30d / 60d; Atlas Tenure picker
- Recruit tab: zone-themed guild pitches paste into chat (`/pact recruit`)

## 3.12.0
- Craft/Trade: claimed work stays on the board (Open includes yours; Claimed filter; YOURS badge); Claim keeps you on the tab
- Welcome decluttered: Board + live pass; checklist/guides live in Manual
- Settings companion doctor: secret mismatch and restart-bridge fix copy
- WowUp Forever / CurseForge install path clarified (README + CURSEFORGE.md + Manual)

## 3.11.0
- Live guild pass on Welcome (`/pact live`): Groups Join/Invite+, Discord verify, Lead promote
- Lead dismiss sticks across `/reload` with Undo (`/pact undo`)
- Week tab plain-English next-rank gates for members
- Atlas defaults to Online; folds empty offline cards when viewing All

## 3.10.1
- Lead Needs attention no longer lists the whole guild: newcomers only after real joins; promotes only when in-game rank is still behind
- Dismiss / Clear new on Lead cards; cap how many cards show (rest via `/pact ready`)

## 3.10.0
- Groups: Tank/Heal/DPS role caps, Join/Leave, Invite + for joiners; auto-close ~10m after poster goes offline
- Lead: Needs attention inbox (newcomers, Discord→Sworn, promote-ready)
- Settings: companion status (queue, heartbeat, secret fingerprint / mismatch)
- `/pact doctor` in-game smoke checklist; companion writes heartbeat into SavedVariables

## 3.9.3
- Fix Forever spaced names: "Bald Templar" no longer truncates to "Bald"
- Invite / Whisper / Discord verify use the full character name
- Companion `!pact` accepts spaced or hyphenated names (last token is the code)

## 3.9.2
- Lead ranks/tenure UI clarified: plain-English life vs days, labeled editors, clearer setup tools
- Week ladder shows life + day gates in readable form

## 3.9.1
- Fix Groups tab layout: stacked rows so role / need / post no longer overlap

## 3.9.0
- Fix: everyone showing online — last zone is not proof of presence (Classic/Forever)
- **Groups** tab: LFM/LFG for dungeons, quests, and open-world content
- Whisper / Invite from listings; guild + Discord mirror; `/pact groups` / `/pact lfg`

## 3.8.5
- Atlas cards cleaned up (YOU/ON/OFF badges, zone, less clutter)
- Compact cards on by default; Craft/Trade Post sections + clearer empty states
- Atlas Refresh button; Manual Updates page; Lead empty states quieter

## 3.8.4
- Cleaner UI: section hierarchy, tighter cards, less Welcome clutter
- Week ladder in one card; Craft/Trade filters + sort on one row
- Guide collapsed into a single How-it-works card

## 3.8.3
- Fix empty-square glyphs (arrows, checkmarks, status dots) — Forever fonts lack those Unicode chars
- Harden guild online detection: trust zone column + recent guild/party chat presence

## 3.8.2
- WowUp Forever packaging: ship `release.json` + `Pactboard-*-forever.zip` on every GitHub Release
- TOC marks GitHub repo for managers; clearer update path if a manual install was stuck

## 3.8.1
- `/pact manual` opens an in-game Manual panel (Welcome + Settings buttons too)
- Officers get a soft `/pact ready` reminder on login when people are waiting

## 3.8.0
- Atlas: guild rank in title; Pact rank / Discord / next-rank tip on hover; you pin to top
- Officers: alerts for new roster members and Discord links
- `/pact ready` — Discord→Sworn Blade and contribution promote queue

## 3.7.3
- Fix: Welcome only opens when **you** join the guild

## 3.7.2
- Atlas full guild roster · auto tenure tracking · officer threshold alerts

## 3.7.1
- ASCII First Steps checklist · scroll position preserved · Lead access allowlist

## 3.7.0
- Leadership ladder (Sworn Blade / Sellsword / Mercenary) · `/pact verified` · Discord→Sworn Blade promote

## 3.6.2
- `/pact verify` is Discord character verify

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
