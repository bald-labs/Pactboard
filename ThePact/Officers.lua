ThePact = ThePact or {}
local TP = ThePact
TP.Officers = {}

function TP.IsLeader()
  if not IsInGuild() then
    return false
  end
  if IsGuildLeader and IsGuildLeader() then
    return true
  end
  if C_GuildInfo and C_GuildInfo.IsGuildLeader then
    return C_GuildInfo.IsGuildLeader()
  end
  return false
end

function TP.CanManagePact()
  return TP.IsOfficer() or TP.IsLeader()
end

function TP.Officers.RoleLabel()
  if TP.IsLeader() then
    return "Guild Leader"
  end
  if TP.IsOfficer() then
    return "Officer"
  end
  return "Member"
end

function TP.Officers.SetDiscord(url)
  return TP.Profile.SetField("discordInvite", url)
end

function TP.Officers.SetTagline(text)
  return TP.Profile.SetField("tagline", text)
end

function TP.Officers.SetCraftPolicy(text)
  return TP.Profile.SetField("craftPolicy", text)
end

function TP.Officers.SetTradePolicy(text)
  return TP.Profile.SetField("tradePolicy", text)
end

function TP.Officers.SetGuildDisplayName(text)
  if not TP.IsLeader() and not TP.IsOfficer() then
    TP.Print("Officers only.")
    return false
  end
  return TP.Profile.SetField("guildName", text)
end

function TP.Officers.SetWeight(key, value)
  if not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  value = tonumber(value)
  if not value then
    TP.Print("Need a number.")
    return false
  end
  local live = TP.Profile.Live()
  live.weekWeights = live.weekWeights or {}
  local defaults = (TP.Profile.Defaults().weekWeights) or {}
  for k, v in pairs(defaults) do
    if live.weekWeights[k] == nil then
      live.weekWeights[k] = v
    end
  end
  live.weekWeights[key] = value
  live._updated = TP.Now()
  if TP.Comm and TP.Comm.BroadcastWeight then
    TP.Comm.BroadcastWeight(key, value)
  end
  TP.Print(string.format("Weight %s = %d", key, value))
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

function TP.Officers.SetRankMin(rankId, minLifetime)
  if not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  minLifetime = tonumber(minLifetime)
  if not minLifetime then
    return false
  end
  local live = TP.Profile.Live()
  local defaults = TP.Profile.Defaults().ranks or {}
  live.ranks = live.ranks or {}
  -- clone defaults once
  if #live.ranks == 0 then
    for _, r in ipairs(defaults) do
      table.insert(live.ranks, {
        id = r.id,
        name = r.name,
        minLifetime = r.minLifetime,
        blizzardIndex = r.blizzardIndex,
      })
    end
  end
  for _, r in ipairs(live.ranks) do
    if r.id == rankId then
      r.minLifetime = minLifetime
      live._updated = TP.Now()
      if TP.Comm and TP.Comm.BroadcastRankMin then
        TP.Comm.BroadcastRankMin(rankId, minLifetime)
      end
      TP.Print(string.format("%s now requires %d lifetime", r.name, minLifetime))
      if TP.UI then
        TP.UI.Refresh()
      end
      return true
    end
  end
  TP.Print("Unknown rank id.")
  return false
end
