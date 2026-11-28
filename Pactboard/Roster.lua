--[[ Guild roster helpers — online status, whispers, pickers.

  Forever/Classic: GuildRoster() is async. Reading immediately after a request
  often yields everyone-offline. We cache on GUILD_ROSTER_UPDATE and throttle
  requests instead of querying on every paint.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Roster = {}

local cache = {
  members = {}, -- array of member rows
  byKey = {}, -- [Name-Realm] = row
  byShort = {}, -- [name lower] = row
  at = 0,
  pending = false,
  hooked = false,
}

local REQUEST_GAP = 8 -- seconds between GuildRoster() calls

local function realmSuffix()
  if GetNormalizedRealmName then
    local r = GetNormalizedRealmName()
    if r and r ~= "" then
      return r
    end
  end
  local r = GetRealmName and GetRealmName() or ""
  return (r:gsub("%s+", ""))
end

local function normalizeName(name)
  name = tostring(name or "")
  -- strip realm if present for short compares
  local short = strsplit("-", name)
  short = tostring(short or name):gsub("^%s+", ""):gsub("%s+$", "")
  return short
end

local function fullKey(name)
  name = tostring(name or "")
  if name == "" then
    return nil
  end
  if name:find("-", 1, true) then
    return name
  end
  return name .. "-" .. realmSuffix()
end

--- Forever/Classic return layouts vary; prefer named boolean online flags.
local function parseRosterRow(i)
  local a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11 = GetGuildRosterInfo(i)
  if not a1 or a1 == "" then
    return nil
  end

  local name = a1
  local level = tonumber(a4) or 0
  local classFile = a11
  -- Classic often puts classFileName at 11; some builds omit it (class display at 5).
  if type(classFile) ~= "string" or classFile == "" then
    -- If a5 looks like a class token (WARRIOR) use it; else leave nil
    if type(a5) == "string" and a5:match("^[A-Z_]+$") then
      classFile = a5
    end
  end

  -- isOnline is index 9 on Classic/Retail; also accept 1/0 and non-nil truthy.
  local online = a9
  if online == nil then
    -- Some private builds shift: treat a10 if boolean-like
    if type(a10) == "boolean" then
      online = a10
    elseif a10 == 1 or a10 == 0 or a10 == "1" or a10 == "0" then
      online = a10
    end
  end
  if online == 1 or online == "1" or online == true then
    online = true
  elseif online == 0 or online == "0" or online == false or online == nil then
    online = false
  else
    -- Unexpected type (e.g. status string accidentally in slot 9): not online
    online = false
  end

  -- Mobile counts as reachable for whisper purposes on some clients (index 14).
  -- We only have 11 returns unpacked; skip mobile unless a9 already true.

  local key = fullKey(name)
  local short = normalizeName(name)
  local offlineSec = nil
  if not online and GetGuildRosterLastOnline then
    local y, m, d, h = GetGuildRosterLastOnline(i)
    if y ~= nil then
      y, m, d, h = tonumber(y) or 0, tonumber(m) or 0, tonumber(d) or 0, tonumber(h) or 0
      offlineSec = (((y * 12 + m) * 30 + d) * 24 + h) * 3600
    end
  end
  return {
    key = key,
    short = short,
    label = short,
    online = online,
    level = level,
    class = classFile,
    rankName = a2,
    rankIndex = a3,
    offlineSec = offlineSec,
  }
end

local function rebuildCache()
  local out = {}
  local byKey, byShort = {}, {}
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, n do
    local row = parseRosterRow(i)
    if row and row.key and not byKey[row.key] then
      byKey[row.key] = row
      byShort[row.short:lower()] = row
      table.insert(out, row)
      if TP.Members and TP.Members.IngestRosterRow then
        TP.Members.IngestRosterRow(row)
      end
    end
  end
  -- Player is always online to themselves even if roster lag says otherwise
  local me = TP.PlayerKey and TP.PlayerKey()
  if me then
    local short = normalizeName(me)
    local row = byKey[me] or byShort[short:lower()]
    if row then
      row.online = true
    else
      row = {
        key = me,
        short = short,
        label = short,
        online = true,
        level = UnitLevel and UnitLevel("player") or 0,
        class = select(2, UnitClass("player")),
      }
      byKey[me] = row
      byShort[short:lower()] = row
      table.insert(out, row)
    end
  end
  table.sort(out, function(a, b)
    if a.online ~= b.online then
      return a.online
    end
    return a.short < b.short
  end)
  cache.members = out
  cache.byKey = byKey
  cache.byShort = byShort
  cache.at = (TP.Now and TP.Now()) or time()
  cache.pending = false
end

function TP.Roster.Init()
  if cache.hooked then
    return
  end
  cache.hooked = true
  local f = CreateFrame("Frame")
  f:RegisterEvent("GUILD_ROSTER_UPDATE")
  f:RegisterEvent("PLAYER_GUILD_UPDATE")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event)
    if event == "GUILD_ROSTER_UPDATE" then
      rebuildCache()
      if TP.Members and TP.Members.ScanThresholdAlerts then
        TP.Members.ScanThresholdAlerts()
      end
      -- Soft UI refresh — scroll position is preserved in TP.UI.Refresh.
      -- Throttle so Forever roster spam doesn't thrash the panel mid-scroll.
      local now = (TP.Now and TP.Now()) or time()
      if not cache._uiAt or (now - cache._uiAt) >= 2 then
        cache._uiAt = now
        if TP.UI and TP.UI.Refresh then
          TP.UI.Refresh()
        end
      end
    elseif event == "PLAYER_GUILD_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
      TP.Roster.Request(true)
    end
  end)
  TP.After(1.5, function()
    TP.Roster.Request(true)
  end)
end

--- Ask the client for a roster refresh (throttled). Data arrives via GUILD_ROSTER_UPDATE.
function TP.Roster.Request(force)
  if not IsInGuild or not IsInGuild() then
    return
  end
  local now = (TP.Now and TP.Now()) or time()
  if not force and cache.pending then
    return
  end
  if not force and cache.at > 0 and (now - cache.at) < REQUEST_GAP then
    return
  end
  cache.pending = true
  if C_GuildInfo and C_GuildInfo.GuildRoster then
    pcall(C_GuildInfo.GuildRoster)
  elseif GuildRoster then
    pcall(GuildRoster)
  end
  -- If the event never fires (some builds), rebuild from whatever is currently available.
  TP.After(1.0, function()
    if cache.pending then
      rebuildCache()
    end
  end)
end

function TP.Roster.Refresh()
  TP.Roster.Request(false)
  -- Prefer cache; if empty, do a synchronous rebuild from current client data
  if #cache.members == 0 then
    rebuildCache()
  end
end

function TP.Roster.Members(opts)
  opts = opts or {}
  TP.Roster.Refresh()
  local me = TP.PlayerKey and TP.PlayerKey()
  local out = {}
  for _, m in ipairs(cache.members) do
    local skip = false
    if opts.excludeSelf and me and m.key == me then
      skip = true
    end
    if opts.onlineOnly and not m.online then
      skip = true
    end
    if not skip then
      table.insert(out, m)
    end
  end
  return out
end

function TP.Roster.Lookup(playerKey)
  if not playerKey or playerKey == "" then
    return nil
  end
  TP.Roster.Refresh()
  local key = fullKey(playerKey)
  local short = normalizeName(playerKey)
  return cache.byKey[key] or cache.byShort[short:lower()]
end

function TP.Roster.IsOnline(playerKey)
  local me = TP.PlayerKey and TP.PlayerKey()
  if me and playerKey then
    local a = fullKey(playerKey)
    if a == me or normalizeName(playerKey):lower() == normalizeName(me):lower() then
      return true
    end
  end
  local row = TP.Roster.Lookup(playerKey)
  return row and row.online or false
end

--- Safe map: missing keys are nil; use TP.Roster.MapOnline for boolean reads.
function TP.Roster.OnlineMap()
  TP.Roster.Refresh()
  local map = {}
  for _, m in ipairs(cache.members) do
    map[m.key] = m.online and true or false
    map[m.short] = map[m.key]
    map[m.short:lower()] = map[m.key]
  end
  return map
end

--- Boolean online check against a map (avoids `false or fallback` Lua pitfall).
function TP.Roster.MapOnline(onlineMap, playerKey)
  if not onlineMap or not playerKey then
    return TP.Roster.IsOnline(playerKey)
  end
  local key = fullKey(playerKey)
  local short = normalizeName(playerKey)
  if onlineMap[key] ~= nil then
    return onlineMap[key] and true or false
  end
  if onlineMap[short] ~= nil then
    return onlineMap[short] and true or false
  end
  if onlineMap[short:lower()] ~= nil then
    return onlineMap[short:lower()] and true or false
  end
  return TP.Roster.IsOnline(playerKey)
end

function TP.Roster.OnlineDot(playerKey, onlineMap)
  local on = TP.Roster.MapOnline(onlineMap, playerKey)
  if on then
    return "|cff55d46a●|r "
  end
  return "|cff666666●|r "
end

function TP.Roster.OnlineCount()
  TP.Roster.Refresh()
  local n = 0
  for _, m in ipairs(cache.members) do
    if m.online then
      n = n + 1
    end
  end
  return n, #cache.members
end

function TP.Roster.Class(playerKey)
  local row = TP.Roster.Lookup(playerKey)
  return row and row.class or nil
end

function TP.Roster.Colored(playerKey)
  if TP.Util and TP.Util.ColoredName then
    return TP.Util.ColoredName(playerKey, TP.Roster.Class(playerKey))
  end
  return TP.ShortName(playerKey)
end

function TP.Roster.GuildRank(playerKey)
  local row = TP.Roster.Lookup(playerKey)
  if row then
    return row.rankName, row.rankIndex
  end
  return nil, nil
end

function TP.Roster.FindKey(shortOrKey)
  local row = TP.Roster.Lookup(shortOrKey)
  if row then
    return row.key, row.short
  end
  return fullKey(shortOrKey), normalizeName(shortOrKey)
end

function TP.Roster.Whisper(playerKey, message)
  local short = normalizeName(playerKey)
  if not short or short == "" or short == "?" then
    return
  end
  if message and message ~= "" then
    SendChatMessage(message, "WHISPER", nil, short)
  elseif ChatFrame_SendTell then
    ChatFrame_SendTell(short)
  elseif ChatFrameUtil and ChatFrameUtil.SendTell then
    ChatFrameUtil.SendTell(short)
  else
    TP.Print("Whisper: /w " .. short)
  end
end

function TP.Roster.Announce(msg)
  if not IsInGuild() then
    return
  end
  msg = tostring(msg or ""):sub(1, 240)
  if msg == "" then
    return
  end
  SendChatMessage(msg, "GUILD")
end
