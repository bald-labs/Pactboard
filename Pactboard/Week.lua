Pactboard = Pactboard or {}
local TP = Pactboard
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
  if not (TP.CanManagePact and TP.CanManagePact()) and not TP.IsOfficer() then
    TP.Print("Officers only.")
    return
  end
  TP.EnsureDB()
  local wid = TP.WeekId()
  TP.db.week = { weekId = wid, scores = {}, events = {} }
  if TP.Comm and TP.Comm.BroadcastWeekReset then
    TP.Comm.BroadcastWeekReset(wid)
  end
  TP.Print("Week scores reset (" .. wid .. ").")
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Week.Digest()
  if not IsInGuild() then
    TP.Print("Not in a guild.")
    return
  end
  local openC, claimedC, staleC = 0, 0, 0
  for _, c in ipairs(TP.Craft.List() or {}) do
    if c.status == "open" then
      openC = openC + 1
    elseif c.status == "claimed" then
      claimedC = claimedC + 1
    end
    if TP.Util and TP.Util.IsStale(c.created, c.status) then
      staleC = staleC + 1
    end
  end
  local openT, claimedT, staleT = 0, 0, 0
  for _, t in ipairs(TP.Trade.List() or {}) do
    if t.status == "open" then
      openT = openT + 1
    elseif t.status == "claimed" then
      claimedT = claimedT + 1
    end
    if TP.Util and TP.Util.IsStale(t.created, t.status) then
      staleT = staleT + 1
    end
  end
  local scores = TP.Week.Scores()
  local top = scores[1] and TP.ShortName(scores[1].person) or "-"
  local line = string.format(
    "[Pactboard] Digest · crafts %d open/%d claimed · trades %d open/%d claimed · stale %d · week lead %s",
    openC,
    claimedC,
    openT,
    claimedT,
    staleC + staleT,
    top
  )
  TP.Roster.Announce(line)
  if TP.Discord and TP.Discord.Digest then
    TP.Discord.Digest(line)
  end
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
  local medals = { "1)", "2)", "3)" }
  TP.Roster.Announce(string.format("[Pactboard] Week %s - top %d", TP.Week.Id(), math.min(limit, #rows)))
  for i, row in ipairs(rows) do
    if i > limit then
      break
    end
    local mark = medals[i] or (tostring(i) .. ".")
    local line = string.format(
      "%s %s - week %d · life %d · %s",
      mark,
      TP.ShortName(row.person),
      row.week,
      row.life,
      row.rankName or "?"
    )
    -- Stagger guild chat to avoid Forever mute/throttle
    TP.After((i - 1) * 0.55, function()
      TP.Roster.Announce(line)
    end)
  end
end

function TP.Week.CopyStandings(limit)
  limit = tonumber(limit) or 10
  local rows = TP.Week.Scores()
  if #rows == 0 then
    TP.Print("No standings to copy.")
    return
  end
  local lines = {
    string.format("Pactboard Week %s - top %d", TP.Week.Id(), math.min(limit, #rows)),
  }
  for i, row in ipairs(rows) do
    if i > limit then
      break
    end
    table.insert(
      lines,
      string.format(
        "%d. %s - week %d · life %d · %s",
        i,
        TP.ShortName(row.person),
        row.week,
        row.life,
        row.rankName or "?"
      )
    )
  end
  local text = table.concat(lines, "\n")
  if CopyToClipboard then
    CopyToClipboard(text)
    TP.Print("Standings copied to clipboard.")
  else
    TP.Print("Clipboard unavailable - printing standings:")
    for _, line in ipairs(lines) do
      TP.Print(line)
    end
  end
  return text
end

--- Re-announce open stale crafts/trades (officers).
function TP.Week.BumpStale(limit)
  if not TP.IsOfficer() and not (TP.CanManagePact and TP.CanManagePact()) then
    TP.Print("Officers only.")
    return 0
  end
  limit = tonumber(limit) or 5
  local n = 0
  for _, c in ipairs(TP.Craft.List() or {}) do
    if n >= limit then
      break
    end
    if c.status == "open" and TP.Util and TP.Util.IsStale(c.created, c.status) then
      local shown = (TP.Util and TP.Util.PlainItemName(c.item)) or c.item
      local line = string.format("[Pactboard] Still need craft: %s - /pact craft", shown)
      local delay = n * 0.55
      TP.After(delay, function()
        TP.Roster.Announce(line)
      end)
      n = n + 1
    end
  end
  for _, t in ipairs(TP.Trade.List() or {}) do
    if n >= limit then
      break
    end
    if t.status == "open" and TP.Util and TP.Util.IsStale(t.created, t.status) then
      local shown = (TP.Util and TP.Util.PlainItemName(t.item)) or t.item
      local delivery = (TP.Trade and TP.Trade.NormalizeDelivery and TP.Trade.NormalizeDelivery(t.delivery))
        or t.delivery
        or "Meet"
      local line = string.format(
        "[Pactboard] Trade still up: %s (%s · %s) - /pact trade",
        shown,
        tostring(t.price or ""),
        delivery
      )
      local delay = n * 0.55
      TP.After(delay, function()
        TP.Roster.Announce(line)
      end)
      n = n + 1
    end
  end
  TP.Print(n == 0 and "No stale open posts to bump." or string.format("Bumped %d stale post(s) to guild.", n))
  return n
end
