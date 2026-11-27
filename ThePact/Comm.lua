ThePact = ThePact or {}
local TP = ThePact
TP.Comm = {}

local PREFIX = "ThePact1"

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
  msg = string.sub(msg, 1, 240)
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then
    C_ChatInfo.SendAddonMessage(PREFIX, msg, "GUILD")
  elseif SendAddonMessage then
    SendAddonMessage(PREFIX, msg, "GUILD")
  end
end

function TP.Comm.RequestSync()
  send("SYNCREQ")
end

function TP.Comm.BroadcastContribution(personKey, lifetime, delta, reason)
  send(string.format("CONTRIB;%s;%d;%d;%s", personKey, lifetime, delta or 0, tostring(reason or ""):gsub(";", ",")))
end

function TP.Comm.BroadcastRankPromote(personKey, rankId)
  send(string.format("RANK;%s;%s", personKey, rankId))
end

function TP.Comm.BroadcastCraft()
  -- Lightweight ping so peers refresh; full state stays in each SavedVariables merge via events
  send("REFRESH;craft")
end

function TP.Comm.BroadcastTrade()
  send("REFRESH;trade")
end

function TP.Comm.OnAddonMessage(prefix, message, channel, sender)
  if prefix ~= PREFIX then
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
  if kind == "CONTRIB" and a and b then
    local personKey = a
    local lifetime = tonumber(b) or 0
    local delta = tonumber(c) or 0
    TP.EnsureDB()
    local localLife = TP.db.contribution[TP.PersonKeyForPlayer(personKey)] or 0
    -- Merge: take max lifetime to avoid regressions from stale peers
    if lifetime > localLife then
      local person = TP.PersonKeyForPlayer(personKey)
      local before = localLife
      TP.db.contribution[person] = lifetime
      if delta > 0 then
        local week = TP.db.week
        week.scores[person] = (week.scores[person] or 0) + delta
      end
      if TP.Ranks then
        TP.Ranks.OnContributionChanged(person, before, lifetime)
      end
      if TP.UI then TP.UI.Refresh() end
    end
  elseif kind == "RANK" and a and b then
    if TP.Ranks then
      TP.Ranks.MarkPromoted(a, b)
      if TP.UI then TP.UI.Refresh() end
    end
  elseif kind == "REFRESH" then
    if TP.UI then TP.UI.Refresh() end
  elseif kind == "SYNCREQ" then
    -- Respond with our contribution snapshot for a few top entries (bandwidth-safe)
    TP.EnsureDB()
    local entries = {}
    for person, score in pairs(TP.db.contribution) do
      table.insert(entries, { person = person, score = score })
    end
    table.sort(entries, function(x, y) return x.score > y.score end)
    for i = 1, math.min(10, #entries) do
      local e = entries[i]
      send(string.format("CONTRIB;%s;%d;0;sync", e.person, e.score))
    end
  end
end
