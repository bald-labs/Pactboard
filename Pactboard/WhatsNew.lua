--[[ Changelog blurbs shown once per client version. ]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.WhatsNew = {}

-- Newest first; only the current VERSION block is shown on upgrade.
TP.WhatsNew.NOTES = {
  ["3.28.2"] = {
    "Roster export for Discord fixed — /pact roster push then /reload",
  },
  ["3.28.1"] = {
    "Webhook queue drain no longer spam-logs Posted 2 / queue 80",
    "Old backlog auto-skips; /pact queue clear or bridge --clear-queue",
  },
  ["3.28.0"] = {
    "Discord: !pact roster / !pact who — guild roster from Forever",
    "No second signup — uses the bridge host guild list + Atlas specialties",
  },
  ["3.27.1"] = {
    "Verify webhook shows full !pact Name CODE line",
    "Doctor/companion show open Atlas invite count",
  },
  ["3.27.0"] = {
    "Discord bot: help, status, invites list, cancel/clear",
    "Invite cards cancel cleanly from Discord or Atlas",
  },
  ["3.26.6"] = {
    "Cancel/Clear all works on Discord invite cards (no more sticky ghosts)",
    "Stale invites expire; new !pact invite can land without stuck queue",
  },
  ["3.26.5"] = {
    "Fix freeze/crash when opening the addon",
  },
  ["3.26.0"] = {
    "Bridge must target Forever AddOns (setup-wowdir) so Discord invites hit Atlas",
  },
  ["3.25.0"] = {
    "Discord invites land on Atlas via InviteDrop (set wowDir on the bridge host once)",
  },
  ["3.24.1"] = {
    "In-game invite queue matches Discord Atlas board line",
  },
  ["3.24.0"] = {
    "Discord alt invites → Atlas with addon only (no wowDir)",
  },
  ["3.23.2"] = {
    "Discord alt invites show on Atlas (or /pact invite Name)",
  },
  ["3.23.1"] = {
    "Minimap ring fixed (no double border)",
    "Verify whisper says Discord #get-verified",
  },
  ["3.23.0"] = {
    "New spade logo + CurseForge / WowUp listing pack",
  },
  ["3.22.3"] = {
    "Atlas roster back (empty-card crash fixed)",
    "Frame border + minimap badge cleaned up",
  },
  ["3.22.2"] = {
    "Circular minimap icon fixed (no dark square)",
  },
  ["3.22.1"] = {
    "Fix minimap button crash on Forever",
  },
  ["3.22.0"] = {
    "Much less login/open lag; Atlas pages everyone; better recruit lines; round minimap",
  },
  ["3.21.0"] = {
    "Minimap attention badge + Home Needs you; safer Layer leave; Lead key 0",
  },
  ["3.20.1"] = {
    "Visibility polish - clearer filters, status badges, empties, and page headers",
  },
  ["3.20.0"] = {
    "New Layer tab - ask, host Invite, auto-leave after swap (key 6 / /pact layer)",
  },
  ["3.19.0"] = {
    "Guild layer swap on Group tab - Ask guild, hosts Invite (/pact layer)",
  },
  ["3.18.2"] = {
    "More login/logout lag fixes - presence updates stay light",
  },
  ["3.18.1"] = {
    "Fix: much less lag when people log in or out of the guild",
  },
  ["3.18.0"] = {
    "Go-live polish: Home/Group/Ranks/Prefs tabs, roomier buttons, clearer empty states",
  },
  ["3.17.0"] = {
    "Roster cleanup: no more Bald Templar- duplicates; tenure is guild-only",
    "Member lists paginate (Lead tenure, Week, pickers); Welcome desk has more info",
  },
  ["3.16.1"] = {
    "Companion: !pact invite / !invite more reliable - restart the bridge",
  },
  ["3.16.0"] = {
    "UI polish: no more empty-square glyphs; buttons size to their labels; clearer Lead rank editor",
  },
  ["3.15.0"] = {
    "Alt invites via Discord: !pact invite AltName (works while on the alt); Atlas still one-click Invite",
  },
  ["3.14.0"] = {
    "Atlas: request a guild invite for your alt - any member can click Invite (/pact invite Name)",
  },
  ["3.13.0"] = {
    "Release claimed crafts/trades; Done confirms + life toast; Welcome Got role; Groups Join pings Invite+",
    "Easier tenure (Lead Set/30d/60d + Atlas Tenure); Recruit tab with zone-themed guild chat pastes",
  },
  ["3.12.0"] = {
    "Claimed crafts/trades stay on Craft/Trade tabs (Open + Claimed filters, YOURS badge)",
    "Welcome cleaned up; Settings companion doctor with restart/mismatch fixes; WowUp Forever install notes",
  },
  ["3.11.0"] = {
    "Live guild pass on Welcome (/pact live) - Groups, Discord verify, Lead promote",
    "Dismiss sticks + Undo (/pact undo); Week plain-English gates; Atlas Online default",
  },
  ["3.10.1"] = {
    "Lead Needs attention trimmed - not the whole guild; Dismiss / Clear new",
  },
  ["3.10.0"] = {
    "Groups: Tank/Heal/DPS caps, Join/Leave, Invite +, auto-close when poster offline",
    "Lead Needs attention inbox + Settings companion status / secret fingerprint",
    "/pact doctor smoke checklist (name, verify, groups, ready)",
  },
  ["3.9.3"] = {
    "Forever names with spaces show in full (Bald Templar, not Bald)",
    "Invite / Whisper / Discord verify use your real toon name",
  },
  ["3.9.2"] = {
    "Lead ranks made clearer: Life pts vs Days in guild, labeled fields, plain setup buttons",
    "Week ladder shows contribution + tenure requirements in plain English",
  },
  ["3.9.1"] = {
    "Groups form layout fixed - no more overlapping role/need/post controls",
  },
  ["3.9.0"] = {
    "Groups tab: LFM/LFG for dungeons, quests, and open world (/pact groups)",
    "Fix: online status no longer treats last zone as proof everyone is online",
  },
  ["3.8.5"] = {
    "Atlas roster cards cleaned up - YOU/ON/OFF badges, zone when online",
    "Compact cards default on - clearer Craft/Trade empty boards - Atlas Refresh",
  },
  ["3.8.4"] = {
    "Cleaner desk: clearer sections, less clutter on Welcome",
    "Week ladder + filters tightened; Craft/Trade search and sort share a row",
  },
  ["3.8.3"] = {
    "Empty [] boxes fixed - Forever fonts lack arrows/checkmarks/dots; UI is ASCII now",
    "Online status: trust zone column + guild/party chat presence when roster lag marks people Offline",
  },
  ["3.8.2"] = {
    "WowUp Forever: release.json + -forever.zip so updates detect correctly",
    "If stuck on an old build: WowUp -> Install from URL -> github.com/bald-labs/Pactboard (or replace the zip and fully restart)",
  },
  ["3.8.1"] = {
    "/pact manual opens the in-addon Manual panel (Welcome + Settings buttons too)",
  },
  ["3.8.0"] = {
    "Atlas: guild rank in title - Pact rank / Discord / next-rank tip on hover",
    "You pin to top of Atlas - officers get new-roster + Discord-linked alerts",
    "/pact ready - Discord-to-Sworn Blade and contribution promotes in one list",
  },
  ["3.7.3"] = {
    "Fix: Welcome only opens when *you* join the guild - not when anyone else joins",
  },
  ["3.7.2"] = {
    "Atlas shows the full guild roster (not just addon cards) - duplicate names merged",
    "Tenure auto-tracks from first roster sighting - officers get alerts at rank thresholds",
  },
  ["3.7.1"] = {
    "Fix: First Steps uses [x]/ ] so Forever doesn't show empty boxes",
    "Fix: scrolling no longer jumps to the top when the guild roster refreshes",
    "Lead access allowlist (Lead -> Lead access names) - lock the Lead tab to people you choose",
    "/pact manual + MANUAL.md for members and officers",
  },
  ["3.7.0"] = {
    "Leadership ladder: Sworn Blade (Discord) -> Sellsword ~30d -> Mercenary ~60d; higher ranks officer-only",
    "/pact verified after Discord role - Lead: Discord -> Sworn Blade promote queue",
    "Lead: Apply ladder / Apply tenure (and Import guild ranks stamps the 30/60 day gates)",
  },
  ["3.6.2"] = {
    "/pact verify starts Discord character verify (still /pact verify Main Alt for officers)",
  },
  ["3.6.1"] = {
    "Discord verify works for every member - paste !pact Name CODE (no /reload / wowDir)",
    "One companion bot for the guild; shared verifySecret on Lead",
  },
  ["3.6.0"] = {
    "Discord Verify button - paste !pact CODE in Discord; companion bot assigns Mercenary Pact / clears Pending Verify",
    "Guild tenure + offline duration for officers - optional days-in-guild gates on ranks (Lead)",
  },
  ["3.5.1"] = {
    "Fix: click outside a dropdown to close it (and Esc)",
    "Officers: unlink alts - clear officer notes - Decline pending as alt",
  },
  ["3.5.0"] = {
    "Guild sync: Atlas specialties & notes share with the guild - quieter Resync",
    "Week reset syncs to everyone - /pact version - Discord checklist",
    "Safer Forever name/online handling - CurseForge release packaging",
  },
  ["3.4.1"] = {
    "Fix: guild online status (Atlas dots, Online filter, Week) - roster is cached on GUILD_ROSTER_UPDATE",
    "Atlas shows N/M online - /pact who online lists who's up",
  },
  ["3.4.0"] = {
    "New Settings tab - Discord webhook, mirrors, and toggles moved off Welcome",
    "Fix: leftover Lead/Atlas labels no longer bleed across tabs",
    "Fix: Specialty/Roster text no longer clipped on the left",
  },
  ["3.3.0"] = {
    "/pact who Name - /pact find Specialty - look up members fast",
    "Keys 1-7 switch tabs while Pactboard is open",
    "Trade Free filter + FREE badge - Free-first sort",
    "Live First Steps checklist - Copy standings - officer Bump stale",
  },
  ["3.2.0"] = {
    "Your Desk on Welcome - my posts, claims, stale shortcuts",
    "Tab counts (Craft/Trade/Atlas) - minimap tooltip with board glance",
    "Pinned + Stale filters - compact cards - remember last tab",
    "Claim alerts toast without yanking you into the board (optional jump)",
    "Week standings show online + Whisper",
  },
  ["3.1.0"] = {
    "Pin crafts & trades to the top (poster or officer) - syncs to the guild",
    "Atlas: online/offline dots + Online filter; Whisper from cards",
    "Live search as you type; Mercenary Pact rank names (Hireling -> Pactsworn)",
    "Lead: Pact names button applies thematic ladder names",
  },
  ["3.0.0"] = {
    "Renamed to Pactboard (folder Pactboard/, SavedVariables PactboardDB)",
    "Migrates HavenDB / older DBs automatically; slash /pact - /pactboard - /haven",
    "Companion reads Pactboard.lua; still accepts legacy Haven.lua",
  },
  ["2.8.0"] = {
    "Lead: add / rename / delete ranks; map to guild ranks; Import guild ranks",
    "Promote announces to guild + Discord queue; Week shows your guild rank",
  },
  ["2.7.1"] = {
    "Fix: dropdowns/filters use Forever-safe UIPanelButtonTemplate",
  },
  ["2.7.0"] = {
    "Discord bridge: guild chat + crafts + trades -> webhook via companion",
    "/pact bridge test - /pact flush - toggles on Welcome",
    "Richer guild announces for Forever's built-in Discord link",
  },
  ["2.6.1"] = {
    "Fix: Forever click hit-testing on board / filter / picker buttons",
  },
  ["2.6.0"] = {
    "Resync + last-sync status on Welcome",
    "Optional notes on craft/trade posts",
    "Trade delivery: Mail / Meet / COD",
    "Stale badges + officer purge on Lead",
    "Specialty crafter hints - /pact digest",
  },
  ["2.5.0"] = {
    "Claim toast + board sort + Say re-announce",
    "Atlas search and specialty filter",
  },
}

function TP.WhatsNew.LinesFor(version)
  return TP.WhatsNew.NOTES[version or TP.VERSION] or {}
end

function TP.WhatsNew.MaybeAnnounce()
  TP.EnsureDB()
  local s = TP.db.settings
  local seen = s.lastSeenVersion or ""
  if seen == TP.VERSION then
    return
  end
  local lines = TP.WhatsNew.LinesFor(TP.VERSION)
  if #lines == 0 then
    s.lastSeenVersion = TP.VERSION
    return
  end
  TP.After(2.5, function()
    TP.Print("|cffffd100Pactboard " .. TP.VERSION .. "|r - what's new:")
    for _, line in ipairs(lines) do
      TP.Print("  - " .. line)
    end
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast("Pactboard " .. TP.VERSION .. " - see chat for what's new", 5)
    end
    TP.EnsureDB()
    TP.db.settings.lastSeenVersion = TP.VERSION
  end)
end
