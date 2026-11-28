Pactboard = Pactboard or {}
local TP = Pactboard
TP.Welcome = {}

function TP.Welcome.Pages()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  return profile.welcomePages or {}
end

function TP.Welcome.Checklist()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  return profile.welcomeChecklist or {}
end

--- Auto-progress against real state (not just static bullets).
function TP.Welcome.StatusItems()
  TP.EnsureDB()
  local me = TP.PlayerKey()
  local person = TP.PersonKeyForPlayer(me)
  local card = TP.Atlas and TP.Atlas.Get and TP.Atlas.Get(person)
  local hasAlt = false
  local altOk = false
  if card and card.alts then
    for _, a in ipairs(card.alts) do
      hasAlt = true
      if card.verified and card.verified[a] then
        altOk = true
        break
      end
    end
  end
  local opened = TP.db.settings and TP.db.settings.welcomeSeen and me and TP.db.settings.welcomeSeen[me]
  local weekPts = (TP.db.week and TP.db.week.scores and TP.db.week.scores[person]) or 0
  local life = TP.DB and TP.DB.GetContribution and TP.DB.GetContribution(person) or 0
  local discord = (TP.Profile and TP.Profile.Get and TP.Profile.Get() or {}).discordInvite
  local discordDone = (TP.db.settings and TP.db.settings.discordJoined) and true or false
  local discordLinked = TP.Discord and TP.Discord.IsLinked and TP.Discord.IsLinked(me)
  local specialtyDone = card and card.tags and card.tags ~= ""
  return {
    { id = "open", label = "Open Pactboard (/pact)", done = opened and true or false },
    {
      id = "alts",
      label = altOk and "Alts verified on Atlas" or (hasAlt and "Confirm pending alts on Atlas" or "Link an alt on Atlas"),
      done = altOk,
    },
    {
      id = "specialty",
      label = specialtyDone and ("Specialty · " .. card.tags) or "Set your craft specialty on Atlas",
      done = specialtyDone and true or false,
      action = "atlas",
    },
    {
      id = "week",
      label = "Earn week contribution (crafts / trades)",
      done = (weekPts > 0) or (life > 0),
    },
    {
      id = "discord",
      label = discordLinked and "Discord verified" or (discordDone and "Joined Discord (verify next)" or "Join guild Discord"),
      done = discordLinked or discordDone,
      action = discord and "discord" or nil,
    },
    {
      id = "verify",
      label = discordLinked and "Character linked (/pact verified)" or "Verify character (/pact verify)",
      done = discordLinked and true or false,
    },
  }
end

function TP.Welcome.MaybePrompt()
  TP.EnsureDB()
  local key = TP.PlayerKey()
  if not key then
    return
  end
  local seen = TP.db.settings.welcomeSeen or {}
  if seen[key] then
    return
  end
  -- Soft prompt once per character
  TP.After(5, function()
    if PactboardDB and PactboardDB.settings and not PactboardDB.settings.welcomeSeen[key] then
      TP.Print("New here? Open Welcome: |cffffff00/pact welcome|r")
    end
  end)
end

function TP.Welcome.MarkSeen()
  TP.EnsureDB()
  local key = TP.PlayerKey()
  if not key then
    return
  end
  TP.db.settings.welcomeSeen = TP.db.settings.welcomeSeen or {}
  TP.db.settings.welcomeSeen[key] = true
end

function TP.Welcome.OnSystemMessage(msg)
  if not msg then
    return
  end
  -- Only when *you* join — "X has joined the guild" must not open Welcome for everyone.
  local lower = msg:lower()
  local selfJoin = lower:find("you have joined", 1, true)
    or lower:find("you joined the guild", 1, true)
    or lower:find("you are now a member", 1, true)
  if not selfJoin then
    return
  end
  -- Extra guard: messages about other players usually start with a name, not "you"
  if lower:find(" has joined", 1, true) and not lower:find("you ", 1, true) then
    return
  end
  TP.EnsureDB()
  local key = TP.PlayerKey()
  if not key then
    return
  end
  TP.db.settings.welcomeSeen = TP.db.settings.welcomeSeen or {}
  TP.db.settings.welcomeSeen[key] = nil
  TP.After(3, function()
    TP.Print("Welcome — start with |cffffff00/pact welcome|r.")
    if TP.UI then
      TP.UI.ShowTab("welcome")
    end
  end)
end
