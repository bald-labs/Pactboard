--[[ Zone-themed guild recruitment lines for chat paste.

  Buttons put a clear invite line in the chat edit box - you choose Say / Yell /
  General and press Enter. Vanilla / Forever zones only.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Recruit = {}

local function guild()
  local p = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  return p.guildName or "Mercenary Pact"
end

local function tag()
  local p = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  return p.tagline or "Earn your keep."
end

-- { zone, hook } - short zone flavor; fill() wraps the real invite pitch.
local ZONES = {
  {
    region = "Cities",
    rows = {
      { "Stormwind City", "Trade District is busy - so are we." },
      { "Ironforge", "Under the mountain with crafters and tanks who show up." },
      { "Darnassus", "Steady Adventurers above the World Tree." },
      { "Orgrimmar", "Valley of Strength - grind hard, play with a roster that answers." },
      { "Thunder Bluff", "High mesa, calm guild chat, reliable people." },
      { "Undercity", "Undeath optional. Showing up is not." },
      { "Booty Bay", "Fair trades, loud groups, no scams." },
      { "Gadgetzan", "Desert deals and mat runners welcome." },
      { "Ratchet", "Goblin docks - boaters, flippers, Barrens survivors." },
      { "Everlook", "Frostbitten but friendly - room by the fire." },
    },
  },
  {
    region = "Eastern Kingdoms - starter & low",
    rows = {
      { "Dun Morogh", "Fresh dwarves and gnomes - grow with a real guild." },
      { "Elwynn Forest", "New humans welcome. We actually answer whispers." },
      { "Teldrassil", "Skip the lonely grind. Level with company." },
      { "Tirisfal Glades", "Forsaken starters - rise with people who reply." },
      { "Westfall", "Farmers, millers, and Westfall walkers wanted." },
      { "Loch Modan", "Trout, troggs, and teammates." },
      { "Darkshore", "Moonlit coast runs better with a guild." },
      { "Silverpine Forest", "Silverpine grinders welcome." },
      { "Redridge Mountains", "Lakeshire ready? We are too." },
      { "Wetlands", "Mud, crocs, and people who have your back." },
      { "Duskwood", "Night owls and Darkshire runners - join up." },
      { "Ashenvale", "Warsong or peacekeeper - loyalty matters more." },
    },
  },
  {
    region = "Eastern Kingdoms - mid & high",
    rows = {
      { "Hillsbrad Foothills", "We recruit grinders, not flame wars." },
      { "Arathi Highlands", "Punctual raiders and open-world players." },
      { "Alterac Mountains", "Snow, ogres, and guild chat that doesn't flake." },
      { "The Hinterlands", "Gryphon riders and troll-hunters welcome." },
      { "Stranglethorn Vale", "STV is chaos - bring a guild." },
      { "Badlands", "Dust, dig sites, and people who answer /pact." },
      { "Swamp of Sorrows", "Green dragons, better company." },
      { "Blasted Lands", "Portal-side veterans welcome." },
      { "Searing Gorge", "If you can take the heat, we want you." },
      { "Burning Steppes", "Blackrock approaches - fire resist and a roster that logs in." },
      { "Deadwind Pass", "Quiet road, serious guild. Start the climb with us." },
      { "Western Plaguelands", "Scarlet noise, Scourge smell - we clear both together." },
      { "Eastern Plaguelands", "Light's Hope adjacent - serious undead work." },
      { "Isle of Quel'Danas", "Sunwell ambitions need a crew." },
    },
  },
  {
    region = "Kalimdor - starter & low",
    rows = {
      { "Durotar", "Dust and honor. Orc and troll starters welcome." },
      { "Mulgore", "Rolling plains, steady people." },
      { "The Barrens", "Chat is wild. Our guild is not. Find a real home." },
      { "Stonetalon Mountains", "Peaks, harpies, and Discord that picks up." },
      { "Thousand Needles", "Lift the elevators together." },
      { "Desolace", "Centaurs and cults - less lonely with a guild." },
      { "Dustwallow Marsh", "Theramore / Brackenwall - healers and tanks especially." },
      { "Feralas", "Ancient ruins, modern guild." },
      { "Tanaris", "Pirate gold and reliable teammates." },
      { "Un'Goro Crater", "Dinosaurs don't guild-hop. Neither should you." },
      { "Silithus", "Bug war prep - quiet, deadly, on time." },
      { "Felwood", "Corrupted trees, clean roster." },
      { "Winterspring", "Everlook frostbite cure: a warm guild." },
      { "Moonglade", "Druid flight path, mortal friendship." },
      { "Azshara", "Nagas yes. Flaky guildmates no." },
      { "Bloodmyst Isle", "Draenei shores - new faces, old-school guild values." },
      { "Azuremyst Isle", "Crash-landed? Soft landing here." },
    },
  },
  {
    region = "Dungeons & raids (zone chat)",
    rows = {
      { "Ragefire Chasm", "RFC clear? Next stop: a guild that keeps inviting." },
      { "The Deadmines", "VanCleef down - join before the next boat." },
      { "Wailing Caverns", "Hissing done. Guild that actually schedules." },
      { "Shadowfang Keep", "Worgen cleared. Need a pack?" },
      { "The Stockade", "Jailbreak complete. Stay out with friends." },
      { "Blackfathom Deeps", "Moon cult homework finished - join the adults." },
      { "Gnomeregan", "Irradiated but optimistic. Gnomes and tanks welcome." },
      { "Razorfen Kraul", "Quilboar done - dessert is guild chat." },
      { "Scarlet Monastery", "Scarlet farms pay better with a guild bank buddy." },
      { "Razorfen Downs", "Undead pigs cleared. Loneliness next - skip it." },
      { "Uldaman", "Lost and found: your next guild." },
      { "Zul'Farrak", "Shared loot, shared Discord. Pyramid we approve of." },
      { "Maraudon", "Princess saved - save the social life too." },
      { "Temple of Atal'Hakkar", "Sunken temple, risen standards." },
      { "Blackrock Depths", "BRD is a lifestyle. Live it with people who know the skips." },
      { "Blackrock Spire", "LBRS/UBRS - we run, we craft, we don't flake." },
      { "Dire Maul", "Tribute runs taste better with a guild." },
      { "Stratholme", "Live or UD - reliable Scarlet and Baron hunters." },
      { "Scholomance", "School's out. Join the alumni." },
      { "Zul'Gurub", "ZG farm energy without the toxicity." },
      { "Ruins of Ahn'Qiraj", "Bug parts and good company. AQ20-curious welcome." },
      { "Molten Core", "Fire resist check passed. Character check next." },
      { "Onyxia's Lair", "Deep breaths. Deeper guild. Ony alts welcome." },
      { "Blackwing Lair", "Nefarian needs a roster that logs in." },
      { "Temple of Ahn'Qiraj", "Twin Emps later - guild home now." },
      { "Naxxramas", "Spider wing optional. Loyalty mandatory." },
    },
  },
  {
    region = "Battlegrounds & world PvP",
    rows = {
      { "Warsong Gulch", "Flag carriers and calm comms." },
      { "Arathi Basin", "Five nodes, one guild. Call your incs." },
      { "Alterac Valley", "Long queues, longer friendships." },
      { "Eye of the Storm", "Catch the flag - catch a guild invite." },
    },
  },
}

local function clip(s, maxLen)
  s = tostring(s or "")
  maxLen = maxLen or 255
  if #s > maxLen then
    return s:sub(1, maxLen - 3) .. "..."
  end
  return s
end

local function fill(hook)
  local g = guild()
  local t = tag()
  hook = tostring(hook or ""):gsub("<guild>", g):gsub("<tag>", t)
  hook = hook:gsub("^%s+", ""):gsub("%s+$", "")
  -- Clear, yell-friendly pitch: who we are, zone flavor, what to do
  local pitch = string.format(
    "<%s> recruiting - %s %s Whisper me for an invite.",
    g,
    hook ~= "" and (hook .. ".") or "",
    t
  )
  pitch = pitch:gsub("%s+", " "):gsub("%.%.", ".")
  return clip(pitch, 255)
end

function TP.Recruit.GenericMessage()
  local g = guild()
  local t = tag()
  return clip(
    string.format(
      "<%s> recruiting - active guild for crafts, groups, ranks, and Discord. %s Whisper me for an invite.",
      g,
      t
    ),
    255
  )
end

function TP.Recruit.Sections()
  return ZONES
end

function TP.Recruit.MessageFor(zoneName)
  zoneName = tostring(zoneName or "")
  for _, sec in ipairs(ZONES) do
    for _, row in ipairs(sec.rows) do
      if row[1]:lower() == zoneName:lower() then
        return fill(row[2]), row[1]
      end
    end
  end
  if zoneName ~= "" then
    return fill("Passing through " .. zoneName), zoneName
  end
  return TP.Recruit.GenericMessage(), zoneName
end

function TP.Recruit.CurrentZoneName()
  local z = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
  z = tostring(z or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if z == "" then
    return nil
  end
  return z
end

function TP.Recruit.Paste(zoneName)
  local msg = TP.Recruit.MessageFor(zoneName)
  if TP.Util and TP.Util.PasteChat then
    TP.Util.PasteChat(msg)
  end
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Recruit line ready - pick chat & Enter", 3)
  else
    TP.Print("Chat box filled. Choose Say/Yell/General and press Enter.")
  end
  return msg
end

function TP.Recruit.PasteGeneric()
  local msg = TP.Recruit.GenericMessage()
  if TP.Util and TP.Util.PasteChat then
    TP.Util.PasteChat(msg)
  end
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Recruit line ready - pick chat & Enter", 3)
  else
    TP.Print("Chat box filled. Choose Say/Yell/General and press Enter.")
  end
  return msg
end

function TP.Recruit.PasteCurrent()
  local z = TP.Recruit.CurrentZoneName()
  if not z then
    return TP.Recruit.PasteGeneric()
  end
  return TP.Recruit.Paste(z)
end
