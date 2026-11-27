--[[
  The Pact — Guild Profile (built for Mercenary Pact)
  Officers: edit this file, then redistribute or push a CurseForge update.
]]

ThePactProfile = {
  guildName = "Mercenary Pact",
  tagline = "Earn your keep.",

  slashAliases = {},

  discordInvite = "https://discord.gg/NftGBw9r",
  discordLabel = "Discord",

  craftPolicy = "Provide mats unless the crafter offers otherwise. Tips appreciated, never required.",
  tradePolicy = "Members first. Price fairly. Mark Free to guild when you can spare it.",

  weekWeights = {
    craftFulfilled = 3,
    tradeFreeCompleted = 2,
    tradePricedCompleted = 1,
  },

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
      body = "You're in Mercenary Pact. The Pact is our in-game desk — Atlas, crafts, trades, and the weekly board that feeds rank-ups. Open with /thepact. Hit Discord for voice and scheduling.",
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
      body = "Request an alt link on Atlas, then log onto that alt and Confirm — that verifies you control it. Officers can force-verify.",
    },
    {
      title = "Who to whisper",
      body = "Replace this page with your crafting leads, bank officers, and recruiters.",
    },
  },

  welcomeChecklist = {
    "Open /thepact and skim every tab",
    "Verify your alts on Atlas (request + confirm on the alt)",
    "Read how rank-ups work on This Week",
    "Say hi in guild chat",
    "Click Discord and join voice",
  },
}
