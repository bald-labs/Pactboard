Pactboard = Pactboard or {}
local TP = Pactboard
TP.Profile = {}

local DEFAULT_KEYS = {
  "guildName",
  "tagline",
  "discordInvite",
  "discordLabel",
  "verifySecret",
  "leadAccess",
  "craftPolicy",
  "tradePolicy",
}

function TP.Profile.Defaults()
  return PactboardProfile or {}
end

function TP.Profile.Live()
  TP.EnsureDB()
  TP.db.liveProfile = TP.db.liveProfile or {}
  return TP.db.liveProfile
end

function TP.Profile.Get()
  local defaults = TP.Profile.Defaults()
  local live = TP.Profile.Live()
  local out = {}
  for k, v in pairs(defaults) do
    out[k] = v
  end
  for k, v in pairs(live) do
    if v ~= nil and v ~= "" then
      out[k] = v
    end
  end
  -- ranks: allow live override table
  if live.ranks then
    out.ranks = live.ranks
  end
  if live.weekWeights then
    out.weekWeights = live.weekWeights
  end
  if live.welcomePages then
    out.welcomePages = live.welcomePages
  end
  if live.welcomeChecklist then
    out.welcomeChecklist = live.welcomeChecklist
  end
  return out
end

function TP.Profile.SetField(key, value)
  if not (TP.CanManagePact and TP.CanManagePact()) then
    TP.Print("Officers only.")
    return false
  end
  local live = TP.Profile.Live()
  if value == nil or value == "" then
    live[key] = nil
  else
    live[key] = tostring(value):sub(1, 240)
  end
  live._updated = TP.Now()
  live._by = TP.PlayerKey()
  if TP.Comm and TP.Comm.BroadcastProfileField then
    TP.Comm.BroadcastProfileField(key, live[key] or "")
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

function TP.Profile.ApplyRemote(key, value, updated)
  local live = TP.Profile.Live()
  local remoteT = tonumber(updated) or 0
  local localT = tonumber(live._updated) or 0
  -- Accept field updates; stamp newest overall time
  if value == "" then
    live[key] = nil
  else
    live[key] = value
  end
  if remoteT >= localT then
    live._updated = remoteT
  end
end
