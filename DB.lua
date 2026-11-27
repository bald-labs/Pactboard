Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.DB = {}

function GH.DB.GetContribution(personKey)
  personKey = GH.PersonKeyForPlayer(personKey)
  GH.EnsureDB()
  return GH.db.contribution[personKey] or 0
end

function GH.DB.AddContribution(personKey, points, reason, meta)
  if not points or points == 0 then
    return
  end
  personKey = GH.PersonKeyForPlayer(personKey)
  GH.EnsureDB()
  local before = GH.db.contribution[personKey] or 0
  local after = before + points
  if after < 0 then
    after = 0
  end
  GH.db.contribution[personKey] = after

  local week = GH.db.week
  week.scores[personKey] = (week.scores[personKey] or 0) + points
  table.insert(week.events, 1, {
    t = GH.Now(),
    person = personKey,
    points = points,
    reason = reason or "activity",
    meta = meta,
  })
  while #week.events > 80 do
    table.remove(week.events)
  end

  if GH.Ranks then
    GH.Ranks.OnContributionChanged(personKey, before, after)
  end
  if GH.UI then
    GH.UI.Refresh()
  end
  if GH.Comm then
    GH.Comm.BroadcastContribution(personKey, after, points, reason)
  end
end

function GH.DB.SetContribution(personKey, value)
  personKey = GH.PersonKeyForPlayer(personKey)
  GH.EnsureDB()
  GH.db.contribution[personKey] = math.max(0, tonumber(value) or 0)
end
