Pactboard = Pactboard or {}
local TP = Pactboard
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

--- Lead-tab / pact settings access.
--- Guild Leader always. Officers only when leadAccess is empty OR their short name is listed.
--- leadAccess = "Bald,Nist" (comma-separated). Set on Lead so random note-editors don't get Lead.
function TP.CanManagePact()
  if TP.IsLeader() then
    return true
  end
  if not TP.IsOfficer() then
    return false
  end
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local raw = tostring(profile.leadAccess or "")
  raw = raw:gsub("^%s+", ""):gsub("%s+$", "")
  if raw == "" then
    return true
  end
  local me = (TP.ShortName and TP.ShortName(TP.PlayerKey()) or ""):lower()
  if me == "" then
    return false
  end
  -- Forever spaced names: accept "Bald Templar", "Bald-Templar", or legacy first-token "Bald"
  local meFold = me:gsub("[%s%-]+", "")
  local meFirst = (me:match("^(%S+)") or me)
  for name in string.gmatch(raw, "[^,]+") do
    name = name:gsub("^%s+", ""):gsub("%s+$", ""):lower()
    if name ~= "" then
      local nameFold = name:gsub("[%s%-]+", "")
      if name == me or nameFold == meFold or name == meFirst then
        return true
      end
    end
  end
  return false
end

function TP.Officers.RoleLabel()
  if TP.IsLeader() then
    return "Guild Leader"
  end
  -- Badge matches Lead access (not merely CanEditOfficerNote)
  if TP.CanManagePact and TP.CanManagePact() then
    return "Officer"
  end
  return "Member"
end

--- Single officer inbox: real newcomers, Discord-to-Sworn, contribution promotes.
--- Caps lists so Lead stays scannable; full lists stay on /pact ready.
function TP.Officers.NeedsAttention()
  local newcomers = (TP.Members and TP.Members.NewCandidates and TP.Members.NewCandidates(3)) or {}
  local sworn = (TP.Ranks and TP.Ranks.DiscordSwornCandidates and TP.Ranks.DiscordSwornCandidates())
    or {}
  local promo = (TP.Ranks and TP.Ranks.PromotionCandidates and TP.Ranks.PromotionCandidates()) or {}
  local function take(list, n)
    local out = {}
    for i = 1, math.min(n, #list) do
      out[i] = list[i]
    end
    return out, math.max(0, #list - n)
  end
  local newShow, newMore = take(newcomers, 3)
  local swornShow, swornMore = take(sworn, 5)
  local promoShow, promoMore = take(promo, 5)
  return {
    newcomers = newShow,
    sworn = swornShow,
    promo = promoShow,
    newcomersMore = newMore,
    swornMore = swornMore,
    promoMore = promoMore,
    newcomersTotal = #newcomers,
    swornTotal = #sworn,
    promoTotal = #promo,
    total = #newcomers + #sworn + #promo,
  }
end

function TP.Officers.LeadAccessList()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local raw = tostring(profile.leadAccess or "")
  if raw:gsub("%s+", "") == "" then
    return {}
  end
  local out = {}
  for name in string.gmatch(raw, "[^,]+") do
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name ~= "" then
      table.insert(out, name)
    end
  end
  return out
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
  TP.Ranks.EnsureLive()
  for _, r in ipairs(TP.Profile.Live().ranks) do
    if r.id == rankId then
      r.minLifetime = minLifetime
      local live = TP.Profile.Live()
      live._updated = TP.Now()
      if TP.Comm and TP.Comm.BroadcastRankUpsert then
        TP.Comm.BroadcastRankUpsert(r)
      elseif TP.Comm and TP.Comm.BroadcastRankMin then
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
