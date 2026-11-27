--[[ Guild roster helpers for pickers — online status + whisper targets. ]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Roster = {}

function TP.Roster.Refresh()
  if C_GuildInfo and C_GuildInfo.GuildRoster then
    pcall(C_GuildInfo.GuildRoster)
  elseif GuildRoster then
    pcall(GuildRoster)
  end
end

function TP.Roster.Members(opts)
  opts = opts or {}
  TP.Roster.Refresh()
  local me = TP.PlayerKey()
  local out = {}
  local seen = {}
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, n do
    local name, _, _, level, _, _, _, _, isOnline, _, classFileName = GetGuildRosterInfo(i)
    if name and name ~= "" then
      local key = TP.NormalizeKey(name)
      local short = TP.ShortName(key)
      if key and not seen[key] then
        seen[key] = true
        local skip = false
        if opts.excludeSelf and me and key == me then
          skip = true
        end
        if opts.onlineOnly and not isOnline then
          skip = true
        end
        if not skip then
          table.insert(out, {
            key = key,
            short = short,
            label = short,
            online = isOnline and true or false,
            level = level or 0,
            class = classFileName,
          })
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.online ~= b.online then
      return a.online
    end
    return a.short < b.short
  end)
  return out
end

function TP.Roster.IsOnline(playerKey)
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  local short = TP.ShortName(playerKey)
  for _, m in ipairs(TP.Roster.Members()) do
    if m.key == playerKey or m.short == short then
      return m.online
    end
  end
  return false
end

--- One guild roster pass → { [playerKey]=bool, [short]=bool }
function TP.Roster.OnlineMap()
  local map = {}
  for _, m in ipairs(TP.Roster.Members()) do
    map[m.key] = m.online and true or false
    map[m.short] = map[m.key]
  end
  return map
end

function TP.Roster.OnlineDot(playerKey, onlineMap)
  local on
  if onlineMap then
    local key = TP.NormalizeKey(playerKey) or playerKey
    on = onlineMap[key] or onlineMap[TP.ShortName(key)]
  else
    on = TP.Roster.IsOnline(playerKey)
  end
  if on then
    return "|cff55d46a●|r "
  end
  return "|cff666666●|r "
end

function TP.Roster.Class(playerKey)
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  local short = TP.ShortName(playerKey)
  for _, m in ipairs(TP.Roster.Members()) do
    if m.key == playerKey or m.short == short then
      return m.class
    end
  end
  return nil
end

function TP.Roster.Colored(playerKey)
  if TP.Util and TP.Util.ColoredName then
    return TP.Util.ColoredName(playerKey, TP.Roster.Class(playerKey))
  end
  return TP.ShortName(playerKey)
end

function TP.Roster.GuildRank(playerKey)
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  local short = TP.ShortName(playerKey)
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, n do
    local name, rankName, rankIndex = GetGuildRosterInfo(i)
    if name then
      local key = TP.NormalizeKey(name)
      if key == playerKey or TP.ShortName(name) == short then
        return rankName, rankIndex
      end
    end
  end
  return nil, nil
end

function TP.Roster.FindKey(shortOrKey)
  local want = TP.NormalizeKey(shortOrKey) or shortOrKey
  local wantShort = TP.ShortName(want)
  for _, m in ipairs(TP.Roster.Members()) do
    if m.key == want or m.short:lower() == tostring(wantShort):lower() then
      return m.key, m.short
    end
  end
  return TP.NormalizeKey(shortOrKey), TP.ShortName(shortOrKey)
end

function TP.Roster.Whisper(playerKey, message)
  local short = TP.ShortName(playerKey)
  if not short or short == "?" then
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
