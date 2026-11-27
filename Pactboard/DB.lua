Pactboard = Pactboard or {}
local TP = Pactboard
TP.DB = {}

function TP.DB.GetContribution(personKey)
  personKey = TP.PersonKeyForPlayer(personKey)
  TP.EnsureDB()
  return TP.db.contribution[personKey] or 0
end

function TP.DB.AddContribution(personKey, points, reason, meta)
  if not points or points == 0 then
    return
  end
  personKey = TP.PersonKeyForPlayer(personKey)
  TP.EnsureDB()
  local before = TP.db.contribution[personKey] or 0
  local after = before + points
  if after < 0 then
    after = 0
  end
  TP.db.contribution[personKey] = after

  local week = TP.db.week
  week.scores[personKey] = (week.scores[personKey] or 0) + points
  table.insert(week.events, 1, {
    t = TP.Now(),
    person = personKey,
    points = points,
    reason = reason or "activity",
    meta = meta,
  })
  while #week.events > 80 do
    table.remove(week.events)
  end

  if TP.Ranks then
    TP.Ranks.OnContributionChanged(personKey, before, after)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  if TP.Comm then
    TP.Comm.BroadcastContribution(personKey, after, points, reason)
  end
end

function TP.DB.SetContribution(personKey, value)
  personKey = TP.PersonKeyForPlayer(personKey)
  TP.EnsureDB()
  TP.db.contribution[personKey] = math.max(0, tonumber(value) or 0)
end
