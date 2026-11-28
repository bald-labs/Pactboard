--[[ Guild invite requests for alts (anyone can post or fulfill).

  Your main is in the guild; the alt is not. Post the alt's name so any
  member with invite rights can GuildInvite them. Not the same as Atlas
  alt-linking (that requires the alt already in the guild).
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.AltInvite = {}

local EXPIRE_SEC = 2 * 86400

local function ensure()
  TP.EnsureDB()
  TP.db.altInvites = TP.db.altInvites or {}
  return TP.db.altInvites
end

local function samePlayer(a, b)
  if not a or not b then
    return false
  end
  if a == b then
    return true
  end
  local sa = (TP.ShortName(a) or ""):lower()
  local sb = (TP.ShortName(b) or ""):lower()
  return sa ~= "" and sa ~= "?" and sa == sb
end

local function cleanName(raw)
  raw = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
  raw = raw:gsub("^\"", ""):gsub("\"$", "")
  if raw == "" then
    return nil
  end
  -- Strip realm if pasted as Name-Realm; Forever invites use short/spaced name
  local short = raw:match("^([^%-]+)") or raw
  short = short:gsub("^%s+", ""):gsub("%s+$", "")
  if short == "" then
    return nil
  end
  return short
end

function TP.AltInvite.ExpireSeconds()
  return EXPIRE_SEC
end

function TP.AltInvite.Sweep()
  local list = ensure()
  local now = TP.Now()
  local keep = {}
  local changed = false
  for _, row in ipairs(list) do
    local age = now - (tonumber(row.created) or 0)
    if row.status == "open" and age > EXPIRE_SEC then
      row.status = "expired"
      changed = true
    end
    -- Keep recent done/expired briefly for sync; drop old noise
    if row.status == "open" or (row.created and age < EXPIRE_SEC * 2) then
      table.insert(keep, row)
    else
      changed = true
    end
  end
  TP.db.altInvites = keep
  return changed
end

function TP.AltInvite.List(opts)
  opts = opts or {}
  TP.AltInvite.Sweep()
  local out = {}
  for _, row in ipairs(ensure()) do
    local ok = true
    if opts.openOnly and row.status ~= "open" then
      ok = false
    end
    if opts.mine then
      local me = TP.PlayerKey()
      if not samePlayer(row.requester, me) then
        ok = false
      end
    end
    if ok then
      table.insert(out, row)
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

function TP.AltInvite.OpenCount()
  local n = 0
  for _, row in ipairs(TP.AltInvite.List({ openOnly = true })) do
    n = n + 1
  end
  return n
end

function TP.AltInvite.Find(id)
  for _, row in ipairs(ensure()) do
    if row.id == id then
      return row
    end
  end
  return nil
end

function TP.AltInvite.Upsert(entry)
  if not entry or not entry.id then
    return
  end
  ensure()
  for i, row in ipairs(TP.db.altInvites) do
    if row.id == entry.id then
      TP.db.altInvites[i] = entry
      return
    end
  end
  table.insert(TP.db.altInvites, 1, entry)
end

--- Send a WoW guild invite (try spaced + hyphenated Forever names).
function TP.AltInvite.GuildInvite(name)
  name = cleanName(name)
  if not name then
    return nil
  end
  local tried = { name }
  if name:find(" ", 1, true) then
    table.insert(tried, name:gsub("%s+", "-"))
  elseif name:find("-", 1, true) then
    table.insert(tried, name:gsub("%-", " "))
  end
  for _, n in ipairs(tried) do
    if GuildInvite then
      local ok = pcall(GuildInvite, n)
      if ok then
        return n
      end
    end
  end
  -- Fallback: print slash so the player can retry
  TP.Print("Try: /ginvite " .. name)
  return name
end

function TP.AltInvite.Request(altName, note)
  if not IsInGuild or not IsInGuild() then
    TP.Print("Join the guild first, then request an invite for your alt.")
    return nil
  end
  altName = cleanName(altName)
  if not altName then
    TP.Print("Usage: name of the alt to invite (must be online nearby / whisperable).")
    return nil
  end
  local me = TP.PlayerKey()
  local meShort = TP.ShortName(me)
  if meShort and meShort:lower() == altName:lower() then
    TP.Print("That's your current character — log the alt out here and request from your main.")
    return nil
  end
  -- Already in guild roster?
  if TP.Roster and TP.Roster.Lookup then
    local hit = TP.Roster.Lookup(altName)
    if hit then
      TP.Print(altName .. " is already on the guild roster. Link them in Atlas instead.")
      return nil
    end
  end
  ensure()
  -- Dedupe open requests for same alt by same requester
  for _, row in ipairs(TP.db.altInvites) do
    if row.status == "open" and samePlayer(row.requester, me) then
      local existing = (row.altName or ""):lower()
      if existing == altName:lower() then
        TP.Print("You already have an open invite request for " .. altName)
        return row
      end
    end
  end
  local entry = {
    id = TP.GenerateId("ginv"),
    status = "open",
    requester = me,
    altName = altName,
    note = tostring(note or ""):sub(1, 80),
    created = TP.Now(),
  }
  table.insert(TP.db.altInvites, 1, entry)
  TP.Print("Requested guild invite for |cffffd100" .. altName .. "|r — any member can Invite from Atlas.")
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Invite requested · " .. altName, 3.5)
  end
  if TP.Settings and TP.Settings.Get("announceGuild") and TP.Roster and TP.Roster.Announce then
    TP.Roster.Announce(
      string.format("[Pactboard] Need guild invite for %s (from %s) — /pact atlas", altName, meShort or "?")
    )
  end
  if TP.Comm and TP.Comm.BroadcastAltInvite then
    TP.Comm.BroadcastAltInvite(entry)
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return entry
end

function TP.AltInvite.Fulfill(id)
  local row = TP.AltInvite.Find(id)
  if not row or row.status ~= "open" then
    TP.Print("Invite request not found or already handled.")
    return
  end
  local me = TP.PlayerKey()
  local invited = TP.AltInvite.GuildInvite(row.altName)
  row.status = "invited"
  row.invitedBy = me
  row.invitedAt = TP.Now()
  TP.Print(
    string.format(
      "Guild invite sent to |cffffd100%s|r (for %s).",
      tostring(invited or row.altName),
      TP.ShortName(row.requester)
    )
  )
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Invited " .. tostring(row.altName), 3)
  end
  if row.requester and not samePlayer(row.requester, me) and TP.Roster and TP.Roster.Whisper then
    TP.Roster.Whisper(
      row.requester,
      string.format("[Pactboard] Invited your alt %s to the guild — have them accept.", row.altName)
    )
  end
  if TP.Comm and TP.Comm.BroadcastAltInvite then
    TP.Comm.BroadcastAltInvite(row)
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end

function TP.AltInvite.Cancel(id)
  local row = TP.AltInvite.Find(id)
  if not row then
    TP.Print("Invite request not found.")
    return
  end
  local me = TP.PlayerKey()
  local officer = (TP.CanManagePact and TP.CanManagePact()) or (TP.IsOfficer and TP.IsOfficer())
  if not samePlayer(row.requester, me) and not officer then
    TP.Print("Only the requester or an officer can cancel.")
    return
  end
  local alt = row.altName
  for i, r in ipairs(ensure()) do
    if r.id == id then
      table.remove(TP.db.altInvites, i)
      break
    end
  end
  TP.Print("Cancelled invite request for " .. tostring(alt))
  if TP.Comm and TP.Comm.BroadcastAltInviteDel then
    TP.Comm.BroadcastAltInviteDel(id)
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end
