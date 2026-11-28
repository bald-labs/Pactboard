--[[ Guild group finder — dungeons, quests, and open-world content.

  Modes:
    lfm  — Looking For More (you have a group / starting one)
    lfg  — Looking For Group (you want to join)

  Kinds:
    dungeon — instance runs
    quest   — questing / quest chains
    open    — open world (farming, elites, world buffs, gathering, PvP, etc.)
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Groups = {}

local EXPIRE_SEC = 2 * 3600 -- auto-close after 2 hours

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

local function ensure()
  TP.EnsureDB()
  TP.db.groups = TP.db.groups or {}
end

local function isExpired(entry, now)
  now = now or TP.Now()
  local created = tonumber(entry.created) or 0
  return (now - created) > EXPIRE_SEC
end

function TP.Groups.Sweep()
  ensure()
  local now = TP.Now()
  local changed = false
  for _, g in ipairs(TP.db.groups) do
    if g.status == "open" and isExpired(g, now) then
      g.status = "closed"
      g.closedAt = now
      g.closeReason = "expired"
      changed = true
    end
  end
  return changed
end

function TP.Groups.List(opts)
  ensure()
  TP.Groups.Sweep()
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
  for i, row in ipairs(TP.db.groups) do
    if row.id == entry.id then
      TP.db.groups[i] = entry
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
  local need = tostring(opts.need or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 40)
  local note = tostring(opts.note or ""):sub(1, 100)
  ensure()

  -- One open listing per player — replace the old one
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
    note = note,
    poster = me,
    status = "open",
    created = TP.Now(),
  }
  table.insert(TP.db.groups, 1, entry)

  local line = string.format(
    "[Pactboard] %s %s · %s%s%s - /pact groups",
    TP.Groups.ModeLabel(mode),
    activity,
    mode == "lfg" and ("as " .. role) or (need ~= "" and ("need " .. need) or role),
    note ~= "" and (" · " .. note) or "",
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
      g.status = "closed"
      g.closedAt = TP.Now()
      g.closeReason = reason or "closed"
      TP.Print("Closed group listing: " .. tostring(g.activity))
      if TP.Comm and TP.Comm.BroadcastGroup then
        TP.Comm.BroadcastGroup(g)
      end
      if TP.UI then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Listing not found.")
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

function TP.Groups.Invite(id)
  local g = TP.Groups.Find(id)
  if not g then
    return
  end
  local short = TP.ShortName(g.poster)
  if InviteUnit then
    pcall(InviteUnit, short)
    TP.Print("Invited " .. short)
  elseif C_PartyInfo and C_PartyInfo.InviteUnit then
    pcall(C_PartyInfo.InviteUnit, short)
    TP.Print("Invited " .. short)
  else
    TP.Print("Invite: /invite " .. short)
  end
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
  elseif entry.need and entry.need ~= "" then
    table.insert(bits, "need " .. entry.need)
  end
  return table.concat(bits, " · ")
end
