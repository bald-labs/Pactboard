ThePact = ThePact or {}
local TP = ThePact
TP.Comm = {}

local PREFIX = "ThePact2"

function TP.Comm.Init()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  elseif RegisterAddonMessagePrefix then
    RegisterAddonMessagePrefix(PREFIX)
  end
  TP.PREFIX = PREFIX
end

local function send(msg)
  if not IsInGuild() then
    return
  end
  msg = string.sub(tostring(msg), 1, 240)
  local ok = pcall(function()
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
      C_ChatInfo.SendAddonMessage(PREFIX, msg, "GUILD")
    elseif SendAddonMessage then
      SendAddonMessage(PREFIX, msg, "GUILD")
    end
  end)
  return ok
end

local function enc(s)
  return tostring(s or ""):gsub(";", ","):gsub("\n", " ")
end

function TP.Comm.RequestSync()
  send("SYNCREQ")
end

function TP.Comm.BroadcastContribution(personKey, lifetime, delta, reason)
  send(string.format("CONTRIB;%s;%d;%d;%s", personKey, lifetime, delta or 0, enc(reason)))
end

function TP.Comm.BroadcastRankPromote(personKey, rankId)
  send(string.format("RANK;%s;%s", personKey, rankId))
end

function TP.Comm.BroadcastCraft()
  send("REFRESH;craft")
end

function TP.Comm.BroadcastTrade()
  send("REFRESH;trade")
end

function TP.Comm.BroadcastProfileField(key, value)
  local live = TP.Profile and TP.Profile.Live() or {}
  send(string.format("PROF;%s;%d;%s", key, live._updated or TP.Now(), enc(value)))
end

function TP.Comm.BroadcastWeight(key, value)
  send(string.format("WEIGHT;%s;%d", key, value))
end

function TP.Comm.BroadcastRankMin(rankId, minLifetime)
  send(string.format("RANKMIN;%s;%d", rankId, minLifetime))
end

function TP.Comm.BroadcastPendingAlt(id, main, alt, code)
  send(string.format("PENDALT;%s;%s;%s;%s", id, main, alt, code))
end

function TP.Comm.BroadcastPendingClear(id)
  send(string.format("PENDCLR;%s", id))
end

function TP.Comm.BroadcastAltVerified(main, alt, pendingId)
  send(string.format("ALTVER;%s;%s;%s", main, alt, tostring(pendingId or "")))
end

function TP.Comm.OnAddonMessage(prefix, message, channel, sender)
  if prefix ~= PREFIX and prefix ~= "ThePact1" then
    return
  end
  if not message then
    return
  end
  local selfKey = TP.PlayerKey()
  local senderKey = TP.NormalizeKey(sender)
  if senderKey and selfKey and senderKey == selfKey then
    return
  end

  local kind, a, b, c, d = strsplit(";", message)
  TP.EnsureDB()

  if kind == "CONTRIB" and a and b then
    local personKey = a
    local lifetime = tonumber(b) or 0
    local delta = tonumber(c) or 0
    local localLife = TP.db.contribution[TP.PersonKeyForPlayer(personKey)] or 0
    if lifetime > localLife then
      local person = TP.PersonKeyForPlayer(personKey)
      local before = localLife
      TP.db.contribution[person] = lifetime
      if delta > 0 then
        TP.db.week.scores[person] = (TP.db.week.scores[person] or 0) + delta
      end
      if TP.Ranks then
        TP.Ranks.OnContributionChanged(person, before, lifetime)
      end
      if TP.UI then
        TP.UI.Refresh()
      end
    end
  elseif kind == "RANK" and a and b then
    if TP.Ranks then
      TP.Ranks.MarkPromoted(a, b)
      if TP.UI then
        TP.UI.Refresh()
      end
    end
  elseif kind == "PROF" and a then
    if TP.Profile then
      TP.Profile.ApplyRemote(a, c or "", tonumber(b))
      if TP.UI then
        TP.UI.Refresh()
      end
    end
  elseif kind == "WEIGHT" and a and b then
    local live = TP.Profile.Live()
    live.weekWeights = live.weekWeights or {}
    live.weekWeights[a] = tonumber(b) or 0
  elseif kind == "RANKMIN" and a and b then
    local live = TP.Profile.Live()
    live.ranks = live.ranks or {}
    if #live.ranks == 0 and ThePactProfile and ThePactProfile.ranks then
      for _, r in ipairs(ThePactProfile.ranks) do
        table.insert(live.ranks, {
          id = r.id,
          name = r.name,
          minLifetime = r.minLifetime,
          blizzardIndex = r.blizzardIndex,
        })
      end
    end
    for _, r in ipairs(live.ranks) do
      if r.id == a then
        r.minLifetime = tonumber(b) or r.minLifetime
      end
    end
  elseif kind == "PENDALT" and a and b and c then
    TP.db.pendingAlts = TP.db.pendingAlts or {}
    TP.db.pendingAlts[a] = { id = a, main = b, alt = c, code = d or "", created = TP.Now() }
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "PENDCLR" and a then
    if TP.db.pendingAlts then
      TP.db.pendingAlts[a] = nil
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "ALTVER" and a and b then
    if not TP.db.persons[a] then
      TP.db.persons[a] = { main = a, alts = {}, verified = {}, publicNote = "", tags = "", officerNote = "" }
    end
    local data = TP.db.persons[a]
    data.alts = data.alts or {}
    data.verified = data.verified or {}
    local found = false
    for _, x in ipairs(data.alts) do
      if x == b then
        found = true
        break
      end
    end
    if not found then
      table.insert(data.alts, b)
    end
    data.verified[b] = true
    if c and TP.db.pendingAlts then
      TP.db.pendingAlts[c] = nil
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "REFRESH" then
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "SYNCREQ" then
    local entries = {}
    for person, score in pairs(TP.db.contribution) do
      table.insert(entries, { person = person, score = score })
    end
    table.sort(entries, function(x, y)
      return x.score > y.score
    end)
    for i = 1, math.min(8, #entries) do
      local e = entries[i]
      send(string.format("CONTRIB;%s;%d;0;sync", e.person, e.score))
    end
    -- push a couple live profile fields
    local live = TP.Profile and TP.Profile.Live() or {}
    for _, key in ipairs({ "discordInvite", "tagline", "craftPolicy", "tradePolicy", "guildName" }) do
      if live[key] then
        send(string.format("PROF;%s;%d;%s", key, live._updated or 0, enc(live[key])))
      end
    end
  end
end
