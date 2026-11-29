--[[ Guild invite requests for alts (anyone can fulfill).

  Primary path: Discord - while on the alt (or phone), paste:
    !pact invite CharacterName
  in #get-verified (or inviteChannelId). The companion bot pings the guild;
  online members Invite from Atlas or /ginvite.

  Optional: from your main in-game, Atlas still accepts a request (mirrors to Discord).
  Not the same as Atlas alt-linking (that needs the alt already in the guild).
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

--- Upsert an open invite and push it to the guild so every Atlas sees it.
function TP.AltInvite.SeedOpen(entry, opts)
  opts = opts or {}
  if not entry or not entry.altName then
    return nil
  end
  local altName = cleanName(entry.altName)
  if not altName then
    return nil
  end
  local id = tostring(entry.id or ("ginv-d-" .. altName:lower():gsub("%s+", "-") .. "-" .. tostring(TP.Now())))
  local existing = TP.AltInvite.Find(id)
  if existing then
    if existing.status == "open" and entry.note and entry.note ~= "" then
      existing.note = tostring(entry.note)
    end
    return existing
  end
  -- Dedupe by open alt name (any requester)
  for _, row in ipairs(ensure()) do
    if row.status == "open" and (row.altName or ""):lower() == altName:lower() then
      return row
    end
  end
  local seeded = {
    id = id,
    status = "open",
    requester = entry.requester or "Discord",
    altName = altName,
    note = tostring(entry.note or "via Discord"),
    created = tonumber(entry.created) or TP.Now(),
    fromDiscord = entry.fromDiscord ~= false,
  }
  TP.AltInvite.Upsert(seeded)
  if opts.broadcast ~= false and TP.Comm and TP.Comm.BroadcastAltInvite then
    TP.Comm.BroadcastAltInvite(seeded)
  end
  return seeded
end

local lastDropAt = 0

--- Ingest a table of open Discord invites (from SV or InviteDrop.lua).
function TP.AltInvite.IngestTable(incoming, source)
  if type(incoming) ~= "table" then
    return 0
  end
  local n = 0
  for id, row in pairs(incoming) do
    if type(row) == "table" and (row.status or "open") == "open" and row.altName then
      local key = tostring(row.id or id)
      local before = TP.AltInvite.Find(key)
      local seeded = TP.AltInvite.SeedOpen({
        id = key,
        requester = row.requester or "Discord",
        altName = tostring(row.altName),
        note = tostring(row.note or ("via " .. (source or "Discord"))),
        created = tonumber(row.created) or TP.Now(),
        fromDiscord = true,
      })
      if seeded and not before then
        n = n + 1
      end
    end
  end
  return n
end

--- Pull open requests written by the Discord companion into SavedVariables.
function TP.AltInvite.IngestDiscord()
  TP.EnsureDB()
  return TP.AltInvite.IngestTable(TP.db.discordAltInvites, "Discord SV")
end

function TP.AltInvite.TryReadDropFromDisk()
  local body = nil
  if type(_G.ReadFile) == "function" then
    local ok, data = pcall(_G.ReadFile, "Interface/AddOns/Pactboard/InviteDrop.lua")
    if ok and type(data) == "string" and #data > 20 then
      body = data
    end
  end
  if not body and io and io.open then
    local ok, f = pcall(io.open, "Interface\\AddOns\\Pactboard\\InviteDrop.lua", "r")
    if ok and f then
      local ok2, data = pcall(function()
        return f:read("*a")
      end)
      pcall(function()
        f:close()
      end)
      if ok2 and type(data) == "string" and #data > 20 then
        body = data
      end
    end
  end
  if not body or not loadstring then
    return 0
  end
  local at = tonumber(body:match("PactboardInviteDropAt%s*=%s*(%d+)")) or 0
  if at > 0 and at <= lastDropAt then
    return 0
  end
  local fn = loadstring(body)
  if not fn then
    return 0
  end
  local env = {}
  if setfenv then
    setfenv(fn, env)
  end
  local ok = pcall(fn)
  if not ok then
    return 0
  end
  local drop = env.PactboardInviteDrop or _G.PactboardInviteDrop
  if type(drop) ~= "table" then
    return 0
  end
  _G.PactboardInviteDrop = drop
  _G.PactboardInviteDropAt = env.PactboardInviteDropAt or at
  if at > 0 then
    lastDropAt = at
  end
  return TP.AltInvite.IngestTable(drop, "Discord drop")
end

--- Pull InviteDrop.lua (companion writes into Interface/AddOns/Pactboard/).
function TP.AltInvite.IngestDrop()
  local n = 0
  local drop = _G.PactboardInviteDrop
  local at = tonumber(_G.PactboardInviteDropAt) or 0
  if type(drop) == "table" then
    n = n + TP.AltInvite.IngestTable(drop, "Discord drop")
  end
  n = n + (TP.AltInvite.TryReadDropFromDisk() or 0)
  if at > 0 then
    lastDropAt = math.max(lastDropAt, at)
  end
  return n
end

--- Login / Atlas / timer entry point.
function TP.AltInvite.Pull()
  local n = 0
  n = n + (TP.AltInvite.IngestDiscord() or 0)
  n = n + (TP.AltInvite.IngestDrop() or 0)
  if n > 0 then
    TP.Print(string.format("%d Discord alt invite(s) - |cffffd100/pact atlas|r to Invite", n))
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast(n .. " alt invite(s) on Atlas", 4)
    end
    if TP.UI and TP.UI.Refresh then
      TP.UI.Refresh()
    end
    if TP.UI and TP.UI.UpdateAttentionBadge then
      TP.UI.UpdateAttentionBadge()
    end
  end
  return n
end

--- Parse guild / Forever Discord-bridge chat for invite notices.
function TP.AltInvite.OnChatLine(msg, sender)
  msg = tostring(msg or "")
  if msg == "" then
    return nil
  end
  local alt =
    msg:match("%[Pactboard%] Need guild invite for ([^%(]+)")
    or msg:match("Guild invite needed%s+for%s+%*%*%s*([^*]+)%s*%*%*")
    or msg:match("Guild invite needed%s+for%s+([^%(]+)")
    or msg:match("needs a guild invite.-`?/ginvite%s+([^`\n]+)")
  if not alt then
    return nil
  end
  alt = alt:gsub("%s+$", ""):gsub("^%s+", ""):gsub("%.$", "")
  alt = cleanName(alt)
  if not alt then
    return nil
  end
  local who = "Discord"
  local fromBit = msg:match("%(from%s+([^%)]+)%)") or msg:match("%(asked by%s+([^%)]+)%)")
  if fromBit and fromBit ~= "" then
    who = fromBit:gsub("^Discord:%s*", ""):gsub("^@", ""):gsub("%s+$", "")
  elseif sender and sender ~= "" then
    who = TP.ShortName(sender) or sender
  end
  local before = nil
  for _, row in ipairs(ensure()) do
    if row.status == "open" and (row.altName or ""):lower() == alt:lower() then
      before = row
      break
    end
  end
  local seeded = TP.AltInvite.SeedOpen({
    id = "ginv-chat-" .. alt:lower():gsub("%s+", "-"),
    requester = who,
    altName = alt,
    note = "via Discord",
    fromDiscord = true,
  })
  if seeded and not before then
    TP.Print("Alt invite on Atlas: |cffffd100" .. alt .. "|r - open Atlas → Invite")
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast("Atlas invite: " .. alt, 4)
    end
    if TP.UI and TP.UI.Refresh then
      TP.UI.Refresh()
    end
    if TP.UI and TP.UI.UpdateAttentionBadge then
      TP.UI.UpdateAttentionBadge()
    end
  end
  return seeded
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
  TP.AltInvite.IngestDiscord()
  TP.AltInvite.IngestDrop()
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

function TP.AltInvite.DiscordCommand(altName)
  altName = cleanName(altName) or "YourAltName"
  return "!pact invite " .. altName
end

function TP.AltInvite.Request(altName, note)
  altName = cleanName(altName)
  if not altName then
    TP.Print("Usage: /pact invite AltName - or from Discord: !pact invite AltName")
    return nil
  end
  local me = TP.PlayerKey()
  local meShort = TP.ShortName(me)
  if not IsInGuild or not IsInGuild() then
    -- On the alt / not in guild: point them at Discord (can't sync from here)
    local cmd = TP.AltInvite.DiscordCommand(altName)
    TP.Print("On your alt? Ask in Discord: |cffffff00" .. cmd .. "|r")
    if TP.Util and TP.Util.PasteChat then
      -- Paste into chat so they can copy to Discord clipboard manually if needed
      TP.Print("Copy that line into Discord #get-verified (or your invite channel).")
    end
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast("Use Discord: !pact invite " .. altName, 4)
    end
    return nil
  end
  if meShort and meShort:lower() == altName:lower() then
    local cmd = TP.AltInvite.DiscordCommand(altName)
    TP.Print("You're on that character. From Discord paste: |cffffff00" .. cmd .. "|r")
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
        if TP.Discord and TP.Discord.AltInvite then
          TP.Discord.AltInvite(row)
        end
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
  TP.Print(
    "Requested guild invite for |cffffd100"
      .. altName
      .. "|r - posted to Discord; anyone can Invite on Atlas."
  )
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Invite -> Discord - " .. altName, 3.5)
  end
  if TP.Discord and TP.Discord.AltInvite then
    TP.Discord.AltInvite(entry)
  end
  if TP.Settings and TP.Settings.Get("announceGuild") and TP.Roster and TP.Roster.Announce then
    TP.Roster.Announce(
      string.format("[Pactboard] Need guild invite for %s (from %s) - /pact atlas", altName, meShort or "?")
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
  if TP.db.discordAltInvites and TP.db.discordAltInvites[row.id] then
    TP.db.discordAltInvites[row.id].status = "done"
  end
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
      string.format("[Pactboard] Invited your alt %s to the guild - have them accept.", row.altName)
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
