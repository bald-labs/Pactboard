--[[ Guild group finder - dungeons, quests, and open-world content.

  Modes:
    lfm  - Looking For More (you have a group / starting one)
    lfg  - Looking For Group (you want to join)

  Kinds:
    dungeon - instance runs
    quest   - questing / quest chains
    open    - open world (farming, elites, world buffs, gathering, PvP, etc.)

  LFM listings track Tank/Heal/DPS caps and who joined. Listings auto-close
  after 2 hours, or ~10 minutes after the poster goes offline.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Groups = {}

local EXPIRE_SEC = 2 * 3600
local POSTER_OFFLINE_SEC = 10 * 60

local DEFAULT_DUNGEONS = {
  "Ragefire Chasm",
  "Deadmines",
  "Wailing Caverns",
  "Shadowfang Keep",
  "Stockades",
  "Blackfathom Deeps",
  "Gnomeregan",
  "Razorfen Kraul",
  "Scarlet Monastery",
  "Razorfen Downs",
  "Uldaman",
  "Zul'Farrak",
  "Maraudon",
  "Temple of Atal'Hakkar",
  "Blackrock Depths",
  "Lower Blackrock Spire",
  "Upper Blackrock Spire",
  "Dire Maul",
  "Stratholme",
  "Scholomance",
  "Zul'Gurub",
  "Ruins of Ahn'Qiraj",
  "Molten Core",
  "Onyxia",
  "Blackwing Lair",
  "Temple of Ahn'Qiraj",
  "Naxxramas",
  "Other dungeon",
}

local DEFAULT_OPEN = {
  "Open world / leveling",
  "Elite quests",
  "World buffs",
  "Herb / ore run",
  "Skinning run",
  "Farming gold / mats",
  "PvP / world PvP",
  "Summon help",
  "Other open content",
}

local DEFAULT_QUESTS = {
  "Questing (any)",
  "Starter zone quests",
  "Class quests",
  "Dungeon quests",
  "Elite quest chain",
  "Other quests",
}

function TP.Groups.ExpireSeconds()
  return EXPIRE_SEC
end

function TP.Groups.PosterOfflineSeconds()
  return POSTER_OFFLINE_SEC
end

function TP.Groups.DungeonList()
  local p = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or {}
  return p.groupDungeons or DEFAULT_DUNGEONS
end

function TP.Groups.OpenList()
  local p = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or {}
  return p.groupOpen or DEFAULT_OPEN
end

function TP.Groups.QuestList()
  local p = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or {}
  return p.groupQuests or DEFAULT_QUESTS
end

function TP.Groups.ActivityOptions(kind)
  kind = kind or "dungeon"
  if kind == "quest" then
    return TP.Groups.QuestList()
  end
  if kind == "open" then
    return TP.Groups.OpenList()
  end
  return TP.Groups.DungeonList()
end

function TP.Groups.KindLabel(kind)
  if kind == "quest" then
    return "Quest"
  end
  if kind == "open" then
    return "Open"
  end
  return "Dungeon"
end

function TP.Groups.ModeLabel(mode)
  return mode == "lfg" and "LFG" or "LFM"
end

function TP.Groups.RoleLabel(role)
  role = tostring(role or "Any")
  if role == "Tank" or role == "Heal" or role == "DPS" or role == "Any" then
    return role
  end
  return "Any"
end

local function clampNeed(n, maxN)
  n = tonumber(n) or 0
  if n < 0 then
    n = 0
  end
  if maxN and n > maxN then
    n = maxN
  end
  return math.floor(n)
end

function TP.Groups.DefaultNeeds(kind, mode)
  if mode ~= "lfm" then
    return 0, 0, 0
  end
  if kind == "dungeon" then
    return 1, 1, 3
  end
  -- Quest / open: light defaults
  return 0, 0, 2
end

local function ensure()
  TP.EnsureDB()
  TP.db.groups = TP.db.groups or {}
end

local function isExpired(entry, now)
  now = now or TP.Now()
  local created = tonumber(entry.created) or 0
  return (now - created) > EXPIRE_SEC
end

local function normalizeJoined(entry)
  entry.joined = entry.joined or {}
  if type(entry.joined) ~= "table" then
    entry.joined = {}
  end
  -- Migrate array-like stored rows
  local out = {}
  for _, row in ipairs(entry.joined) do
    if type(row) == "table" and row.key then
      table.insert(out, {
        key = row.key,
        role = TP.Groups.RoleLabel(row.role),
        at = tonumber(row.at) or 0,
      })
    end
  end
  entry.joined = out
  return out
end

function TP.Groups.PackJoined(entry)
  local bits = {}
  for _, row in ipairs(normalizeJoined(entry)) do
    local short = (TP.DiscordName and TP.DiscordName(row.key)) or TP.ShortName(row.key)
    short = tostring(short or "?"):gsub("[%s;|]+", "-")
    local r = row.role == "Tank" and "T" or (row.role == "Heal" and "H" or "D")
    table.insert(bits, short .. ":" .. r)
  end
  return table.concat(bits, ",")
end

function TP.Groups.UnpackJoined(packed)
  local out = {}
  packed = tostring(packed or "")
  if packed == "" then
    return out
  end
  for token in string.gmatch(packed, "[^,]+") do
    local name, r = token:match("^([^:]+):([THD])$")
    if name and r then
      local role = r == "T" and "Tank" or (r == "H" and "Heal" or "DPS")
      local key = TP.NormalizeKey(name:gsub("%-", " ")) or name
      table.insert(out, { key = key, role = role, at = TP.Now() })
    end
  end
  return out
end

function TP.Groups.Filled(entry, role)
  local n = 0
  for _, row in ipairs(normalizeJoined(entry)) do
    if not role or row.role == role then
      n = n + 1
    end
  end
  return n
end

function TP.Groups.NeedFor(entry, role)
  if role == "Tank" then
    return clampNeed(entry.needTank, 2)
  end
  if role == "Heal" then
    return clampNeed(entry.needHeal, 2)
  end
  if role == "DPS" then
    return clampNeed(entry.needDps, 5)
  end
  return 0
end

function TP.Groups.SlotsOpen(entry, role)
  return math.max(0, TP.Groups.NeedFor(entry, role) - TP.Groups.Filled(entry, role))
end

function TP.Groups.SlotsLine(entry)
  if not entry or entry.mode ~= "lfm" then
    return ""
  end
  local bits = {}
  for _, role in ipairs({ "Tank", "Heal", "DPS" }) do
    local need = TP.Groups.NeedFor(entry, role)
    if need > 0 then
      table.insert(bits, string.format("%s %d/%d", role, TP.Groups.Filled(entry, role), need))
    end
  end
  if #bits == 0 then
    local filled = TP.Groups.Filled(entry)
    if filled > 0 then
      return filled .. " joined"
    end
    return entry.need and entry.need ~= "" and ("Need " .. entry.need) or "Open"
  end
  return table.concat(bits, " - ")
end

function TP.Groups.JoinedLine(entry)
  local bits = {}
  for _, row in ipairs(normalizeJoined(entry)) do
    table.insert(bits, TP.ShortName(row.key) .. " (" .. row.role .. ")")
  end
  return table.concat(bits, ", ")
end

function TP.Groups.FindJoin(entry, playerKey)
  playerKey = playerKey or TP.PlayerKey()
  if not playerKey then
    return nil
  end
  local short = (TP.ShortName(playerKey) or ""):lower()
  for i, row in ipairs(normalizeJoined(entry)) do
    if row.key == playerKey or (TP.ShortName(row.key) or ""):lower() == short then
      return row, i
    end
  end
  return nil
end

local function closeEntry(g, reason, silent)
  g.status = "closed"
  g.closedAt = TP.Now()
  g.closeReason = reason or "closed"
  if not silent then
    TP.Print("Closed group listing: " .. tostring(g.activity) .. (reason and (" (" .. reason .. ")") or ""))
  end
  if TP.Comm and TP.Comm.BroadcastGroup then
    TP.Comm.BroadcastGroup(g)
  end
end

local _lastSweepAt = 0

function TP.Groups.Sweep(force)
  ensure()
  local now = TP.Now()
  if not force and _lastSweepAt > 0 and (now - _lastSweepAt) < 15 then
    return false
  end
  _lastSweepAt = now
  local changed = false
  local onlineMap = (TP.Roster and TP.Roster.OnlineMap and TP.Roster.OnlineMap()) or {}
  for _, g in ipairs(TP.db.groups) do
    if g.status == "open" then
      if isExpired(g, now) then
        closeEntry(g, "expired", true)
        changed = true
      else
        local on = false
        if TP.Roster and TP.Roster.MapOnline then
          on = TP.Roster.MapOnline(onlineMap, g.poster) and true or false
        end
        if on then
          g.posterWasOnline = true
          g.posterSeenAt = now
        elseif g.posterWasOnline then
          local seen = tonumber(g.posterSeenAt) or tonumber(g.created) or now
          if (now - seen) >= POSTER_OFFLINE_SEC then
            closeEntry(g, "poster offline", true)
            changed = true
          end
        end
      end
    end
  end
  return changed
end

function TP.Groups.List(opts)
  ensure()
  TP.Groups.Sweep(false)
  opts = opts or {}
  local out = {}
  local me = TP.PlayerKey()
  for _, g in ipairs(TP.db.groups) do
    local ok = true
    if opts.openOnly and g.status ~= "open" then
      ok = false
    end
    if opts.mine and me and g.poster ~= me then
      ok = false
    end
    if opts.kind and opts.kind ~= "all" and g.kind ~= opts.kind then
      ok = false
    end
    if opts.mode and opts.mode ~= "all" and g.mode ~= opts.mode then
      ok = false
    end
    if ok then
      table.insert(out, g)
    end
  end
  table.sort(out, function(a, b)
    local ao = a.status == "open" and 1 or 0
    local bo = b.status == "open" and 1 or 0
    if ao ~= bo then
      return ao > bo
    end
    return (a.created or 0) > (b.created or 0)
  end)
  return out
end

function TP.Groups.OpenCount()
  local n = 0
  for _, g in ipairs(TP.Groups.List({ openOnly = true })) do
    n = n + 1
  end
  return n
end

function TP.Groups.Upsert(entry)
  if not entry or not entry.id then
    return
  end
  ensure()
  entry.needTank = clampNeed(entry.needTank, 2)
  entry.needHeal = clampNeed(entry.needHeal, 2)
  entry.needDps = clampNeed(entry.needDps, 5)
  normalizeJoined(entry)
  local prev = nil
  for _, row in ipairs(TP.db.groups) do
    if row.id == entry.id then
      prev = row
      break
    end
  end
  local me = TP.PlayerKey()
  local newJoins = {}
  if prev and me and prev.poster == me and entry.status == "open" then
    local oldMap = {}
    for _, j in ipairs(normalizeJoined(prev)) do
      oldMap[(TP.ShortName(j.key) or ""):lower()] = true
    end
    for _, j in ipairs(entry.joined or {}) do
      local sk = (TP.ShortName(j.key) or ""):lower()
      if sk ~= "" and not oldMap[sk] then
        table.insert(newJoins, j)
      end
    end
  end
  for i, row in ipairs(TP.db.groups) do
    if row.id == entry.id then
      TP.db.groups[i] = entry
      for _, j in ipairs(newJoins) do
        local name = TP.ShortName(j.key)
        TP.Print(
          string.format(
            "|cffffd100Groups:|r %s joined %s as %s - click Invite+.",
            name,
            tostring(entry.activity or "?"),
            tostring(j.role or "?")
          )
        )
        if TP.UI and TP.UI.Toast then
          TP.UI.Toast(name .. " joined - Invite+", 5)
        end
      end
      return
    end
  end
  table.insert(TP.db.groups, 1, entry)
end

function TP.Groups.Find(id)
  ensure()
  for _, g in ipairs(TP.db.groups) do
    if g.id == id then
      return g
    end
  end
  return nil
end

local function needLabel(needTank, needHeal, needDps)
  local bits = {}
  if needTank > 0 then
    table.insert(bits, needTank > 1 and (needTank .. " Tank") or "Tank")
  end
  if needHeal > 0 then
    table.insert(bits, needHeal > 1 and (needHeal .. " Heal") or "Heal")
  end
  if needDps > 0 then
    table.insert(bits, needDps .. " DPS")
  end
  return table.concat(bits, "/")
end

function TP.Groups.Post(opts)
  opts = opts or {}
  local kind = opts.kind or "dungeon"
  if kind ~= "dungeon" and kind ~= "quest" and kind ~= "open" then
    kind = "dungeon"
  end
  local mode = opts.mode == "lfg" and "lfg" or "lfm"
  local activity = tostring(opts.activity or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if activity == "" then
    TP.Print("Pick an activity (dungeon, quest, or open content).")
    return nil
  end
  activity = activity:sub(1, 80)
  local role = TP.Groups.RoleLabel(opts.role)
  local defT, defH, defD = TP.Groups.DefaultNeeds(kind, mode)
  local needTank = clampNeed(opts.needTank ~= nil and opts.needTank or defT, 2)
  local needHeal = clampNeed(opts.needHeal ~= nil and opts.needHeal or defH, 2)
  local needDps = clampNeed(opts.needDps ~= nil and opts.needDps or defD, 5)
  local need = tostring(opts.need or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 40)
  if need == "" and mode == "lfm" then
    need = needLabel(needTank, needHeal, needDps)
  end
  local note = tostring(opts.note or ""):sub(1, 100)
  ensure()

  local me = TP.PlayerKey()
  for _, g in ipairs(TP.db.groups) do
    if g.poster == me and g.status == "open" then
      g.status = "closed"
      g.closedAt = TP.Now()
      g.closeReason = "replaced"
      if TP.Comm and TP.Comm.BroadcastGroup then
        TP.Comm.BroadcastGroup(g)
      end
    end
  end

  local entry = {
    id = TP.GenerateId("grp"),
    kind = kind,
    mode = mode,
    activity = activity,
    role = role,
    need = need,
    needTank = needTank,
    needHeal = needHeal,
    needDps = needDps,
    note = note,
    poster = me,
    status = "open",
    created = TP.Now(),
    joined = {},
    posterWasOnline = true,
    posterSeenAt = TP.Now(),
  }
  table.insert(TP.db.groups, 1, entry)

  local line = string.format(
    "[Pactboard] %s %s - %s%s%s - /pact groups",
    TP.Groups.ModeLabel(mode),
    activity,
    mode == "lfg" and ("as " .. role) or (need ~= "" and ("need " .. need) or role),
    note ~= "" and (" - " .. note) or "",
    ""
  )
  TP.Print(
    string.format(
      "Posted %s %s: %s",
      TP.Groups.ModeLabel(mode),
      TP.Groups.KindLabel(kind),
      activity
    )
  )
  if TP.Settings and TP.Settings.Get("announceGuild") and TP.Roster and TP.Roster.Announce then
    TP.Roster.Announce(line:sub(1, 240))
  end
  if TP.Comm and TP.Comm.BroadcastGroup then
    TP.Comm.BroadcastGroup(entry)
  end
  if TP.Discord and TP.Discord.Group then
    TP.Discord.Group(entry)
  end
  if TP.Doctor and TP.Doctor.MarkLive then
    TP.Doctor.MarkLive("groups")
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return entry
end

function TP.Groups.Close(id, reason)
  ensure()
  local me = TP.PlayerKey()
  for _, g in ipairs(TP.db.groups) do
    if g.id == id then
      if g.poster ~= me and not (TP.IsOfficer and TP.IsOfficer()) then
        TP.Print("Only the poster or an officer can close this listing.")
        return
      end
      closeEntry(g, reason or "closed", false)
      if TP.UI then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Listing not found.")
end

function TP.Groups.Join(id, role)
  local g = TP.Groups.Find(id)
  if not g or g.status ~= "open" then
    TP.Print("Listing not open.")
    return nil
  end
  if g.mode ~= "lfm" then
    TP.Print("Join is for LFM listings. Whisper or Invite an LFG post instead.")
    return nil
  end
  local me = TP.PlayerKey()
  if not me then
    return nil
  end
  if g.poster == me then
    TP.Print("That's your listing.")
    return nil
  end
  role = TP.Groups.RoleLabel(role)
  if role == "Any" then
    -- Pick first open role
    for _, r in ipairs({ "Tank", "Heal", "DPS" }) do
      if TP.Groups.SlotsOpen(g, r) > 0 then
        role = r
        break
      end
    end
  end
  if role == "Any" or TP.Groups.SlotsOpen(g, role) <= 0 then
    TP.Print("No open " .. tostring(role) .. " slots on this listing.")
    return nil
  end
  local existing = TP.Groups.FindJoin(g, me)
  if existing then
    existing.role = role
    existing.at = TP.Now()
  else
    normalizeJoined(g)
    table.insert(g.joined, { key = me, role = role, at = TP.Now() })
  end
  TP.Print("Joined " .. tostring(g.activity) .. " as " .. role)
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Joined - poster notified", 3)
  end
  if TP.Doctor and TP.Doctor.MarkLive then
    TP.Doctor.MarkLive("groups")
  end
  if TP.Comm and TP.Comm.BroadcastGroup then
    TP.Comm.BroadcastGroup(g)
  end
  if TP.Roster and TP.Roster.Whisper then
    TP.Roster.Whisper(
      g.poster,
      string.format("Pactboard: I joined your %s as %s - Invite+ when ready", g.activity, role)
    )
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return g
end

function TP.Groups.Leave(id)
  local g = TP.Groups.Find(id)
  if not g then
    return
  end
  local me = TP.PlayerKey()
  local row, idx = TP.Groups.FindJoin(g, me)
  if not idx then
    TP.Print("You are not on this listing.")
    return
  end
  table.remove(g.joined, idx)
  TP.Print("Left " .. tostring(g.activity))
  if TP.Comm and TP.Comm.BroadcastGroup then
    TP.Comm.BroadcastGroup(g)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Groups.Whisper(id)
  local g = TP.Groups.Find(id)
  if not g then
    return
  end
  local msg
  if g.mode == "lfg" then
    msg = string.format("Pactboard: I can take you for %s", g.activity)
  else
    msg = string.format("Pactboard: invite for %s?", g.activity)
  end
  if TP.Roster and TP.Roster.Whisper then
    TP.Roster.Whisper(g.poster, msg)
  end
end

function TP.Groups.Invite(id, who)
  local g = TP.Groups.Find(id)
  if not g then
    return
  end
  local target = who or g.poster
  local short = (TP.InviteUnit and TP.InviteUnit(target)) or TP.ShortName(target)
  if short and short ~= "?" then
    TP.Print("Invited " .. short)
  else
    TP.Print("Invite: /invite " .. tostring(TP.ShortName(target)))
  end
end

function TP.Groups.InviteJoined(id)
  local g = TP.Groups.Find(id)
  if not g then
    return
  end
  local me = TP.PlayerKey()
  if g.poster ~= me and not (TP.IsOfficer and TP.IsOfficer()) then
    TP.Print("Only the poster can mass-invite joiners.")
    return
  end
  local n = 0
  for _, row in ipairs(normalizeJoined(g)) do
    if TP.InviteUnit then
      TP.InviteUnit(row.key)
    end
    n = n + 1
  end
  if n > 0 and TP.Doctor and TP.Doctor.MarkLive then
    TP.Doctor.MarkLive("groups")
  end
  TP.Print(n > 0 and ("Invited " .. n .. " joiner(s).") or "Nobody has joined yet.")
end

function TP.Groups.Summary(entry)
  if not entry then
    return "?"
  end
  local bits = {
    TP.Groups.ModeLabel(entry.mode),
    TP.Groups.KindLabel(entry.kind),
    entry.activity or "?",
  }
  if entry.mode == "lfg" then
    table.insert(bits, "as " .. TP.Groups.RoleLabel(entry.role))
  else
    local slots = TP.Groups.SlotsLine(entry)
    if slots ~= "" then
      table.insert(bits, slots)
    elseif entry.need and entry.need ~= "" then
      table.insert(bits, "need " .. entry.need)
    end
  end
  return table.concat(bits, " - ")
end
