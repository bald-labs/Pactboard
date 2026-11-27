Haven = Haven or {}
local TP = Haven
TP.Week = {}

function TP.Week.Id()
  TP.EnsureDB()
  return TP.db.week.weekId
end

function TP.Week.Scores()
  TP.EnsureDB()
  local rows = {}
  for person, pts in pairs(TP.db.week.scores) do
    table.insert(rows, { person = person, week = pts, life = TP.DB.GetContribution(person) })
  end
  -- Also include people with lifetime but no week points yet
  for person, life in pairs(TP.db.contribution) do
    local found = false
    for _, r in ipairs(rows) do
      if r.person == person then
        found = true
        break
      end
    end
    if not found then
      table.insert(rows, { person = person, week = 0, life = life })
    end
  end
  table.sort(rows, function(a, b)
    if a.week == b.week then
      return a.life > b.life
    end
    return a.week > b.week
  end)
  for _, r in ipairs(rows) do
    local prog = TP.Ranks.Progress(r.person)
    r.rankName = prog.current and prog.current.name or "?"
    r.nextName = prog.next and prog.next.name or nil
    r.need = prog.next and (prog.next.minLifetime - prog.score) or 0
    r.pct = prog.pct
  end
  return rows
end

function TP.Week.Events()
  TP.EnsureDB()
  return TP.db.week.events or {}
end

function TP.Week.OfficerBonus(who, points, reason)
  if not (TP.CanManagePact and TP.CanManagePact()) and not TP.IsOfficer() then
    TP.Print("Officers only.")
    return
  end
  points = tonumber(points)
  if not points then
    TP.Print("Usage: /pact bonus Name 5 optional reason")
    return
  end
  local key = TP.NormalizeKey(who) or who
  reason = (reason and reason ~= "") and reason or "officerBonus"
  TP.DB.AddContribution(key, points, reason)
  TP.Print(string.format("Bonus %+d to %s (%s)", points, TP.ShortName(TP.PersonKeyForPlayer(key)), reason))
end

function TP.Week.Reset()
  TP.EnsureDB()
  TP.db.week = { weekId = TP.WeekId(), scores = {}, events = {} }
  if TP.UI then TP.UI.Refresh() end
end

function TP.Week.ExportStandings(limit)
  if not IsInGuild() then
    TP.Print("Not in a guild.")
    return
  end
  limit = tonumber(limit) or 10
  local rows = TP.Week.Scores()
  if #rows == 0 then
    TP.Print("No standings to export.")
    return
  end
  local medals = { "①", "②", "③" }
  TP.Roster.Announce(string.format("[Haven] Week %s — top %d", TP.Week.Id(), math.min(limit, #rows)))
  for i, row in ipairs(rows) do
    if i > limit then
      break
    end
    local mark = medals[i] or (tostring(i) .. ".")
    TP.Roster.Announce(
      string.format(
        "%s %s — week %d · life %d · %s",
        mark,
        TP.ShortName(row.person),
        row.week,
        row.life,
        row.rankName or "?"
      )
    )
  end
end
