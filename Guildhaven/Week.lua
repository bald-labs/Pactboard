Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.Week = {}

function GH.Week.Id()
  GH.EnsureDB()
  return GH.db.week.weekId
end

function GH.Week.Scores()
  GH.EnsureDB()
  local rows = {}
  for person, pts in pairs(GH.db.week.scores) do
    table.insert(rows, { person = person, week = pts, life = GH.DB.GetContribution(person) })
  end
  -- Also include people with lifetime but no week points yet
  for person, life in pairs(GH.db.contribution) do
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
    local prog = GH.Ranks.Progress(r.person)
    r.rankName = prog.current and prog.current.name or "?"
    r.nextName = prog.next and prog.next.name or nil
    r.need = prog.next and (prog.next.minLifetime - prog.score) or 0
    r.pct = prog.pct
  end
  return rows
end

function GH.Week.Events()
  GH.EnsureDB()
  return GH.db.week.events or {}
end

function GH.Week.OfficerBonus(who, points, reason)
  if not GH.IsOfficer() then
    GH.Print("Officers only.")
    return
  end
  points = tonumber(points)
  if not points then
    GH.Print("Usage: /gh bonus Name 5 optional reason")
    return
  end
  local key = GH.NormalizeKey(who) or who
  reason = (reason and reason ~= "") and reason or "officerBonus"
  GH.DB.AddContribution(key, points, reason)
  GH.Print(string.format("Bonus %+d to %s (%s)", points, GH.ShortName(GH.PersonKeyForPlayer(key)), reason))
end

function GH.Week.Reset()
  GH.EnsureDB()
  GH.db.week = { weekId = GH.WeekId(), scores = {}, events = {} }
  if GH.UI then GH.UI.Refresh() end
end
