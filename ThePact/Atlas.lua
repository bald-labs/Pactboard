ThePact = ThePact or {}
local TP = ThePact
TP.Atlas = {}

function TP.Atlas.EnsureSelf()
  TP.EnsureDB()
  local key = TP.PlayerKey()
  if not key then
    return
  end
  local persons = TP.db.persons
  if not persons[key] then
    persons[key] = {
      main = key,
      alts = {},
      tags = "",
      publicNote = "",
      officerNote = "",
    }
  end
end

function TP.Atlas.Get(personKey)
  TP.EnsureDB()
  personKey = TP.NormalizeKey(personKey) or personKey
  return TP.db.persons[personKey]
end

function TP.Atlas.ResolvePerson(playerKey)
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  TP.EnsureDB()
  if TP.db.persons[playerKey] then
    return TP.db.persons[playerKey].main or playerKey
  end
  for mainKey, data in pairs(TP.db.persons) do
    if data.alts then
      for _, alt in ipairs(data.alts) do
        if alt == playerKey then
          return data.main or mainKey
        end
      end
    end
  end
  return playerKey
end

function TP.Atlas.ClaimAlt(altName)
  TP.EnsureDB()
  local main = TP.PlayerKey()
  local alt = TP.NormalizeKey(altName)
  if not main or not alt then
    TP.Print("Could not resolve names.")
    return
  end
  if alt == main then
    TP.Print("That is already your main.")
    return
  end
  TP.Atlas.EnsureSelf()
  local data = TP.db.persons[main]
  data.alts = data.alts or {}
  for _, existing in ipairs(data.alts) do
    if existing == alt then
      TP.Print("Already claimed.")
      return
    end
  end
  -- Remove alt from other records
  for key, pdata in pairs(TP.db.persons) do
    if pdata.alts then
      for i = #pdata.alts, 1, -1 do
        if pdata.alts[i] == alt then
          table.remove(pdata.alts, i)
        end
      end
    end
  end
  table.insert(data.alts, alt)
  TP.db.persons[alt] = nil
  TP.Print("Claimed alt " .. TP.ShortName(alt) .. " under " .. TP.ShortName(main))
  if TP.UI then TP.UI.Refresh() end
end

function TP.Atlas.SetPublicNote(note)
  TP.Atlas.EnsureSelf()
  local main = TP.PersonKeyForPlayer(TP.PlayerKey())
  local data = TP.db.persons[main]
  if data then
    data.publicNote = tostring(note or ""):sub(1, 120)
    TP.Print("Atlas note updated.")
    if TP.UI then TP.UI.Refresh() end
  end
end

function TP.Atlas.SetTags(tags)
  TP.Atlas.EnsureSelf()
  local main = TP.PersonKeyForPlayer(TP.PlayerKey())
  local data = TP.db.persons[main]
  if data then
    data.tags = tostring(tags or ""):sub(1, 80)
    if TP.UI then TP.UI.Refresh() end
  end
end

function TP.Atlas.List()
  TP.EnsureDB()
  local list = {}
  local seen = {}
  for key, data in pairs(TP.db.persons) do
    local main = data.main or key
    if not seen[main] then
      seen[main] = true
      table.insert(list, {
        main = main,
        alts = data.alts or {},
        tags = data.tags or "",
        publicNote = data.publicNote or "",
        officerNote = data.officerNote or "",
      })
    end
  end
  table.sort(list, function(a, b)
    return TP.ShortName(a.main) < TP.ShortName(b.main)
  end)
  return list
end
