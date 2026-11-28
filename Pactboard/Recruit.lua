--[[ Zone-themed guild recruitment lines for chat paste.

  Buttons put a clever one-liner in the chat edit box - you choose Say / Yell /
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

-- { zone, hook } - hook is the zone-flavored lead-in before the guild pitch.
local ZONES = {
  {
    region = "Cities",
    rows = {
      { "Stormwind City", "Trade District traffic: leave the AH drama, join a guild that ships crafts." },
      { "Ironforge", "Under the mountain: forge-ready guild seeking smiths, enchanters, and raid tanks." },
      { "Darnassus", "Teldrassil canopy calling - calm, reliable Adventurers wanted above the World Tree." },
      { "Orgrimmar", "Valley of Strength: if you grind hard and show up, <guild> wants you." },
      { "Thunder Bluff", "High mesa calm - respectful grinders and healers welcome under open sky." },
      { "Undercity", "Sewers of ambition: undeath is optional, reliability is not. Join <guild>." },
      { "Booty Bay", "Goblin rates apply: fair trades, loud parties, zero scams. <guild> recruiting." },
      { "Gadgetzan", "Desert deals only - mat runners and goblin-minded crafters, whisper me." },
      { "Ratchet", "Goblin docks hiring: boaters, auction flippers, and Barrens survivors." },
      { "Everlook", "Winterspring base camp - frostbitten but friendly. <guild> has room by the fire." },
    },
  },
  {
    region = "Eastern Kingdoms - starter & low",
    rows = {
      { "Dun Morogh", "Cold steel, warm guild. Fresh dwarves and gnomes: grow with <guild>." },
      { "Elwynn Forest", "Goldshire gossip is loud; our Discord is louder. New humans welcome." },
      { "Teldrassil", "Still smelling of Aldrassil sap? Skip the lonely grind - join <guild>." },
      { "Tirisfal Glades", "Forsaken starters: rise with a guild that actually answers whispers." },
      { "Westfall", "Defias drama optional. Farmers, millers, and Westfall walkers - we want you." },
      { "Loch Modan", "Loch-side leveling: trout, troggs, and teammates. Whisper for invite." },
      { "Darkshore", "Moonlit coast runs better with company. Night elves and friends, join up." },
      { "Silverpine Forest", "Wolves howl; we raid. Silverpine grinders welcome in <guild>." },
      { "Redridge Mountains", "Lakeshire needs heroes - and so do we. Redridge ready? Whisper." },
      { "Wetlands", "Mud, crocs, and camaraderie. Wetlands wanderers: <guild> has your back." },
      { "Duskwood", "Darker than Darkshire rumor - bring a friend. <guild> recruiting night owls." },
      { "Ashenvale", "Warsong or peacekeeper, we don't care - show up, stay loyal." },
    },
  },
  {
    region = "Eastern Kingdoms - mid & high",
    rows = {
      { "Hillsbrad Foothills", "Tarren Mill / Southshore spice aside - we recruit grinders, not flame wars." },
      { "Arathi Highlands", "Stromgarde ghosts approve of punctual raiders. <guild> hiring." },
      { "Alterac Mountains", "Snow, ogres, and guild chat that doesn't flake. Join the climb." },
      { "The Hinterlands", "Wildhammer heights: gryphon riders and troll-hunters welcome." },
      { "Stranglethorn Vale", "STV is chaos - bring a guild. Raptors fear organized players." },
      { "Badlands", "Dust, dig sites, and people who answer /pact. Badlands toughs wanted." },
      { "Swamp of Sorrows", "Green dragons, greener friendship. Swamp rats, whisper me." },
      { "Blasted Lands", "Portal-side veterans: dark portals and darker coffee. Join <guild>." },
      { "Searing Gorge", "Thorium Point heat check - if you can take the fire, we want you." },
      { "Burning Steppes", "Blackrock approaches. Bring fire resist and a guild that shows up." },
      { "Deadwind Pass", "Quiet road to Karazhan dreams - start the climb with <guild>." },
      { "Western Plaguelands", "Scarlet noise, Scourge smell - we clear both with friends." },
      { "Eastern Plaguelands", "Light's Hope adjacent: serious undead work, serious guild." },
      { "Isle of Quel'Danas", "Sunwell ambitions need a crew. Whisper if you're ready." },
    },
  },
  {
    region = "Kalimdor - starter & low",
    rows = {
      { "Durotar", "Dust and honor. Orc / troll starters: earn your keep with <guild>." },
      { "Mulgore", "Rolling plains, steady people. Tauren (and friends) welcome." },
      { "The Barrens", "Chat is wild; our guild is not. Barrens runners, join a real home." },
      { "Stonetalon Mountains", "Peaks and harpies - bring DPS and Discord. <guild> recruiting." },
      { "Thousand Needles", "Lift those elevators together. Needles racers wanted." },
      { "Desolace", "Centaurs, cults, and camaraderie. Desolate? Not with us." },
      { "Dustwallow Marsh", "Theramore / Brackenwall fog - healers and tank mains especially." },
      { "Feralas", "Ancient ruins, modern guild. Feralas flyers and grinders welcome." },
      { "Tanaris", "Gadgetzan spillover: pirate gold and reliable teammates. Whisper." },
      { "Un'Goro Crater", "Dinosaurs don't guild-hop. Neither should you - join <guild>." },
      { "Silithus", "Bug war prep: silent but deadly players preferred. <guild> recruiting." },
      { "Felwood", "Corrupted trees, clean roster. Felwood cleaners wanted." },
      { "Winterspring", "Everlook frostbite cure: a warm guild. Whisper for invite." },
      { "Moonglade", "Druid flight path, mortal friendship. Moonglade peaceful recruiting." },
      { "Azshara", "Nagas and nonsense - we skip the nonsense. Azshara explorers welcome." },
      { "Bloodmyst Isle", "Draenei shores: new faces, old-school guild values. Join us." },
      { "Azuremyst Isle", "Crash-landed? Soft landing in <guild>. Whisper me." },
    },
  },
  {
    region = "Dungeons & raids (zone chat)",
    rows = {
      { "Ragefire Chasm", "RFC clear? Next stop: a guild that keeps inviting. <guild>." },
      { "The Deadmines", "VanCleef down - career up. Join <guild> before the next boat." },
      { "Wailing Caverns", "Hissing done. Whisper for a guild that actually schedules." },
      { "Shadowfang Keep", "Worgen cleared. Need a pack? <guild> recruiting." },
      { "The Stockade", "Jailbreak complete. Stay out of trouble - with friends." },
      { "Blackfathom Deeps", "Moon cult homework finished. Join the adults in <guild>." },
      { "Gnomeregan", "Irradiated but optimistic. Gnomes and tank mains welcome." },
      { "Razorfen Kraul", "Quilboar BBQ done - dessert is guild chat. Whisper." },
      { "Scarlet Monastery", "Scarlet farms pay better with a guild bank buddy." },
      { "Razorfen Downs", "Undead pigs cleared. Next boss: loneliness. Join <guild>." },
      { "Uldaman", "Lost and found: your next guild. Whisper from the dig." },
      { "Zul'Farrak", "Pyramid scheme we approve of: shared loot, shared Discord." },
      { "Maraudon", "Princess saved - save your social life too. Join us." },
      { "Temple of Atal'Hakkar", "Sunken temple, risen standards. <guild> recruiting." },
      { "Blackrock Depths", "BRD is a lifestyle. Live it with people who know the skips." },
      { "Blackrock Spire", "LBRS/UBRS enjoyers: we run, we craft, we don't flake." },
      { "Dire Maul", "Tribute runs taste better with a guild. Whisper." },
      { "Stratholme", "Live or UD - we clear both. Reliable Scarlet / Baron hunters." },
      { "Scholomance", "School's out. Join the alumni association: <guild>." },
      { "Zul'Gurub", "ZG farm guild energy without the toxicity. Whisper me." },
      { "Ruins of Ahn'Qiraj", "Bug parts and good company. AQ20-curious welcome." },
      { "Molten Core", "Fire resist check passed? Character check next - join <guild>." },
      { "Onyxia's Lair", "Deep breaths. Deeper guild. Ony alts welcome." },
      { "Blackwing Lair", "Nefarian needs a roster that logs in. That's us." },
      { "Temple of Ahn'Qiraj", "Twin Emps later - guild home now. Whisper." },
      { "Naxxramas", "Spider wing optional; loyalty mandatory. <guild> recruiting." },
    },
  },
  {
    region = "Battlegrounds & world PvP",
    rows = {
      { "Warsong Gulch", "Flag carriers and calm comms. WSG addicts welcome in <guild>." },
      { "Arathi Basin", "Five nodes, one guild. AB grinders who call incs - whisper." },
      { "Alterac Valley", "Long queues, longer friendships. AV lifers join <guild>." },
      { "Eye of the Storm", "Catch the flag, catch a guild invite. Whisper me." },
    },
  },
}

local function fill(template)
  local g = guild()
  local t = tag()
  local s = tostring(template or "")
  s = s:gsub("<guild>", g)
  s = s:gsub("<tag>", t)
  -- Keep classic yell-friendly length
  local pitch = string.format("%s - %s Whisper for <guild> invite.", s, t)
  pitch = pitch:gsub("<guild>", g)
  if #pitch > 255 then
    pitch = pitch:sub(1, 252) .. "..."
  end
  return pitch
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
  return fill(zoneName .. " calling all adventurers who hate empty guild lists."), zoneName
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

function TP.Recruit.PasteCurrent()
  local z = TP.Recruit.CurrentZoneName()
  if not z then
    TP.Print("Couldn't read your zone.")
    return
  end
  return TP.Recruit.Paste(z)
end
