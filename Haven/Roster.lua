--[[ Guild roster helpers for pickers — avoids typed-name typos. ]]

Haven = Haven or {}
local TP = Haven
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
  local meShort = me and TP.ShortName(me) or ""
  local out = {}
  local seen = {}
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, n do
    local name = GetGuildRosterInfo(i)
    if name and name ~= "" then
      local key = TP.NormalizeKey(name)
      local short = TP.ShortName(key)
      if key and not seen[key] then
        seen[key] = true
        local skip = false
        if opts.excludeSelf and me and key == me then
          skip = true
        end
        if opts.excludeShort and short == opts.excludeShort then
          skip = true
        end
        if not skip then
          table.insert(out, { key = key, short = short, label = short })
        end
      end
    end
  end
  table.sort(out, function(a, b)
    return a.short < b.short
  end)
  return out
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
