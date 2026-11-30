--[[ Guild roster helpers - online status, whispers, pickers.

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
  presence = {}, -- [short lower] = lastSeenAt (guild chat / party)
  at = 0,
  pending = false,
  hooked = false,
}

local REQUEST_GAP = 20 -- seconds between GuildRoster() calls
local REBUILD_COALESCE = 1.0 -- merge bursty GUILD_ROSTER_UPDATE into one pass
local SWEEP_GAP = 90 -- Groups.Sweep during rebuilds
local FULL_REBUILD_GAP = 300 -- force a deep rebuild at most this often
local OFFLINE_SEC_GAP = 600 -- GetGuildRosterLastOnline is expensive - rare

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
  if TP.ShortName then
    local short = TP.ShortName(name)
    if short and short ~= "?" then
      return short
    end
  end
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  return name
end

local function fullKey(name)
  name = tostring(name or ""):gsub("%-+$", ""):gsub("%s+$", "")
  if name == "" then
    return nil
  end
  if name:find("-", 1, true) then
    return name
  end
  return name .. "-" .. realmSuffix()
end

--- Coerce a GetGuildRosterInfo slot into true/false/nil (unknown).
local function coerceOnlineFlag(v)
  if type(v) == "boolean" then
    return v
  end
  if v == 1 or v == "1" then
    return true
  end
  if v == 0 or v == "0" then
    return false
  end
  if type(v) == "string" then
    local s = v:lower()
    if s == "online" or s == "true" then
      return true
    end
    if s == "offline" or s == "false" then
      return false
    end
  end
  return nil
end

--- Classic/Forever keep last zone even when offline. Never treat a real zone
--- name as proof of being online - only an explicit Offline string is useful.
local function zoneSaysOffline(zone)
  local z = tostring(zone or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  return z == "offline" or z == "<offline>"
end

--- Forever/Classic return layouts vary. Classic:
--- name, rankName, rankIndex, level, classDisplay, zone, note, officerNote, isOnline, status, classFileName
local function parseRosterRow(i)
  local a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14 =
    GetGuildRosterInfo(i)
  if not a1 or a1 == "" then
    return nil
  end

  local name = a1
  local level = tonumber(a4) or 0
  local zone = a6
  local classFile = a11
  if type(classFile) ~= "string" or classFile == "" then
    if type(a5) == "string" and a5:match("^[A-Z_]+$") then
      classFile = a5
    end
  end

  local online = nil
  -- Prefer an explicit boolean in the isOnline slot (9). Do not scan a14
  -- (isMobile) first - a false there is not the same as roster offline.
  if type(a9) == "boolean" then
    online = a9
  elseif type(a10) == "boolean" and type(a9) == "number" and a9 >= 0 and a9 <= 3 then
    -- status in 9, isOnline in 10
    online = a10
  elseif type(a10) == "boolean" then
    online = a10
  else
    online = coerceOnlineFlag(a9)
    if online == nil then
      online = coerceOnlineFlag(a10)
    end
  end
  -- Only use zone when the API returned no usable online flag, and only as
  -- a negative signal (explicit Offline). Last-zone names stay when offline.
  if online == nil and zoneSaysOffline(zone) then
    online = false
  end
  if online == nil then
    online = false
  end
  if online == true and zoneSaysOffline(zone) then
    online = false
  end

  local key = fullKey(name)
  local short = normalizeName(name)

  -- Guild/party chat presence can lift a stale offline for a short window only.
  local presence = cache.presence and cache.presence[short:lower()]
  local now = (TP.Now and TP.Now()) or time()
  if (not online) and presence and (now - presence) < 120 then
    online = true
  end

  -- GetGuildRosterLastOnline is expensive - only on full rebuilds (wantOfflineSec).
  local offlineSec = nil
  if cache._wantOfflineSec and not online and GetGuildRosterLastOnline then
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
    zone = zone,
    offlineSec = offlineSec,
  }
end

--- Cheap login/logout path: flip online flags in place when the roster set is unchanged.
--- Returns "diff" | "full" | "busy"
local function applyPresenceDiff()
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  local cached = cache.members
  if not cached or #cached == 0 or n == 0 then
    return "full"
  end
  -- Do not require n == #cached: duplicate/empty slots make those counts diverge.

  local now = (TP.Now and TP.Now()) or time()
  local changed = 0
  local seen = {}
  for i = 1, n do
    local name, _, _, _, _, zone, _, _, a9, a10 = GetGuildRosterInfo(i)
    if name and name ~= "" then
      local key = fullKey(name)
      local row = cache.byKey and cache.byKey[key]
      if not row then
        -- New/renamed key we don't have - need a full rebuild
        return "full"
      end
      if seen[key] then
        -- duplicate slot; ignore
      else
        seen[key] = true
        local online = nil
        if type(a9) == "boolean" then
          online = a9
        elseif type(a10) == "boolean" then
          online = a10
        else
          online = coerceOnlineFlag(a9)
          if online == nil then
            online = coerceOnlineFlag(a10)
          end
        end
        if online == nil and zoneSaysOffline(zone) then
          online = false
        end
        if online == nil then
          online = false
        end
        if online == true and zoneSaysOffline(zone) then
          online = false
        end
        local presence = cache.presence and cache.presence[row.short:lower()]
        if (not online) and presence and (now - presence) < 120 then
          online = true
        end
        if row.online ~= online then
          row.online = online
          changed = changed + 1
          if TP.Members and TP.Members.IngestRosterRow then
            TP.Members.IngestRosterRow({
              key = row.key,
              short = row.short,
              online = online,
              level = row.level,
              class = row.class,
              rankName = row.rankName,
              rankIndex = row.rankIndex,
            })
          end
        end
      end
    end
  end

  -- Accept as a presence diff if we resolved most slots. Exact count mismatches
  -- (empty API slots, stale cache rows) used to force a full rebuild every login.
  local matched = 0
  for _ in pairs(seen) do
    matched = matched + 1
  end
  if matched < 1 then
    return "full"
  end
  if #cached > 8 and matched < math.floor(#cached * 0.8) then
    return "full" -- many members left / roster reshaped
  end

  local me = TP.PlayerKey and TP.PlayerKey()
  if me and cache.byKey and cache.byKey[me] then
    cache.byKey[me].online = true
  end

  -- Skip sort on tiny presence storms - order is cosmetic for OnlineMap lookups
  if changed > 0 and changed <= 3 then
    -- leave order; IsOnline uses byKey
  elseif changed > 0 then
    table.sort(cached, function(a, b)
      if a.online ~= b.online then
        return a.online
      end
      return a.short < b.short
    end)
  end
  cache.at = now
  cache.pending = false
  cache._lastDiffAt = now
  cache._presenceOnly = true
  if TP.Roster.ExportSnapshot then
    pcall(TP.Roster.ExportSnapshot)
  end
  return "diff"
end

local function rebuildCache(forceFull)
  if cache._rebuilding then
    cache._rebuildAgain = true
    return
  end
  cache._rebuilding = true
  cache._rebuildAgain = false

  local now = (TP.Now and TP.Now()) or time()
  local canDiff = not forceFull
    and cache.members
    and #cache.members > 0
    and cache._fullAt
    and (now - cache._fullAt) < FULL_REBUILD_GAP

  if canDiff then
    local mode = applyPresenceDiff()
    if mode == "diff" then
      cache._rebuilding = false
      if cache._rebuildAgain then
        cache._rebuildAgain = false
        if TP.After then
          TP.After(REBUILD_COALESCE, function()
            rebuildCache(false)
          end)
        end
      end
      return
    end
  end

  local wantOffline = forceFull
    or not cache._offlineAt
    or (now - (cache._offlineAt or 0)) >= OFFLINE_SEC_GAP
  cache._wantOfflineSec = wantOffline and true or false
  local out = {}
  local byKey, byShort = {}, {}
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  -- First full roster pass seeds tenure for everyone - not "newcomers".
  if TP.EnsureDB then
    TP.EnsureDB()
  end
  local seeding = TP.db and not TP.db.membersBootstrapped
  if TP.db then
    TP.db._rosterSeeding = seeding and true or nil
  end
  for i = 1, n do
    local row = parseRosterRow(i)
    if row and row.key and not byKey[row.key] then
      byKey[row.key] = row
      byShort[row.short:lower()] = row
      if TP.FoldName then
        local fold = TP.FoldName(row.key)
        if fold ~= "" then
          byShort[fold] = row
        end
      end
      table.insert(out, row)
      if TP.Members and TP.Members.IngestRosterRow then
        TP.Members.IngestRosterRow(row)
      end
    end
  end
  cache._wantOfflineSec = false
  if wantOffline then
    cache._offlineAt = now
  end
  if TP.db then
    TP.db._rosterSeeding = nil
    if seeding or not TP.db.membersBootstrapped then
      TP.db.membersBootstrapped = true
    end
  end
  -- Player is always online to themselves even if roster lag says otherwise.
  -- Only inject when already on the guild roster - never invent unguilded alts
  -- (that made "Bald Magus" look tracked/online before /ginvite).
  local me = TP.PlayerKey and TP.PlayerKey()
  if me then
    local short = normalizeName(me)
    local fold = (TP.FoldName and TP.FoldName(me) or short:lower())
    local row = byKey[me] or byShort[short:lower()] or byShort[fold]
    if row then
      row.online = true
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
  cache.at = now
  cache._fullAt = now
  cache._presenceOnly = false
  cache.pending = false
  cache._rebuilding = false

  -- Feed Discord bridge (!pact roster) — throttled inside ExportSnapshot
  if TP.Roster.ExportSnapshot then
    pcall(TP.Roster.ExportSnapshot)
  end

  -- Throttle Groups.Sweep - OnlineMap must not Request GuildRoster during rebuild
  if TP.Groups and TP.Groups.Sweep and (not cache._sweepAt or (now - cache._sweepAt) >= SWEEP_GAP) then
    cache._sweepAt = now
    TP.Groups.Sweep()
  end

  if cache._rebuildAgain then
    cache._rebuildAgain = false
    if TP.After then
      TP.After(REBUILD_COALESCE, function()
        rebuildCache(false)
      end)
    else
      rebuildCache(false)
    end
  end
end

--- Read cache only. Never calls GuildRoster() - safe during paint / rebuild / scans.
local function ensureCache()
  if #cache.members == 0 and not cache._rebuilding then
    rebuildCache(true)
  end
end

local function scheduleRebuild()
  if cache._rebuildQueued then
    return
  end
  cache._rebuildQueued = true
  local delay = REBUILD_COALESCE
  if TP.After then
    TP.After(delay, function()
      cache._rebuildQueued = false
      rebuildCache(false)
      local now = (TP.Now and TP.Now()) or time()
      -- Presence-only diffs: skip officer threshold scans entirely
      if not cache._presenceOnly and TP.Members and TP.Members.ScanThresholdAlerts then
        TP.Members.ScanThresholdAlerts()
      end
      if TP.UI and TP.UI.OnRosterUpdated then
        TP.UI.OnRosterUpdated(now, cache._presenceOnly and true or false)
      end
    end)
  else
    cache._rebuildQueued = false
    rebuildCache(false)
  end
end

--- Mark someone online from live activity (guild chat / party) when roster lag lies.
function TP.Roster.MarkPresent(playerKey)
  local short = normalizeName(playerKey)
  if not short or short == "" then
    return
  end
  local now = (TP.Now and TP.Now()) or time()
  cache.presence = cache.presence or {}
  cache.presence[short:lower()] = now
  local row = cache.byShort[short:lower()]
  if not row and cache.byKey then
    row = cache.byKey[fullKey(playerKey)]
  end
  if row and not row.online then
    row.online = true
    if TP.Members and TP.Members.IngestRosterRow then
      TP.Members.IngestRosterRow(row)
    end
  end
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
  f:RegisterEvent("CHAT_MSG_GUILD")
  f:RegisterEvent("CHAT_MSG_OFFICER")
  f:RegisterEvent("CHAT_MSG_PARTY")
  f:RegisterEvent("CHAT_MSG_PARTY_LEADER")
  f:RegisterEvent("CHAT_MSG_RAID")
  f:RegisterEvent("CHAT_MSG_RAID_LEADER")
  f:RegisterEvent("GROUP_ROSTER_UPDATE")
  f:SetScript("OnEvent", function(_, event, ...)
    if event == "GUILD_ROSTER_UPDATE" then
      -- Coalesce: login/logout storms fire many updates in a row
      scheduleRebuild()
    elseif event == "PLAYER_GUILD_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
      TP.Roster.Request(true)
    elseif event == "GROUP_ROSTER_UPDATE" then
      local n = GetNumGroupMembers and GetNumGroupMembers() or 0
      local raid = IsInRaid and IsInRaid()
      for i = 1, n do
        local unit = raid and ("raid" .. i) or ((i == n and "player") or ("party" .. i))
        local uname = UnitName and UnitName(unit)
        if uname and uname ~= "" then
          TP.Roster.MarkPresent(uname)
        end
      end
    else
      local _, sender = ...
      if sender and sender ~= "" then
        TP.Roster.MarkPresent(sender)
      end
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
  -- Never request while we are already rebuilding from a previous update
  if cache._rebuilding then
    return
  end
  cache.pending = true
  if C_GuildInfo and C_GuildInfo.GuildRoster then
    pcall(C_GuildInfo.GuildRoster)
  elseif GuildRoster then
    pcall(GuildRoster)
  end
  -- If the event never fires (some builds), rebuild from whatever is currently available.
  TP.After(1.25, function()
    if cache.pending then
      scheduleRebuild()
    end
  end)
end

--- Cache-only refresh. Does NOT call GuildRoster() - safe from UI paint and scans.
function TP.Roster.Refresh()
  ensureCache()
end

function TP.Roster.CacheAt()
  return cache.at or 0
end

function TP.Roster.PresenceOnly()
  return cache._presenceOnly and true or false
end

function TP.Roster.Members(opts)
  opts = opts or {}
  ensureCache()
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

--- Alias used by Lead tenure UI and older call sites.
function TP.Roster.List(opts)
  return TP.Roster.Members(opts)
end

function TP.Roster.Lookup(playerKey)
  if not playerKey or playerKey == "" then
    return nil
  end
  ensureCache()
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
  local short = normalizeName(playerKey)
  local now = (TP.Now and TP.Now()) or time()
  local presence = cache.presence and cache.presence[short:lower()]
  if presence and (now - presence) < 120 then
    return true
  end
  local row = TP.Roster.Lookup(playerKey)
  return row and row.online or false
end

--- Safe map: missing keys are nil; use TP.Roster.MapOnline for boolean reads.
--- Cache-only - never triggers GuildRoster (prevents login/logout lag loops).
function TP.Roster.OnlineMap()
  ensureCache()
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
    return "|cff55d46a+|r "
  end
  return "|cff666666-|r "
end

function TP.Roster.OnlineCount()
  ensureCache()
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
  local short = (TP.ChatName and TP.ChatName(playerKey)) or normalizeName(playerKey)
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

local lastExportAt = 0
local lastExportHash = ""
local EXPORT_GAP = 45

local function escField(s)
  s = tostring(s or ""):gsub("[\t\r\n|]", " ")
  return s
end

local function writeRosterDropFile(payload)
  if not payload or payload == "" then
    return false, "empty"
  end
  -- Forever often uses Addons (lowercase). Try both + relative variants.
  local paths = {
    "Interface\\AddOns\\Pactboard\\RosterDrop.lua",
    "Interface\\Addons\\Pactboard\\RosterDrop.lua",
    "Interface/AddOns/Pactboard/RosterDrop.lua",
    "Interface/Addons/Pactboard/RosterDrop.lua",
  }
  if not io or not io.open then
    return false, "io-disabled"
  end
  for _, p in ipairs(paths) do
    local f = io.open(p, "w")
    if f then
      local okWrite = pcall(function()
        f:write(payload)
        f:close()
      end)
      if okWrite then
        return true, p
      end
    end
  end
  return false, "open-failed"
end

--- Compact roster snapshot for the Discord bridge (!pact roster / !pact who).
--- Writes TP.db.rosterExport (needs /reload to hit disk) and RosterDrop.lua when io works.
--- Returns: ok, count, filePathOrReason
function TP.Roster.ExportSnapshot(opts)
  opts = opts or {}
  if not cache._rebuilding then
    ensureCache()
  end
  local now = (TP.Now and TP.Now()) or time()
  if not opts.force and lastExportAt > 0 and (now - lastExportAt) < EXPORT_GAP then
    return false, 0, "throttled"
  end
  if TP.EnsureDB then
    TP.EnsureDB()
  end
  if #(cache.members or {}) == 0 then
    if TP.Roster.Request then
      TP.Roster.Request(true)
    end
    return false, 0, "roster-empty"
  end
  local guild = (GetGuildInfo and GetGuildInfo("player")) or ""
  local lines = {}
  for _, m in ipairs(cache.members or {}) do
    local tags, alts, linked = "", "", "0"
    if TP.db and TP.db.persons then
      local personKey = (TP.PersonKeyForPlayer and TP.PersonKeyForPlayer(m.key)) or m.key
      local pdata = TP.db.persons[personKey] or TP.db.persons[m.key]
      if not pdata and TP.Atlas and TP.Atlas.FindMain then
        local main = TP.Atlas.FindMain(m.key)
        if main then
          pdata = TP.db.persons[main]
        end
      end
      if pdata then
        tags = tostring(pdata.tags or "")
        if type(pdata.alts) == "table" then
          local bits = {}
          for _, a in ipairs(pdata.alts) do
            local sn = (TP.ShortName and TP.ShortName(a)) or tostring(a)
            if sn and sn ~= "" and sn ~= "?" then
              table.insert(bits, sn)
            end
          end
          alts = table.concat(bits, ",")
        end
      end
    end
    if TP.Discord and TP.Discord.IsLinked and TP.Discord.IsLinked(m.key) then
      linked = "1"
    end
    table.insert(
      lines,
      table.concat({
        escField(m.short or m.label or ""),
        tostring(tonumber(m.level) or 0),
        escField(m.class or ""),
        escField(m.rankName or ""),
        m.online and "1" or "0",
        escField(m.zone or ""),
        escField(tags),
        linked,
        escField(alts),
      }, "\t")
    )
  end
  local body = table.concat(lines, "\n")
  local hash = tostring(#lines) .. ":" .. tostring(#body) .. ":" .. (lines[1] or "")
  if not opts.force and hash == lastExportHash and (now - lastExportAt) < 300 then
    return false, #lines, "unchanged"
  end
  lastExportAt = now
  lastExportHash = hash
  TP.db.rosterExport = {
    at = now,
    guild = guild,
    count = #lines,
    body = body,
  }

  -- Prefer quoted string (no long-bracket issues). Escape for Lua.
  local bodyEsc = body:gsub("\\", "\\\\"):gsub("\"", '\\"'):gsub("\r", ""):gsub("\n", "\\n"):gsub("\t", "\\t")
  local payload = table.concat({
    "-- Auto-written by Pactboard roster export — do not edit",
    "PactboardRosterDropAt = " .. tostring(now),
    'PactboardRosterGuild = "' .. escField(guild):gsub('"', "") .. '"',
    "PactboardRosterCount = " .. tostring(#lines),
    'PactboardRosterBody = "' .. bodyEsc .. '"',
    "",
  }, "\n")

  local wrote, where = writeRosterDropFile(payload)
  return true, #lines, wrote and where or ("sv-only:" .. tostring(where))
end
