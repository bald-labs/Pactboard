--[[
  Guildhaven — Guild Profile
  Officers: edit this file and redistribute so the whole guild shares
  branding, policies, welcome pages, weekly weights, and rank ladders.
]]

GuildhavenProfile = {
  guildName = "Your Guild",
  tagline = "Activity and contribution earn your place.",

  -- Extra slash commands beyond /guildhaven and /gh
  slashAliases = { "haven" },

  -- Shown on the Discord button (copies invite + popup). Replace with your real invite.
  discordInvite = "https://discord.gg/your-invite",
  discordLabel = "Discord",

  craftPolicy = "Provide mats unless the crafter offers otherwise. Tips appreciated, never required.",
  tradePolicy = "Members first. Price fairly. Mark Free to guild when you can spare it.",

  -- Weekly point weights (feed both This Week and lifetime contribution).
  weekWeights = {
    craftFulfilled = 3,
    tradeFreeCompleted = 2,
    tradePricedCompleted = 1,
  },

  --[[
    Contribution ranks — the ladder members climb through activity.
    minLifetime: lifetime contribution points required to unlock this rank.
    blizzardIndex: optional mapping to your in-game guild rank index
      (0 = guild master, higher = lower rank). Set to match YOUR guild.
      Leave nil to track Haven ranks only (officers promote manually).
    Officers still confirm promotions unless autoPromote is enabled.
  ]]
  ranks = {
    { id = "recruit",   name = "Recruit",   minLifetime = 0,   blizzardIndex = 9 },
    { id = "member",    name = "Member",    minLifetime = 25,  blizzardIndex = 8 },
    { id = "regular",   name = "Regular",   minLifetime = 75,  blizzardIndex = 7 },
    { id = "veteran",   name = "Veteran",   minLifetime = 150, blizzardIndex = 6 },
    { id = "elite",     name = "Elite",     minLifetime = 300, blizzardIndex = 5 },
    { id = "core",      name = "Core",      minLifetime = 500, blizzardIndex = 4 },
  },

  -- If true, officers with rank permission can one-click apply blizzardIndex.
  -- Haven never promotes Guild Master / officer ranks above promoteMaxBlizzardIndex.
  autoSuggestPromotions = true,
  promoteMaxBlizzardIndex = 4, -- never auto-touch ranks tighter than this index

  welcomePages = {
    {
      title = "Welcome",
      body = "You're in. Guildhaven is our in-game desk — Atlas, crafts, trades, and the weekly board that feeds rank-ups. Open it with /guildhaven. Hit the Discord button anytime for voice and scheduling.",
    },
    {
      title = "How rank-ups work",
      body = "The guild leader's rule is simple: more activity and contribution = rank up. Fulfilling crafts, completing trades (especially Free to guild), and officer bonuses add lifetime contribution. Cross a threshold on This Week and officers can promote you.",
    },
    {
      title = "Crafts & trades",
      body = "Need a craft? Use the Craft tab. Listing or claiming BoEs/mats? Use Trade. Helping the commons is how you climb.",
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
    "Click the Discord button in Guildhaven and join voice",
  },
}
