Pactboard = Pactboard or {}
local TP = Pactboard
TP.Atlas = {}

function TP.Atlas.EnsureSelf()
  TP.EnsureDB()
  local key = TP.PlayerKey()
  if not key then
    return
  end
  local persons = TP.db.persons

  -- Already listed as someone else's alt? Don't create a competing main card.
  for mainKey, data in pairs(persons) do
    if mainKey ~= key and data.alts then
      for _, alt in ipairs(data.alts) do
        if alt == key then
          return
        end
      end
    end
  end

  if not persons[key] then
    persons[key] = {
      main = key,
      alts = {},
      verified = {}, -- [altKey] = true
      tags = "",
      publicNote = "",
      officerNote = "",
    }
  end
  persons[key].alts = persons[key].alts or {}
  persons[key].verified = persons[key].verified or {}
end

function TP.Atlas.Get(personKey)
  TP.EnsureDB()
  personKey = TP.NormalizeKey(personKey) or personKey
  return TP.db.persons[personKey]
end

function TP.Atlas.ResolvePerson(playerKey)
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  TP.EnsureDB()
  -- Prefer being found as an alt under a main (verified ownership).
  for mainKey, data in pairs(TP.db.persons) do
    if data.alts then
      for _, alt in ipairs(data.alts) do
        if alt == playerKey then
          return data.main or mainKey
        end
      end
    end
  end
  if TP.db.persons[playerKey] and TP.db.persons[playerKey].main then
    return TP.db.persons[playerKey].main
  end
  return playerKey
end

function TP.Atlas.IsVerified(mainKey, altKey)
  TP.EnsureDB()
  mainKey = TP.NormalizeKey(mainKey) or mainKey
  altKey = TP.NormalizeKey(altKey) or altKey
  local data = TP.db.persons[mainKey]
  if not data or not data.verified then
    return false
  end
  return data.verified[altKey] and true or false
end

function TP.Atlas.PendingList()
  TP.EnsureDB()
  TP.db.pendingAlts = TP.db.pendingAlts or {}
  local list = {}
  for id, p in pairs(TP.db.pendingAlts) do
    p.id = id
    table.insert(list, p)
  end
  table.sort(list, function(a, b)
    return (a.created or 0) > (b.created or 0)
  end)
  return list
end

function TP.Atlas.PendingForMe()
  local me = TP.PlayerKey()
  if not me then
    return {}
  end
  local out = {}
  for _, p in ipairs(TP.Atlas.PendingList()) do
    if p.alt == me then
      table.insert(out, p)
    end
  end
  return out
end

-- Main character requests to link an alt. Alt must log in and confirm.
function TP.Atlas.RequestAltLink(altName)
  TP.EnsureDB()
  local main = TP.PlayerKey()
  local alt = TP.NormalizeKey(altName)
  if not main or not alt then
    TP.Print("Could not resolve names.")
    return
  end
  if alt == main then
    TP.Print("That is already your current character.")
    return
  end
  TP.Atlas.EnsureSelf()

  -- Already verified?
  local data = TP.db.persons[main]
  for _, existing in ipairs(data.alts or {}) do
    if existing == alt and TP.Atlas.IsVerified(main, alt) then
      TP.Print("Already verified.")
      return
    end
  end

  TP.db.pendingAlts = TP.db.pendingAlts or {}
  local id = TP.GenerateId("alt")
  local code = string.format("%04d", math.random(0, 9999))
  TP.db.pendingAlts[id] = {
    id = id,
    main = main,
    alt = alt,
    code = code,
    created = TP.Now(),
  }
  TP.Print(
    string.format(
      "Alt link pending for |cffffd100%s|r. Log onto that character and confirm in Atlas (code %s).",
      TP.ShortName(alt),
      code
    )
  )
  if TP.Comm and TP.Comm.BroadcastPendingAlt then
    TP.Comm.BroadcastPendingAlt(id, main, alt, code)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

-- Must be logged in AS the alt character.
function TP.Atlas.ConfirmPending(pendingId)
  TP.EnsureDB()
  local me = TP.PlayerKey()
  local p = TP.db.pendingAlts and TP.db.pendingAlts[pendingId]
  if not p then
    TP.Print("Pending link not found.")
    return
  end
  if p.alt ~= me then
    TP.Print("Log onto |cffffd100" .. TP.ShortName(p.alt) .. "|r to confirm this link.")
    return
  end

  local main = p.main
  if not TP.db.persons[main] then
    TP.db.persons[main] = { main = main, alts = {}, verified = {}, publicNote = "", tags = "", officerNote = "" }
  end
  local data = TP.db.persons[main]
  data.alts = data.alts or {}
  data.verified = data.verified or {}

  local found = false
  for _, a in ipairs(data.alts) do
    if a == me then
      found = true
      break
    end
  end
  if not found then
    -- detach from others
    for _, pdata in pairs(TP.db.persons) do
      if pdata.alts then
        for i = #pdata.alts, 1, -1 do
          if pdata.alts[i] == me then
            table.remove(pdata.alts, i)
          end
        end
      end
      if pdata.verified then
        pdata.verified[me] = nil
      end
    end
    table.insert(data.alts, me)
  end
  data.verified[me] = true
  TP.db.persons[me] = nil
  TP.db.pendingAlts[pendingId] = nil

  data._updated = TP.Now()
  TP.Print("Verified: |cffffd100" .. TP.ShortName(me) .. "|r is an alt of |cffffd100" .. TP.ShortName(main) .. "|r.")
  if TP.Comm and TP.Comm.BroadcastAltVerified then
    TP.Comm.BroadcastAltVerified(main, me, pendingId)
  end
  if TP.Comm and TP.Comm.BroadcastPerson then
    TP.Comm.BroadcastPerson(main)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Atlas.OfficerVerify(mainName, altName)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return
  end
  local main = TP.NormalizeKey(mainName)
  local alt = TP.NormalizeKey(altName)
  if not main or not alt then
    return
  end
  if not TP.db.persons[main] then
    TP.db.persons[main] = { main = main, alts = {}, verified = {}, publicNote = "", tags = "", officerNote = "" }
  end
  local data = TP.db.persons[main]
  data.alts = data.alts or {}
  data.verified = data.verified or {}
  -- Detach alt from every other main (and clear stale self-card)
  for mainKey, pdata in pairs(TP.db.persons) do
    if mainKey ~= main and pdata then
      if pdata.alts then
        for i = #pdata.alts, 1, -1 do
          if pdata.alts[i] == alt then
            table.remove(pdata.alts, i)
          end
        end
      end
      if pdata.verified then
        pdata.verified[alt] = nil
      end
    end
  end
  if TP.db.persons[alt] and alt ~= main then
    TP.db.persons[alt] = nil
  end
  local found = false
  for _, a in ipairs(data.alts) do
    if a == alt then
      found = true
      break
    end
  end
  if not found then
    table.insert(data.alts, alt)
  end
  data.verified[alt] = true
  data._updated = TP.Now()
  -- clear matching pendings
  for id, p in pairs(TP.db.pendingAlts or {}) do
    if p.main == main and p.alt == alt then
      TP.db.pendingAlts[id] = nil
    end
  end
  TP.Print("Officer verified " .. TP.ShortName(alt) .. " under " .. TP.ShortName(main))
  if TP.Comm and TP.Comm.BroadcastAltVerified then
    TP.Comm.BroadcastAltVerified(main, alt, "officer")
  end
  if TP.Comm and TP.Comm.BroadcastPerson then
    TP.Comm.BroadcastPerson(main)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Atlas.CancelPending(pendingId)
  TP.EnsureDB()
  local p = TP.db.pendingAlts and TP.db.pendingAlts[pendingId]
  if not p then
    return
  end
  local me = TP.PlayerKey()
  local officer = TP.CanManagePact and TP.CanManagePact()
  if not officer and p.main ~= me and p.alt ~= me then
    TP.Print("Only the main, the alt, or an officer can cancel this.")
    return
  end
  TP.db.pendingAlts[pendingId] = nil
  if TP.Comm and TP.Comm.BroadcastPendingClear then
    TP.Comm.BroadcastPendingClear(pendingId)
  end
  if officer and p.main ~= me and p.alt ~= me then
    TP.Print("Pending alt link rejected.")
  elseif p.alt == me then
    TP.Print("Pending alt link declined.")
  else
    TP.Print("Pending alt link cancelled.")
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Atlas.OfficerRejectPending(pendingId)
  TP.Atlas.CancelPending(pendingId)
end

function TP.Atlas.SetPublicNote(note)
  TP.Atlas.EnsureSelf()
  local main = TP.PersonKeyForPlayer(TP.PlayerKey())
  local data = TP.db.persons[main]
  if data then
    data.publicNote = tostring(note or ""):sub(1, 120)
    data._updated = TP.Now()
    TP.Print("Atlas note updated.")
    if TP.Comm and TP.Comm.BroadcastPerson then
      TP.Comm.BroadcastPerson(main)
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  end
end

function TP.Atlas.SetTags(tags)
  TP.Atlas.EnsureSelf()
  local main = TP.PersonKeyForPlayer(TP.PlayerKey())
  local data = TP.db.persons[main]
  if data then
    data.tags = tostring(tags or ""):sub(1, 80)
    data._updated = TP.Now()
    TP.Print("Specialty set: " .. (data.tags ~= "" and data.tags or "(none)"))
    TP.Atlas.InvalidateList()
    if TP.Comm and TP.Comm.BroadcastPerson then
      TP.Comm.BroadcastPerson(main)
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  end
end

function TP.Atlas.SetOfficerNote(personKey, note)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return
  end
  personKey = TP.PersonKeyForPlayer(TP.NormalizeKey(personKey) or personKey)
  TP.EnsureDB()
  if not TP.db.persons[personKey] then
    TP.db.persons[personKey] = { main = personKey, alts = {}, verified = {}, publicNote = "", tags = "", officerNote = "" }
  end
  local text = tostring(note or ""):sub(1, 160)
  TP.db.persons[personKey].officerNote = text
  TP.db.persons[personKey]._updated = TP.Now()
  TP.Atlas.InvalidateList()
  if text == "" then
    TP.Print("Officer note cleared for " .. TP.ShortName(personKey))
  else
    TP.Print("Officer note saved for " .. TP.ShortName(personKey))
  end
  if TP.Comm and TP.Comm.BroadcastPerson then
    TP.Comm.BroadcastPerson(personKey)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Atlas.ClearOfficerNote(personKey)
  TP.Atlas.SetOfficerNote(personKey, "")
end

--- Remove a linked alt (owner of the main, or officer/leader).
function TP.Atlas.RemoveAlt(mainKey, altKey)
  TP.EnsureDB()
  mainKey = TP.NormalizeKey(mainKey) or mainKey
  altKey = TP.NormalizeKey(altKey) or altKey
  if not mainKey or not altKey then
    return false
  end
  local me = TP.PlayerKey()
  local officer = TP.CanManagePact and TP.CanManagePact()
  local mainPerson = TP.PersonKeyForPlayer(mainKey)
  if not officer and me ~= mainPerson and me ~= mainKey then
    TP.Print("Only the main or an officer can unlink alts.")
    return false
  end
  local data = TP.db.persons[mainPerson] or TP.db.persons[mainKey]
  if not data then
    TP.Print("No Atlas card for " .. TP.ShortName(mainKey))
    return false
  end
  local removed = false
  data.alts = data.alts or {}
  for i = #data.alts, 1, -1 do
    if data.alts[i] == altKey then
      table.remove(data.alts, i)
      removed = true
    end
  end
  if data.verified then
    data.verified[altKey] = nil
  end
  -- Clear matching pendings
  for id, p in pairs(TP.db.pendingAlts or {}) do
    if (p.main == mainKey or p.main == mainPerson) and p.alt == altKey then
      TP.db.pendingAlts[id] = nil
      if TP.Comm and TP.Comm.BroadcastPendingClear then
        TP.Comm.BroadcastPendingClear(id)
      end
    end
  end
  if not removed then
    TP.Print(TP.ShortName(altKey) .. " is not linked under " .. TP.ShortName(mainPerson or mainKey))
    return false
  end
  data._updated = TP.Now()
  TP.Print("Unlinked |cffffd100" .. TP.ShortName(altKey) .. "|r from |cffffd100" .. TP.ShortName(data.main or mainPerson) .. "|r")
  if TP.Comm and TP.Comm.BroadcastAltRemoved then
    TP.Comm.BroadcastAltRemoved(data.main or mainPerson, altKey)
  end
  if TP.Comm and TP.Comm.BroadcastPerson then
    TP.Comm.BroadcastPerson(data.main or mainPerson)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

--- Ensure every guild roster character has an Atlas stub (so Atlas = full roster).
function TP.Atlas.SeedFromRoster()
  TP.EnsureDB()
  if not TP.Roster or not TP.Roster.Members then
    return
  end
  local persons = TP.db.persons
  for _, m in ipairs(TP.Roster.Members({}) or {}) do
    local key = TP.NormalizeKey(m.key or m.short) or m.key
    if key and key ~= "" then
      local owner = TP.Atlas.ResolvePerson(key)
      -- Only create a main card when this character isn't already someone's alt
      if owner == key and not persons[key] then
        persons[key] = {
          main = key,
          alts = {},
          verified = {},
          tags = "",
          publicNote = "",
          officerNote = "",
          _roster = true,
        }
      end
    end
  end
end

--- Merge duplicate person cards that share the same short name (Bald / Bald-Realm).
function TP.Atlas.DedupePersons()
  TP.EnsureDB()
  local persons = TP.db.persons
  local byShort = {}
  local remove = {}
  for key, data in pairs(persons) do
    local main = data.main or key
    local short = (TP.FoldName and TP.FoldName(main)) or ((TP.ShortName(main) or ""):lower())
    if short == "" or short == "?" then
      -- skip
    elseif not byShort[short] then
      byShort[short] = key
      data.main = main
    else
      local keepKey = byShort[short]
      local keep = persons[keepKey]
      if keep then
        keep.alts = keep.alts or {}
        keep.verified = keep.verified or {}
        -- Merge alts / notes into the kept card
        for _, a in ipairs(data.alts or {}) do
          local found = false
          for _, e in ipairs(keep.alts) do
            if e == a then
              found = true
              break
            end
          end
          if not found then
            table.insert(keep.alts, a)
          end
          if data.verified and data.verified[a] then
            keep.verified[a] = true
          end
        end
        if (not keep.tags or keep.tags == "") and data.tags and data.tags ~= "" then
          keep.tags = data.tags
        end
        if (not keep.publicNote or keep.publicNote == "") and data.publicNote and data.publicNote ~= "" then
          keep.publicNote = data.publicNote
        end
        if (not keep.officerNote or keep.officerNote == "") and data.officerNote and data.officerNote ~= "" then
          keep.officerNote = data.officerNote
        end
        -- If duplicate key is a different full key for the same short name, drop it
        if key ~= keepKey then
          remove[key] = true
        end
      end
    end
  end
  for key in pairs(remove) do
    persons[key] = nil
  end
end

local listCache = { at = 0, rows = nil, rosterAt = 0 }

function TP.Atlas.InvalidateList()
  listCache.rows = nil
  listCache.at = 0
end

function TP.Atlas.List()
  TP.EnsureDB()
  if TP.Roster and TP.Roster.Refresh then
    TP.Roster.Refresh()
  end
  local now = (TP.Now and TP.Now()) or time()
  local rosterAt = (TP.Roster and TP.Roster.CacheAt and TP.Roster.CacheAt()) or 0
  -- Reuse list for a few seconds unless roster membership cache moved
  if listCache.rows and (now - listCache.at) < 8 and listCache.rosterAt == rosterAt then
    return listCache.rows
  end
  -- Seed/dedupe are occasional - not every paint
  if not listCache._seedAt or (now - listCache._seedAt) > 45 or listCache.rosterAt ~= rosterAt then
    TP.Atlas.SeedFromRoster()
    TP.Atlas.DedupePersons()
    listCache._seedAt = now
  end

  local list = {}
  local seenShort = {}
  local function addMain(main)
    main = TP.NormalizeKey(main) or main
    if not main then
      return
    end
    -- Fold into owning main if this char is a verified/pending alt elsewhere
    local owner = TP.Atlas.ResolvePerson(main)
    main = owner or main
    local short = (TP.ShortName(main) or ""):lower()
    if short == "" or seenShort[short] then
      return
    end
    seenShort[short] = true
    local data = TP.db.persons[main]
    if not data then
      -- Try any persons entry with this short name
      for k, d in pairs(TP.db.persons) do
        if (TP.ShortName(d.main or k) or ""):lower() == short then
          data = d
          main = d.main or k
          break
        end
      end
    end
    data = data or {
      main = main,
      alts = {},
      verified = {},
      tags = "",
      publicNote = "",
      officerNote = "",
    }
    local verifiedMap = data.verified or {}
    local alts = {}
    for _, a in ipairs(data.alts or {}) do
      table.insert(alts, { key = a, verified = verifiedMap[a] and true or false })
    end
    table.insert(list, {
      main = data.main or main,
      alts = alts,
      tags = data.tags or "",
      publicNote = data.publicNote or "",
      officerNote = data.officerNote or "",
    })
  end

  -- Full guild roster first
  if TP.Roster and TP.Roster.Members then
    for _, m in ipairs(TP.Roster.Members({}) or {}) do
      addMain(m.key or m.short)
    end
  end
  -- Plus any Atlas-only cards (synced peers not currently on roster cache)
  for key, data in pairs(TP.db.persons) do
    addMain(data.main or key)
  end

  local me = TP.PlayerKey and TP.PlayerKey()
  local mePerson = me and TP.PersonKeyForPlayer and TP.PersonKeyForPlayer(me) or me
  local meShort = me and (TP.ShortName(me) or ""):lower() or ""
  table.sort(list, function(a, b)
    -- You first, then online, then name
    local aMe = meShort ~= "" and (TP.ShortName(a.main) or ""):lower() == meShort
      or (mePerson and a.main == mePerson)
    local bMe = meShort ~= "" and (TP.ShortName(b.main) or ""):lower() == meShort
      or (mePerson and b.main == mePerson)
    if aMe ~= bMe then
      return aMe and true or false
    end
    local aOn = TP.Roster and TP.Roster.IsOnline and TP.Roster.IsOnline(a.main)
    local bOn = TP.Roster and TP.Roster.IsOnline and TP.Roster.IsOnline(b.main)
    if aOn ~= bOn then
      return aOn and true or false
    end
    return TP.ShortName(a.main) < TP.ShortName(b.main)
  end)
  listCache.rows = list
  listCache.at = now
  listCache.rosterAt = rosterAt
  return list
end

-- Back-compat wrapper used by old UI calls
function TP.Atlas.ClaimAlt(altName)
  TP.Atlas.RequestAltLink(altName)
end

-- Map common craft names -> specialty tags for "who can craft this?"
local CRAFT_TAG_HINTS = {
  crusader = "Enchanting",
  fiery = "Enchanting",
  lifestealing = "Enchanting",
  enchant = "Enchanting",
  flask = "Alchemy",
  pot = "Alchemy",
  alchemy = "Alchemy",
  arcanite = "Alchemy",
  mooncloth = "Tailoring",
  bag = "Tailoring",
  tailor = "Tailoring",
  hide = "Leatherworking",
  leather = "Leatherworking",
  engineer = "Engineering",
  bar = "Blacksmithing",
  weapon = "Blacksmithing",
  herb = "Herbalism",
  ore = "Mining",
  skin = "Skinning",
}

function TP.Atlas.GuessSpecialty(itemName)
  local hay = tostring(itemName or ""):lower()
  for needle, tag in pairs(CRAFT_TAG_HINTS) do
    if hay:find(needle, 1, true) then
      return tag
    end
  end
  return nil
end

function TP.Atlas.BySpecialty(tag)
  tag = tostring(tag or "")
  if tag == "" then
    return {}
  end
  local out = {}
  local tagLower = tag:lower()
  for _, row in ipairs(TP.Atlas.List() or {}) do
    local t = tostring(row.tags or "")
    if t:lower() == tagLower or t:lower():find(tagLower, 1, true) then
      table.insert(out, row)
    end
  end
  return out
end

function TP.Atlas.CraftersForItem(itemName, limit)
  limit = limit or 4
  local tag = TP.Atlas.GuessSpecialty(itemName)
  if not tag then
    return {}, nil
  end
  local rows = TP.Atlas.BySpecialty(tag)
  local names = {}
  for i, row in ipairs(rows) do
    if i > limit then
      break
    end
    table.insert(names, TP.ShortName(row.main))
  end
  return names, tag
end

function TP.Atlas.FindRow(nameOrKey)
  local want = TP.NormalizeKey(nameOrKey) or nameOrKey
  local wantShort = tostring(TP.ShortName(want) or ""):lower()
  for _, row in ipairs(TP.Atlas.List() or {}) do
    if row.main == want or TP.ShortName(row.main):lower() == wantShort then
      return row
    end
    for _, a in ipairs(row.alts or {}) do
      if a.key == want or TP.ShortName(a.key):lower() == wantShort then
        return row, a.key
      end
    end
  end
  -- Fall back to guild roster key even without an Atlas card
  if TP.Roster and TP.Roster.FindKey then
    local key = TP.Roster.FindKey(nameOrKey)
    if key then
      return {
        main = key,
        alts = {},
        tags = "",
        publicNote = "",
        officerNote = "",
      }
    end
  end
  return nil
end

--- Print a member card to chat: specialty, rank, online, alts.
function TP.Atlas.Who(nameOrKey)
  if not nameOrKey or nameOrKey == "" then
    TP.Print("Usage: /pact who Name")
    return
  end
  local row, matchedAlt = TP.Atlas.FindRow(nameOrKey)
  if not row then
    TP.Print("No Atlas/guild match for |cffffd100" .. tostring(nameOrKey) .. "|r.")
    return
  end
  local online = TP.Roster and TP.Roster.IsOnline and TP.Roster.IsOnline(row.main)
  local prog = TP.Ranks and TP.Ranks.Progress and TP.Ranks.Progress(row.main)
  local gRank = TP.Roster and TP.Roster.GuildRank and select(1, TP.Roster.GuildRank(row.main))
  local bits = {}
  table.insert(bits, (online and "|cff55d46aonline|r" or "|cff888888offline|r"))
  if row.tags and row.tags ~= "" then
    table.insert(bits, row.tags)
  end
  if prog and prog.current then
    table.insert(bits, prog.current.name .. " (" .. (prog.score or 0) .. " life)")
  end
  if gRank then
    table.insert(bits, "guild " .. gRank)
  end
  TP.Print(
    string.format(
      "|cffffd100%s|r%s - %s",
      TP.ShortName(row.main),
      matchedAlt and (" (via " .. TP.ShortName(matchedAlt) .. ")") or "",
      table.concat(bits, " - ")
    )
  )
  if row.publicNote and row.publicNote ~= "" then
    TP.Print("  Note: " .. row.publicNote)
  end
  if #row.alts > 0 then
    local altBits = {}
    for _, a in ipairs(row.alts) do
      table.insert(altBits, TP.ShortName(a.key) .. (a.verified and "" or "?"))
    end
    TP.Print("  Alts: " .. table.concat(altBits, ", "))
  end
  if TP.CanManagePact and TP.CanManagePact() and row.officerNote and row.officerNote ~= "" then
    TP.Print("  Officer: " .. row.officerNote)
  end
end

function TP.Atlas.FindSpecialty(tag)
  tag = tostring(tag or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if tag == "" then
    TP.Print("Usage: /pact find Enchanting")
    return
  end
  local rows = TP.Atlas.BySpecialty(tag)
  if #rows == 0 then
    TP.Print("No Atlas cards tagged |cffffd100" .. tag .. "|r.")
    return
  end
  local onlineMap = (TP.Roster and TP.Roster.OnlineMap and TP.Roster.OnlineMap()) or {}
  TP.Print(string.format("Specialty |cffffd100%s|r - %d member(s):", tag, #rows))
  for i, row in ipairs(rows) do
    if i > 12 then
      TP.Print("  ...")
      break
    end
    local on = onlineMap[row.main] or onlineMap[TP.ShortName(row.main)]
    TP.Print(
      string.format(
        "  %s%s%s",
        on and "|cff55d46a*|r " or "|cff666666*|r ",
        TP.ShortName(row.main),
        row.publicNote ~= "" and (" - " .. row.publicNote) or ""
      )
    )
  end
end
