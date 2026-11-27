Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.Atlas = {}

function GH.Atlas.EnsureSelf()
  GH.EnsureDB()
  local key = GH.PlayerKey()
  if not key then
    return
  end
  local persons = GH.db.persons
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

function GH.Atlas.Get(personKey)
  GH.EnsureDB()
  personKey = GH.NormalizeKey(personKey) or personKey
  return GH.db.persons[personKey]
end

function GH.Atlas.ResolvePerson(playerKey)
  playerKey = GH.NormalizeKey(playerKey) or playerKey
  GH.EnsureDB()
  if GH.db.persons[playerKey] then
    return GH.db.persons[playerKey].main or playerKey
  end
  for mainKey, data in pairs(GH.db.persons) do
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

function GH.Atlas.ClaimAlt(altName)
  GH.EnsureDB()
  local main = GH.PlayerKey()
  local alt = GH.NormalizeKey(altName)
  if not main or not alt then
    GH.Print("Could not resolve names.")
    return
  end
  if alt == main then
    GH.Print("That is already your main.")
    return
  end
  GH.Atlas.EnsureSelf()
  local data = GH.db.persons[main]
  data.alts = data.alts or {}
  for _, existing in ipairs(data.alts) do
    if existing == alt then
      GH.Print("Already claimed.")
      return
    end
  end
  -- Remove alt from other records
  for key, pdata in pairs(GH.db.persons) do
    if pdata.alts then
      for i = #pdata.alts, 1, -1 do
        if pdata.alts[i] == alt then
          table.remove(pdata.alts, i)
        end
      end
    end
  end
  table.insert(data.alts, alt)
  GH.db.persons[alt] = nil
  GH.Print("Claimed alt " .. GH.ShortName(alt) .. " under " .. GH.ShortName(main))
  if GH.UI then GH.UI.Refresh() end
end

function GH.Atlas.SetPublicNote(note)
  GH.Atlas.EnsureSelf()
  local main = GH.PersonKeyForPlayer(GH.PlayerKey())
  local data = GH.db.persons[main]
  if data then
    data.publicNote = tostring(note or ""):sub(1, 120)
    GH.Print("Atlas note updated.")
    if GH.UI then GH.UI.Refresh() end
  end
end

function GH.Atlas.SetTags(tags)
  GH.Atlas.EnsureSelf()
  local main = GH.PersonKeyForPlayer(GH.PlayerKey())
  local data = GH.db.persons[main]
  if data then
    data.tags = tostring(tags or ""):sub(1, 80)
    if GH.UI then GH.UI.Refresh() end
  end
end

function GH.Atlas.List()
  GH.EnsureDB()
  local list = {}
  local seen = {}
  for key, data in pairs(GH.db.persons) do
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
    return GH.ShortName(a.main) < GH.ShortName(b.main)
  end)
  return list
end
