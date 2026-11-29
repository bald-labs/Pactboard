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

-- Done/expired rows linger this long for guild sync, then drop.
local EXPIRE_SEC = 2 * 86400
-- Open Discord/Atlas cards auto-clear after this (stale junk).
local OPEN_EXPIRE_SEC = 6 * 3600
-- Throttle disk poll of InviteDrop.lua (no loadstring).
local DROP_POLL_SEC = 8
local lastDropPollAt = 0

local function ensure()
  TP.EnsureDB()
  TP.db.altInvites = TP.db.altInvites or {}
  TP.db.altInviteDismissed = TP.db.altInviteDismissed or {}
  return TP.db.altInvites
end

local function dismissedMap()
  ensure()
  return TP.db.altInviteDismissed
end

--- Remember cancelled/fulfilled ids so InviteDrop cannot resurrect them.
--- Only keys by invite id (not alt name) so a later !pact invite for the same alt still works.
function TP.AltInvite.Dismiss(id, _altName)
  if not id or id == "" then
    return
  end
  local key = tostring(id)
  dismissedMap()[key] = TP.Now()
  -- Stop in-memory drop / SV from re-seeding this session
  if type(_G.PactboardInviteDrop) == "table" then
    _G.PactboardInviteDrop[key] = nil
  end
  if TP.db.discordAltInvites and TP.db.discordAltInvites[key] then
    TP.db.discordAltInvites[key].status = "done"
  end
end

function TP.AltInvite.IsDismissed(id, _altName)
  if not id then
    return false
  end
  return dismissedMap()[tostring(id)] ~= nil
end

local function pruneDismissed()
  local map = dismissedMap()
  local now = TP.Now()
  for k, at in pairs(map) do
    if now - (tonumber(at) or 0) > EXPIRE_SEC then
      map[k] = nil
    end
  end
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
--- Returns: entry, created (true only when a new open row was inserted).
function TP.AltInvite.SeedOpen(entry, opts)
  opts = opts or {}
  if not entry or not entry.altName then
    return nil, false
  end
  local altName = cleanName(entry.altName)
  if not altName then
    return nil, false
  end
  local id = tostring(entry.id or ("ginv-d-" .. altName:lower():gsub("%s+", "-") .. "-" .. tostring(TP.Now())))
  if TP.AltInvite.IsDismissed(id) then
    return nil, false
  end
  local existing = TP.AltInvite.Find(id)
  if existing then
    if existing.status == "open" and entry.note and entry.note ~= "" then
      existing.note = tostring(entry.note)
    end
    return existing, false
  end
  -- Dedupe by open alt name (any requester)
  for _, row in ipairs(ensure()) do
    if row.status == "open" and (row.altName or ""):lower() == altName:lower() then
      return row, false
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
  return seeded, true
end

--- Ingest a table of open Discord invites (from SV or InviteDrop.lua).
function TP.AltInvite.IngestTable(incoming, source)
  if type(incoming) ~= "table" then
    return 0
  end
  pruneDismissed()
  local n = 0
  for id, row in pairs(incoming) do
    if type(row) == "table" and (row.status or "open") == "open" and row.altName then
      local key = tostring(row.id or id)
      local altName = tostring(row.altName)
      if TP.AltInvite.IsDismissed(key, altName) then
        -- Keep drop/SV from resurrecting cancelled cards
        if type(incoming) == "table" and incoming[key] then
          incoming[key] = nil
        end
      else
        local age = TP.Now() - (tonumber(row.created) or TP.Now())
        if age > OPEN_EXPIRE_SEC then
          TP.AltInvite.Dismiss(key, altName)
        else
          local _, created = TP.AltInvite.SeedOpen({
            id = key,
            requester = row.requester or "Discord",
            altName = altName,
            note = tostring(row.note or ("via " .. (source or "Discord"))),
            created = tonumber(row.created) or TP.Now(),
            fromDiscord = true,
          })
          if created then
            n = n + 1
          end
        end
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

--- Parse InviteDrop.lua text without loadstring (safe for Forever).
local function parseInviteDropBody(body)
  if type(body) ~= "string" or body == "" then
    return nil, 0, nil
  end
  local at = tonumber(body:match("PactboardInviteDropAt%s*=%s*(%d+)")) or 0
  local dropSection = body:match("PactboardInviteDrop%s*=%s*%{(.-)%}%s*PactboardInviteDone")
    or body:match("PactboardInviteDrop%s*=%s*%{(.-)%}")
  local doneSection = body:match("PactboardInviteDone%s*=%s*%{(.-)%}")
  local drop = {}
  if dropSection then
    for id, block in dropSection:gmatch('%[%s*"([^"]+)"%s*%]%s*=%s*%{([^}]*)%}') do
      if id and id ~= "" then
        local altName = block:match('%[%s*"altName"%s*%]%s*=%s*"([^"]*)"')
        local status = block:match('%[%s*"status"%s*%]%s*=%s*"([^"]*)"') or "open"
        if altName and altName ~= "" and status == "open" then
          drop[id] = {
            id = block:match('%[%s*"id"%s*%]%s*=%s*"([^"]*)"') or id,
            altName = altName,
            requester = block:match('%[%s*"requester"%s*%]%s*=%s*"([^"]*)"') or "Discord",
            note = block:match('%[%s*"note"%s*%]%s*=%s*"([^"]*)"') or "via Discord",
            status = status,
            created = tonumber(block:match('%[%s*"created"%s*%]%s*=%s*(%d+)')) or at or TP.Now(),
          }
        end
      end
    end
  end
  local done = {}
  if doneSection then
    for id, ts in doneSection:gmatch('%[%s*"([^"]+)"%s*%]%s*=%s*(%d+)') do
      done[id] = tonumber(ts) or at
    end
  end
  return drop, at, done
end

--- Best-effort disk poll (io only). Never uses loadstring.
local function pollInviteDropFile()
  local now = TP.Now()
  if now - lastDropPollAt < DROP_POLL_SEC then
    return nil
  end
  lastDropPollAt = now
  if not io or not io.open then
    return nil
  end
  local paths = {
    "Interface\\AddOns\\Pactboard\\InviteDrop.lua",
    "Interface/AddOns/Pactboard/InviteDrop.lua",
  }
  for _, p in ipairs(paths) do
    local ok, body = pcall(function()
      local f = io.open(p, "r")
      if not f then
        return nil
      end
      local data = f:read("*a")
      f:close()
      return data
    end)
    if ok and type(body) == "string" and body ~= "" then
      local drop, at, done = parseInviteDropBody(body)
      if drop then
        local prevAt = tonumber(_G.PactboardInviteDropAt) or 0
        if at > prevAt or next(drop) or (done and next(done)) then
          _G.PactboardInviteDrop = drop
          _G.PactboardInviteDropAt = at
          if type(done) == "table" then
            _G.PactboardInviteDone = done
          end
        end
        return drop
      end
    end
  end
  return nil
end

--- Apply companion "done" markers so Discord cancel/clear sticks in-game.
local function ingestInviteDone()
  local done = _G.PactboardInviteDone
  if type(done) ~= "table" then
    return 0
  end
  local remove = {}
  for id, _ in pairs(done) do
    local key = tostring(id)
    if key ~= "" then
      TP.AltInvite.Dismiss(key)
      remove[key] = true
    end
  end
  if not next(remove) then
    return 0
  end
  local n = 0
  local keep = {}
  for _, row in ipairs(ensure()) do
    if remove[tostring(row.id)] then
      n = n + 1
    else
      table.insert(keep, row)
    end
  end
  TP.db.altInvites = keep
  return n
end

--- Pull InviteDrop (memory + optional safe disk poll). No loadstring.
function TP.AltInvite.IngestDrop(opts)
  opts = opts or {}
  if opts.poll ~= false then
    pcall(pollInviteDropFile)
  end
  ingestInviteDone()
  local drop = _G.PactboardInviteDrop
  if type(drop) ~= "table" then
    return 0
  end
  return TP.AltInvite.IngestTable(drop, "Discord drop")
end

local pullLock = false

--- Login / slash entry. Never refreshes UI inline (avoids open-button freeze loops).
function TP.AltInvite.Pull(opts)
  opts = opts or {}
  if pullLock then
    return 0
  end
  pullLock = true
  local n = 0
  local ok, err = pcall(function()
    n = n + (TP.AltInvite.IngestDiscord() or 0)
    n = n + (TP.AltInvite.IngestDrop() or 0)
  end)
  pullLock = false
  if not ok then
    return 0
  end
  if n > 0 and opts.notify ~= false then
    TP.Print(string.format("%d Discord alt invite(s) - |cffffd100/pact atlas|r to Invite", n))
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast(n .. " alt invite(s) on Atlas", 4)
    end
    if TP.UI and TP.UI.UpdateAttentionBadge then
      TP.UI.UpdateAttentionBadge(true)
    end
    -- Defer refresh so we never re-enter renderAtlas mid-draw (freeze/crash).
    if opts.refresh and TP.UI and TP.UI.Refresh and TP.After then
      TP.After(0.15, function()
        if TP.UI and TP.UI.Refresh then
          TP.UI.Refresh()
        end
      end)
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
    if row.status == "open" and age > OPEN_EXPIRE_SEC then
      TP.AltInvite.Dismiss(row.id, row.altName)
      row.status = "expired"
      changed = true
    elseif row.status == "open" and age > EXPIRE_SEC then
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
  pruneDismissed()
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
  TP.AltInvite.Dismiss(row.id, row.altName)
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
  -- Anyone can cancel Discord/Atlas invite cards (shared guild board).
  local alt = row.altName
  local altLower = (alt or ""):lower()
  local removedIds = {}
  local keep = {}
  for _, r in ipairs(ensure()) do
    local same =
      r.id == id
      or (r.status == "open" and altLower ~= "" and (r.altName or ""):lower() == altLower)
    if same then
      TP.AltInvite.Dismiss(r.id, r.altName)
      table.insert(removedIds, r.id)
      if TP.Comm and TP.Comm.BroadcastAltInviteDel then
        TP.Comm.BroadcastAltInviteDel(r.id)
      end
    else
      table.insert(keep, r)
    end
  end
  TP.db.altInvites = keep
  -- Also dismiss any drop/SV keys for this alt name (different Discord message ids)
  if type(_G.PactboardInviteDrop) == "table" and altLower ~= "" then
    for k, dropRow in pairs(_G.PactboardInviteDrop) do
      if type(dropRow) == "table" and (dropRow.altName or ""):lower() == altLower then
        TP.AltInvite.Dismiss(dropRow.id or k, dropRow.altName)
      end
    end
  end
  if TP.db.discordAltInvites and altLower ~= "" then
    for k, dropRow in pairs(TP.db.discordAltInvites) do
      if type(dropRow) == "table" and (dropRow.altName or ""):lower() == altLower then
        TP.AltInvite.Dismiss(dropRow.id or k, dropRow.altName)
      end
    end
  end
  TP.Print("Cancelled invite request for " .. tostring(alt))
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end

--- Clear every open alt-invite card (and block InviteDrop from bringing them back).
function TP.AltInvite.ClearAll()
  ensure()
  local n = 0
  local keep = {}
  for _, row in ipairs(TP.db.altInvites) do
    if row.status == "open" then
      TP.AltInvite.Dismiss(row.id, row.altName)
      if TP.Comm and TP.Comm.BroadcastAltInviteDel then
        TP.Comm.BroadcastAltInviteDel(row.id)
      end
      n = n + 1
    else
      table.insert(keep, row)
    end
  end
  TP.db.altInvites = keep
  if type(_G.PactboardInviteDrop) == "table" then
    for k in pairs(_G.PactboardInviteDrop) do
      _G.PactboardInviteDrop[k] = nil
    end
  end
  if TP.db.discordAltInvites then
    for _, row in pairs(TP.db.discordAltInvites) do
      if type(row) == "table" then
        row.status = "done"
      end
    end
  end
  TP.Print(n > 0 and ("Cleared " .. n .. " open alt invite(s).") or "No open alt invites to clear.")
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return n
end
