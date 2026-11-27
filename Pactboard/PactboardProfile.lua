--[[
  Pactboard — Guild Profile (Mercenary Pact)
  Officers can also edit live values in-game via the Lead tab.
]]

PactboardProfile = {
  guildName = "Mercenary Pact",
  tagline = "Earn your keep.",

  slashAliases = { "haven" }, -- legacy; /pact and /pactboard always work

  discordInvite = "https://discord.gg/NftGBw9r",
  discordLabel = "Discord",
  -- Must match companion/config.json verifySecret. Officers can change on Lead (syncs to guild).
  verifySecret = "MercPactVerify",

  craftPolicy = "Mats unless the crafter offers otherwise. Tips welcome, never required.",
  tradePolicy = "Members first. Mark Free to guild when you can.",

  -- Dropdown options (edit or extend; recent crafts also appear automatically)
  commonCrafts = {
    "Crusader",
    "Fiery Weapon",
    "Lifestealing",
    "Icy Chill",
    "Unholy Weapon",
    "Superior Strength",
    "Superior Stamina",
    "Greater Agility",
    "Minor Speed",
    "Flask of the Titans",
    "Flask of Supreme Power",
    "Flask of Distilled Wisdom",
    "Arcanite Bar",
    "Mooncloth",
    "Cured Rugged Hide",
  },

  commonTrades = {
    "BoE weapon",
    "BoE armor",
    "Herb stack",
    "Ore / bars",
    "Leather / hides",
    "Cloth",
    "Flask / pot stack",
    "Enchanting mats",
  },

  tradePrices = {
    "Free to guild",
    "Negotiate",
    "Tip only",
    "10g",
    "25g",
    "50g",
    "100g",
    "250g",
  },

  specialties = {
    "Enchanting",
    "Alchemy",
    "Blacksmithing",
    "Tailoring",
    "Leatherworking",
    "Engineering",
    "First Aid",
    "Cooking",
    "Fishing",
    "Herbalism",
    "Mining",
    "Skinning",
    "Tank",
    "Heals",
    "DPS",
    "Officer",
    "Banker",
  },

  weekWeights = {
    craftFulfilled = 3,
    tradeFreeCompleted = 2,
    tradePricedCompleted = 1,
  },

  -- minDays = tenure gate (0 = off). Officers tune on Lead.
  ranks = {
    { id = "recruit", name = "Hireling", minLifetime = 0, minDays = 0, blizzardIndex = 9 },
    { id = "member", name = "Bound", minLifetime = 25, minDays = 0, blizzardIndex = 8 },
    { id = "regular", name = "Blade", minLifetime = 75, minDays = 0, blizzardIndex = 7 },
    { id = "veteran", name = "Veteran", minLifetime = 150, minDays = 0, blizzardIndex = 6 },
    { id = "elite", name = "Elite", minLifetime = 300, minDays = 0, blizzardIndex = 5 },
    { id = "core", name = "Pactsworn", minLifetime = 500, minDays = 0, blizzardIndex = 4 },
  },

  autoSuggestPromotions = true,
  promoteMaxBlizzardIndex = 4,

  welcomePages = {
    {
      title = "Welcome",
      body = "You're in Mercenary Pact. Pactboard is the in-game desk — alts, crafts, trades, and weekly ranks. Open with /pact. Discord is for voice.",
    },
    {
      title = "How rank-ups work",
      body = "Crafts, trades (especially Free to guild), and officer bonuses add lifetime contribution. Cross a threshold on This Week and officers can promote you.",
    },
    {
      title = "Crafts & trades",
      body = "Need a craft? Craft tab. BoE or mats? Trade tab. Pick from the lists — no typing names by hand.",
    },
    {
      title = "Alts",
      body = "Atlas: pick your alt from the guild roster, then log onto that character and Confirm. Officers can force-verify.",
    },
    {
      title = "Who to whisper",
      body = "Replace this page with crafting leads, bank officers, and recruiters.",
    },
  },

  welcomeChecklist = {
    "Open /pact and skim every tab",
    "Verify alts on Atlas (pick + confirm on the alt)",
    "Check This Week for rank progress",
    "Say hi in guild chat",
    "Join Discord",
  },
}
