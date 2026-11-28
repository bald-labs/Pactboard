--[[ In-game manual pages for /pact manual. ]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Manual = {}

function TP.Manual.Pages()
  local officer = TP.IsOfficer and TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact())
  local pages = {
    {
      title = "Open Pactboard",
      body = "Type /pact. Tabs: Welcome · Atlas · Craft · Trade · Groups · Week · Settings"
        .. (officer and " · Lead" or "")
        .. ". Keys 1-8 switch tabs while the window is open.",
    },
    {
      title = "First steps",
      body = "1) Atlas - link alts and set your craft specialty.\n2) Craft / Trade - post or claim jobs.\n3) Groups - LFM/LFG for dungeons, quests, open world.\n4) Join Discord from Welcome.\n5) /pact verify -> paste !pact Name CODE in #get-verified.\n6) /pact verified when you get the Mercenary Pact role.",
    },
    {
      title = "Groups",
      body = "Groups tab (or /pact groups / /pact lfg): post LFM or LFG for dungeons, quests, or open content. Whisper or Invite from the board. Listings auto-close after 2 hours.",
    },
    {
      title = "Ranks",
      body = "Life = contribution points from crafts/trades. Days = time tracked in the guild. Path: Recruit -> Sworn Blade (after Discord verify) -> Sellsword (~30d + life) -> Mercenary (~60d + life). Officers set the ladder on Lead. Check Week for your progress.",
    },
    {
      title = "Handy commands",
      body = "/pact · /pact verify · /pact verified · /pact who Name · /pact find Specialty · /pact who online · /pact help · /pact version",
    },
    {
      title = "Updates",
      body = "WowUp: Install from URL https://github.com/bald-labs/Pactboard (Forever client). Or replace the zip in Interface/AddOns and fully restart. Check /pact version.",
    },
  }
  if officer then
    table.insert(pages, {
      title = "Officers / Lead",
      body = "Lead access names lock who sees Lead (example: Bald,Nist). Import guild ranks or Apply ladder. After Discord verify: Lead -> Discord->Sworn Blade or /pact sworn Name. /pact ready lists waiting promotes. Keep companion/pactboard-bridge.mjs running with Message Content Intent on.",
    })
    table.insert(pages, {
      title = "Officer commands",
      body = "/pact sworn Name · /pact ready · /pact discordmark Name · /pact verify Main Alt · /pact unlink Main Alt · /pact bonus Name 5 reason · /pact promote Name · /pact tenure Name [days]",
    })
  end
  return pages
end
