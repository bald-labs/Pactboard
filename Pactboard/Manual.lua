--[[ In-game manual pages for /pact manual. ]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Manual = {}

function TP.Manual.Pages()
  local officer = TP.IsOfficer and TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact())
  local pages = {
    {
      title = "Open Pactboard",
      body = "Type /pact. Tabs: Home - Atlas - Craft - Trade - Group - Layer - Recruit - Ranks - Prefs"
        .. (officer and " - Lead" or "")
        .. ". Keys 1-9 switch tabs (6 = Layer"
        .. (officer and ", 0 = Lead" or "")
        .. "). Minimap badge = needs you.",
    },
    {
      title = "First steps",
      body = "1) Atlas - link alts and set your craft specialty.\n2) Need an alt invited? Discord: !pact invite AltName - guild mates Invite from Atlas (or !pact cancel / !pact clear).\n3) Craft / Trade - post or claim jobs.\n4) Groups - LFM/LFG. Layer - swap layers.\n5) Join Discord from Welcome.\n6) /pact verify -> paste in Discord #get-verified -> Got role. Bot: !pact help",
    },
    {
      title = "Groups",
      body = "Groups tab (or /pact groups / /pact lfg): post LFM or LFG. LFM sets Tank/Heal/DPS caps - Join fills a slot, Leave frees it. Poster gets a toast + chat nudge to Invite +. Listings auto-close after 2 hours, or ~10 minutes after the poster goes offline.",
    },
    {
      title = "Layer swap",
      body = "Layer tab (or /pact layer / key 6). Forever hides layer IDs - swaps use party invites. Ask guild; hosts Invite. With Layer leave ON, auto Leave Party after a delay (8/15/20s - Delay button). Leave now / Stay while counting down. /pact layer cancel stops your ask.",
    },
    {
      title = "Recruit",
      body = "Recruit tab: one button per zone with a themed guild pitch. Paste fills the chat box - pick Say/Yell/General and press Enter. /pact recruit or Paste here uses your current zone.",
    },
    {
      title = "Ranks",
      body = "Life = contribution points from crafts/trades. Days = time tracked in the guild. Path: Recruit -> Sworn Blade (after Discord verify) -> Sellsword (~30d + life) -> Mercenary (~60d + life). Officers set the ladder on Lead. Check Ranks for your progress.",
    },
    {
      title = "Handy commands",
      body = "/pact - /pact layer - /pact doctor - /pact live - /pact verify - /pact verified - /pact roster [push] - /pact invites [clear] - /pact who Name - /pact find Specialty - /pact help - /pact version\nDiscord bot: !pact help | status | roster | who | invite | invites | cancel | clear",
    },
    {
      title = "Live guild pass",
      body = "Welcome shows a 3-step check: Groups Join or Invite+, Discord verify, Lead promote. /pact live lists progress; actions mark steps done. /pact live reset clears it.",
    },
    {
      title = "Updates (WowUp Forever)",
      body = "1) WowUp -> Install from URL -> https://github.com/bald-labs/Pactboard\n2) Flavor: Forever (Interface 16001).\n3) Update when WowUp shows a new release; fully restart the client (not only /reload) after a first install.\n4) Check /pact version matches GitHub latest.\nManual zip: extract Pactboard-*-forever.zip into Interface/AddOns (folder must be named Pactboard).",
    },
    {
      title = "Craft / Trade claims",
      body = "Claim stays on the Craft or Trade tab. Open filter shows open posts plus your claimed work (YOURS). Claimed filter = only yours in progress. Done confirms and awards life points (toast). Release puts a stuck claim back to Open.",
    },
  }
  if officer then
    table.insert(pages, {
      title = "Officers / Lead",
      body = "Lead -> Needs attention is the officer inbox (new members, Discord-to-Sworn, promote-ready). Tenure section lists members with Set / 30d / 60d. Atlas cards also have Tenure. Lead access names lock who sees Lead. Keep companion/pactboard-bridge.mjs running; Settings shows heartbeat + secret fingerprint.",
    })
    table.insert(pages, {
      title = "Officer commands",
      body = "/pact ready - /pact doctor - /pact sworn Name - /pact discordmark Name - /pact verify Main Alt - /pact unlink Main Alt - /pact bonus Name 5 reason - /pact promote Name - /pact tenure Name [days]",
    })
  end
  return pages
end
