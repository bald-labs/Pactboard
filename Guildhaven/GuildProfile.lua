--[[
  Guildhaven — Guild Profile
  Officers: edit this file, then redistribute (or push a CurseForge update)
  so the whole guild shares branding, policies, ranks, and Discord.
]]

GuildhavenProfile = {
  guildName = "Your Guild",
  tagline = "Activity and contribution earn your place.",

  -- Extra slash commands beyond /guildhaven and /gh
  slashAliases = { "haven" },

  -- Discord button copies this invite.
  discordInvite = "https://discord.gg/NftGBw9r",
  discordLabel = "Discord",

  craftPolicy = "Provide mats unless the crafter offers otherwise. Tips appreciated, never required.",
  tradePolicy = "Members first. Price fairly. Mark Free to guild when you can spare it.",

  weekWeights = {
    craftFulfilled = 3,
    tradeFreeCompleted = 2,
    tradePricedCompleted = 1,
  },

  --[[
    Contribution ranks — climb through activity on This Week.
    minLifetime: lifetime points to unlock.
    blizzardIndex: optional map to your real guild rank index (GetGuildRosterInfo style).
    Leave blizzardIndex nil to track Haven ranks only.
  ]]
  ranks = {
    { id = "recruit", name = "Recruit", minLifetime = 0,   blizzardIndex = 9 },
    { id = "member",  name = "Member",  minLifetime = 25,  blizzardIndex = 8 },
    { id = "regular", name = "Regular", minLifetime = 75,  blizzardIndex = 7 },
    { id = "veteran", name = "Veteran", minLifetime = 150, blizzardIndex = 6 },
    { id = "elite",   name = "Elite",   minLifetime = 300, blizzardIndex = 5 },
    { id = "core",    name = "Core",    minLifetime = 500, blizzardIndex = 4 },
  },

  autoSuggestPromotions = true,
  promoteMaxBlizzardIndex = 4,

  welcomePages = {
    {
      title = "Welcome",
      body = "You're in. Guildhaven is our in-game desk — Atlas, crafts, trades, and the weekly board that feeds rank-ups. Open with /guildhaven. Hit Discord anytime for voice and scheduling.",
    },
    {
      title = "How rank-ups work",
      body = "More activity and contribution = rank up. Fulfilling crafts, completing trades (especially Free to guild), and officer bonuses add lifetime contribution. Cross a threshold on This Week and officers can promote you.",
    },
    {
      title = "Crafts & trades",
      body = "Need a craft? Use the Craft tab. Selling or gifting a BoE/mats? Use Trade. Helping the commons is how you climb.",
    },
    {
      title = "Alts",
      body = "Claim your alts on Atlas so contribution stays attached to you as a person, not one character.",
    },
    {
      title = "Who to whisper",
      body = "Replace this page with your crafting leads, bank officers, and recruiters.",
    },
  },

  welcomeChecklist = {
    "Open /guildhaven and skim every tab",
    "Claim your main and alts on Atlas",
    "Read how rank-ups work on This Week",
    "Say hi in guild chat",
    "Click Discord and join voice",
  },
}
