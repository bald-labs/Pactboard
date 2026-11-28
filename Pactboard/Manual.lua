--[[ In-game manual pages for /pact manual. ]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Manual = {}

function TP.Manual.Pages()
  local officer = TP.IsOfficer and TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact())
  local pages = {
    {
      title = "Open Pactboard",
      body = "Type /pact. Tabs: Home - Atlas - Craft - Trade - Group - Recruit - Ranks - Prefs (- Lead for officers)"
        .. (officer and " - Lead" or "")
        .. ". Keys 1-9 switch tabs while the window is open.",
    },
    {
      title = "First steps",
      body = "1) Atlas - link alts and set your craft specialty.\n2) Need an alt invited? On the alt, Discord: !pact invite AltName - guild mates Invite from Atlas or /ginvite.\n3) Craft / Trade - post or claim jobs.\n4) Groups - LFM/LFG.\n5) Join Discord from Welcome.\n6) /pact verify -> paste in #get-verified -> Got role.",
    },
    {
      title = "Groups",
      body = "Groups tab (or /pact groups / /pact lfg): post LFM or LFG. LFM sets Tank/Heal/DPS caps - Join fills a slot, Leave frees it. Poster gets a toast + chat nudge to Invite +. Listings auto-close after 2 hours, or ~10 minutes after the poster goes offline.",
    },
    {
      title = "Layer swap",
      body = "Forever hides layer IDs - swaps work by party invite. Group tab -> Ask guild (or /pact layer). Hosts with Layer host ON (Prefs) see Invite. Accept the party invite and stay grouped briefly. /pact layer cancel stops your ask.",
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
      body = "/pact - /pact layer - /pact doctor - /pact live - /pact verify - /pact verified - /pact who Name - /pact find Specialty - /pact help - /pact version",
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
