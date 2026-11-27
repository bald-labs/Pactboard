--[[ Guild membership tenure + presence history (officers).

  Forever/Classic rarely expose join date. We record firstSeen when a character
  appears on the roster, allow officers to set joinedAt, and track last online
  via GetGuildRosterLastOnline / our own lastOnlineAt stamps.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Members = {}

local function ensure()
  TP.EnsureDB()
  TP.db.members = TP.db.members or {}
  return TP.db.members
end

local function rowFor(playerKey)
  playerKey = TP.PersonKeyForPlayer(TP.NormalizeKey(playerKey) or playerKey)
  if not playerKey then
    return nil, nil
  end
  local members = ensure()
  members[playerKey] = members[playerKey] or {}
  return members[playerKey], playerKey
end

local function secondsFromYMDH(y, m, d, h)
  y = tonumber(y) or 0
  m = tonumber(m) or 0
  d = tonumber(d) or 0
  h = tonumber(h) or 0
  return (((y * 12 + m) * 30 + d) * 24 + h) * 3600
end

function TP.Members.Get(playerKey)
  local row = rowFor(playerKey)
  return row
end

--- Officer override for when someone actually joined (unix time).
function TP.Members.SetJoinedAt(playerKey, ts)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  local row, key = rowFor(playerKey)
  if not row then
    return false
  end
  ts = tonumber(ts)
  if not ts or ts <= 0 then
    row.joinedAt = nil
    TP.Print("Cleared join date for " .. TP.ShortName(key))
  else
    row.joinedAt = ts
    TP.Print(string.format("Set join date for %s · %s", TP.ShortName(key), date("%Y-%m-%d", ts)))
  end
  if TP.Comm and TP.Comm.BroadcastMemberMeta then
    TP.Comm.BroadcastMemberMeta(key, row)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

--- Set join date to N days ago (handy officer shortcut).
function TP.Members.SetJoinedDaysAgo(playerKey, days)
  days = tonumber(days)
  if not days or days < 0 then
    TP.Print("Usage: days ago ≥ 0")
    return false
  end
  return TP.Members.SetJoinedAt(playerKey, TP.Now() - days * 86400)
end

function TP.Members.JoinedAt(playerKey)
  local row = rowFor(playerKey)
  if not row then
    return nil
  end
  return row.joinedAt or row.firstSeen
end

function TP.Members.TenureDays(playerKey)
  local joined = TP.Members.JoinedAt(playerKey)
  if not joined then
    return 0
  end
  local days = math.floor((TP.Now() - joined) / 86400)
  if days < 0 then
    days = 0
  end
  return days
end

function TP.Members.FormatTenure(playerKey)
  local days = TP.Members.TenureDays(playerKey)
  local row = rowFor(playerKey)
  if not row or (not row.joinedAt and not row.firstSeen) then
    return "tenure unknown"
  end
  if days < 1 then
    return "joined today"
  end
  if days < 14 then
    return days .. "d in guild"
  end
  if days < 60 then
    return string.format("%dw in guild", math.floor(days / 7))
  end
  return string.format("%d mo in guild", math.floor(days / 30))
end

--- Seconds since last online (0 if online / unknown).
function TP.Members.OfflineSeconds(playerKey)
  local row = rowFor(playerKey)
  if not row then
    return nil
  end
  if row.online then
    return 0
  end
  if row.lastOnlineAt and row.lastOnlineAt > 0 then
    return math.max(0, TP.Now() - row.lastOnlineAt)
  end
  if row.rosterOfflineSec and row.rosterOfflineSec > 0 then
    return row.rosterOfflineSec
  end
  return nil
end

function TP.Members.FormatOffline(playerKey)
  local sec = TP.Members.OfflineSeconds(playerKey)
  if sec == nil then
    return "offline ?"
  end
  if sec == 0 then
    return "online"
  end
  local days = math.floor(sec / 86400)
  local hours = math.floor((sec % 86400) / 3600)
  if days >= 30 then
    return string.format("offline %d mo", math.floor(days / 30))
  end
  if days >= 1 then
    return string.format("offline %dd", days)
  end
  if hours >= 1 then
    return string.format("offline %dh", hours)
  end
  local mins = math.max(1, math.floor(sec / 60))
  return string.format("offline %dm", mins)
end

--- Called from Roster rebuild / GUILD_ROSTER_UPDATE.
function TP.Members.IngestRosterRow(info)
  if not info or not info.key then
    return
  end
  local row, key = rowFor(info.key)
  if not row then
    return
  end
  local now = TP.Now()
  if not row.firstSeen then
    row.firstSeen = now
  end
  row.short = info.short or row.short
  row.level = info.level or row.level
  row.class = info.class or row.class
  row.rankName = info.rankName or row.rankName
  row.rankIndex = info.rankIndex
  if info.online then
    row.online = true
    row.lastOnlineAt = now
    row.rosterOfflineSec = 0
  else
    row.online = false
    if not row.lastOfflineAt then
      row.lastOfflineAt = now
    end
    if info.offlineSec and info.offlineSec > 0 then
      row.rosterOfflineSec = info.offlineSec
      -- Approximate last online from Blizzard's last-online clock
      row.lastOnlineAt = now - info.offlineSec
    elseif row.lastOnlineAt == nil and row.firstSeen then
      -- Never saw them online; treat firstSeen as last known
      row.lastOnlineAt = row.firstSeen
    end
  end
  row.updated = now
end

function TP.Members.ApplyRemote(personKey, joinedAt, firstSeen)
  local row, key = rowFor(personKey)
  if not row then
    return
  end
  joinedAt = tonumber(joinedAt)
  firstSeen = tonumber(firstSeen)
  if joinedAt and joinedAt > 0 then
    if not row.joinedAt or joinedAt < row.joinedAt then
      row.joinedAt = joinedAt
    end
  end
  if firstSeen and firstSeen > 0 then
    if not row.firstSeen or firstSeen < row.firstSeen then
      row.firstSeen = firstSeen
    end
  end
end

--- Scan guild roster into member meta (safe to call often).
function TP.Members.RefreshFromRoster()
  if not IsInGuild or not IsInGuild() then
    return
  end
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, n do
    local name, rankName, rankIndex, level, _, _, _, _, online = GetGuildRosterInfo(i)
    if name and name ~= "" then
      local key = TP.NormalizeKey(name)
      local offlineSec = nil
      if not online and GetGuildRosterLastOnline then
        local y, m, d, h = GetGuildRosterLastOnline(i)
        if y ~= nil then
          offlineSec = secondsFromYMDH(y, m, d, h)
        end
      end
      TP.Members.IngestRosterRow({
        key = key,
        short = TP.ShortName(key),
        level = level,
        rankName = rankName,
        rankIndex = rankIndex,
        online = online == true or online == 1,
        offlineSec = offlineSec,
        class = select(11, GetGuildRosterInfo(i)),
      })
    end
  end
end

function TP.Members.Init()
  if TP._membersHooked then
    return
  end
  TP._membersHooked = true
  local f = CreateFrame("Frame")
  f:RegisterEvent("GUILD_ROSTER_UPDATE")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event)
    if event == "GUILD_ROSTER_UPDATE" then
      TP.Members.RefreshFromRoster()
    elseif event == "PLAYER_ENTERING_WORLD" then
      TP.After(2, function()
        if TP.Roster and TP.Roster.Request then
          TP.Roster.Request(true)
        end
        TP.Members.RefreshFromRoster()
      end)
    end
  end)
end
