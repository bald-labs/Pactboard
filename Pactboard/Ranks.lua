Pactboard = Pactboard or {}
local TP = Pactboard
TP.Ranks = {}

local function slugify(name)
  name = tostring(name or "rank"):lower()
  name = name:gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", "")
  if name == "" then
    name = "rank"
  end
  return name:sub(1, 24)
end

local function cloneDefaults()
  local defaults = ((TP.Profile and TP.Profile.Defaults and TP.Profile.Defaults()) or PactboardProfile or {}).ranks
    or {}
  local out = {}
  for _, r in ipairs(defaults) do
    table.insert(out, {
      id = r.id,
      name = r.name,
      minLifetime = r.minLifetime or 0,
      minDays = r.minDays or 0,
      blizzardIndex = r.blizzardIndex,
    })
  end
  return out
end

function TP.Ranks.EnsureLive()
  if not TP.CanManagePact or not TP.CanManagePact() then
    -- still ensure structure for readers via Profile.Get
  end
  local live = TP.Profile.Live()
  live.ranks = live.ranks or {}
  if #live.ranks == 0 then
    live.ranks = cloneDefaults()
  end
  for _, r in ipairs(live.ranks) do
    r.minDays = tonumber(r.minDays) or 0
    r.minLifetime = tonumber(r.minLifetime) or 0
  end
  return live.ranks
end

local function profileRanks()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local ranks = profile.ranks
  if not ranks or #ranks == 0 then
    return {
      { id = "recruit", name = "Recruit", minLifetime = 0 },
      { id = "member", name = "Member", minLifetime = 25 },
    }
  end
  local copy = {}
  for i, r in ipairs(ranks) do
    copy[i] = {
      id = r.id,
      name = r.name,
      minLifetime = r.minLifetime or 0,
      minDays = r.minDays or 0,
      blizzardIndex = r.blizzardIndex,
    }
  end
  table.sort(copy, function(a, b)
    return (a.minLifetime or 0) < (b.minLifetime or 0)
  end)
  return copy
end

function TP.Ranks.List()
  return profileRanks()
end

--- In-game guild ranks (GM = lowest index on classic/Forever).
function TP.Ranks.GuildRanks()
  local out = {}
  local n = 0
  if GuildControlGetNumRanks then
    n = GuildControlGetNumRanks() or 0
  elseif GetNumGuildRanks then
    n = GetNumGuildRanks() or 0
  end
  -- Classic: indices 1..n where 1 is often Guild Master; roster rankIndex is 0-based.
  -- Pactboard stores blizzardIndex as GetGuildRosterInfo rankIndex (0 = GM).
  for i = 1, n do
    local name
    if GuildControlGetRankName then
      name = GuildControlGetRankName(i)
    end
    if name and name ~= "" then
      -- Convert control index (1-based, 1=GM) to roster rankIndex (0-based)
      local rosterIndex = i - 1
      table.insert(out, { controlIndex = i, index = rosterIndex, name = name })
    end
  end
  if #out == 0 then
    -- Fallback: harvest unique ranks from roster
    local seen = {}
    local num = GetNumGuildMembers and GetNumGuildMembers() or 0
    for i = 1, num do
      local name, rankName, rankIndex = GetGuildRosterInfo(i)
      if rankName and rankIndex ~= nil and not seen[rankIndex] then
        seen[rankIndex] = true
        table.insert(out, { index = rankIndex, name = rankName, controlIndex = (rankIndex or 0) + 1 })
      end
    end
    table.sort(out, function(a, b)
      return (a.index or 0) < (b.index or 0)
    end)
  end
  return out
end

function TP.Ranks.GuildRankName(index)
  if index == nil then
    return nil
  end
  for _, g in ipairs(TP.Ranks.GuildRanks()) do
    if g.index == index then
      return g.name
    end
  end
  return nil
end

local function uniqueId(base)
  local ranks = TP.Ranks.EnsureLive()
  local id = slugify(base)
  local exists = true
  local n = 0
  while exists do
    exists = false
    local try = n == 0 and id or (id .. "_" .. n)
    for _, r in ipairs(ranks) do
      if r.id == try then
        exists = true
        break
      end
    end
    if not exists then
      return try
    end
    n = n + 1
  end
  return id .. "_" .. tostring(TP.Now())
end

local function sortLive()
  local ranks = TP.Ranks.EnsureLive()
  table.sort(ranks, function(a, b)
    return (a.minLifetime or 0) < (b.minLifetime or 0)
  end)
end

local function touchAndBroadcast(rank)
  local live = TP.Profile.Live()
  live._updated = TP.Now()
  live._by = TP.PlayerKey()
  sortLive()
  if TP.Comm and TP.Comm.BroadcastRankUpsert and rank then
    TP.Comm.BroadcastRankUpsert(rank)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Ranks.Add(name, minLifetime, blizzardIndex)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return nil
  end
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then
    TP.Print("Rank needs a name.")
    return nil
  end
  minLifetime = tonumber(minLifetime) or 0
  local ranks = TP.Ranks.EnsureLive()
  local rank = {
    id = uniqueId(name),
    name = name:sub(1, 40),
    minLifetime = minLifetime,
    minDays = 0,
    blizzardIndex = blizzardIndex ~= nil and tonumber(blizzardIndex) or nil,
  }
  table.insert(ranks, rank)
  TP.Print(string.format("Added rank |cffffd100%s|r (%d lifetime).", rank.name, rank.minLifetime))
  touchAndBroadcast(rank)
  return rank
end

function TP.Ranks.Rename(rankId, newName)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  newName = tostring(newName or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if newName == "" then
    TP.Print("Need a new name.")
    return false
  end
  for _, r in ipairs(TP.Ranks.EnsureLive()) do
    if r.id == rankId then
      r.name = newName:sub(1, 40)
      TP.Print("Renamed rank to |cffffd100" .. r.name .. "|r.")
      touchAndBroadcast(r)
      return true
    end
  end
  TP.Print("Rank not found.")
  return false
end

function TP.Ranks.SetMin(rankId, minLifetime)
  return TP.Officers.SetRankMin(rankId, minLifetime)
end

function TP.Ranks.SetGuildIndex(rankId, blizzardIndex)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  for _, r in ipairs(TP.Ranks.EnsureLive()) do
    if r.id == rankId then
      if blizzardIndex == nil or blizzardIndex == "" then
        r.blizzardIndex = nil
      else
        r.blizzardIndex = tonumber(blizzardIndex)
      end
      local gname = TP.Ranks.GuildRankName(r.blizzardIndex)
      TP.Print(
        string.format(
          "%s → guild rank %s",
          r.name,
          gname and (gname .. " (" .. tostring(r.blizzardIndex) .. ")") or "unmapped"
        )
      )
      touchAndBroadcast(r)
      return true
    end
  end
  TP.Print("Rank not found.")
  return false
end

function TP.Ranks.Delete(rankId)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  local ranks = TP.Ranks.EnsureLive()
  if #ranks <= 1 then
    TP.Print("Keep at least one rank.")
    return false
  end
  for i, r in ipairs(ranks) do
    if r.id == rankId then
      local name = r.name
      table.remove(ranks, i)
      local live = TP.Profile.Live()
      live._updated = TP.Now()
      if TP.Comm and TP.Comm.BroadcastRankDel then
        TP.Comm.BroadcastRankDel(rankId)
      end
      TP.Print("Deleted rank |cffffd100" .. name .. "|r.")
      if TP.UI then
        TP.UI.Refresh()
      end
      return true
    end
  end
  TP.Print("Rank not found.")
  return false
end

--- Rename ladder rows to Mercenary Pact defaults (Hireling → Pactsworn) by id.
function TP.Ranks.ApplyDefaultNames()
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  local defaults = cloneDefaults()
  local byId = {}
  for _, r in ipairs(defaults) do
    byId[r.id] = r.name
  end
  local ranks = TP.Ranks.EnsureLive()
  local changed = 0
  for _, r in ipairs(ranks) do
    local want = byId[r.id]
    if want and r.name ~= want then
      r.name = want
      changed = changed + 1
      if TP.Comm and TP.Comm.BroadcastRankUpsert then
        TP.Comm.BroadcastRankUpsert(r)
      end
    end
  end
  if changed == 0 then
    -- No matching ids — seed from defaults if ladder empty-ish
    if #ranks == 0 then
      local live = TP.Profile.Live()
      live.ranks = cloneDefaults()
      live._updated = TP.Now()
      for _, r in ipairs(live.ranks) do
        if TP.Comm and TP.Comm.BroadcastRankUpsert then
          TP.Comm.BroadcastRankUpsert(r)
        end
      end
      TP.Print("Loaded Pactboard default ranks (Hireling → Pactsworn).")
      if TP.UI then
        TP.UI.Refresh()
      end
      return true
    end
    TP.Print("No default-id ranks to rename. Edit names on Lead, or Import guild ranks.")
    return false
  end
  local live = TP.Profile.Live()
  live._updated = TP.Now()
  TP.Print(string.format("Applied Pact names to %d rank(s).", changed))
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

--- Replace Pactboard ladder with current guild ranks (keeps mins when names match).
function TP.Ranks.ImportFromGuild()
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  local guild = TP.Ranks.GuildRanks()
  if #guild == 0 then
    TP.Print("No guild ranks found (open the guild roster once?).")
    return false
  end
  local oldByName = {}
  for _, r in ipairs(TP.Ranks.List()) do
    oldByName[r.name:lower()] = r
  end
  -- Guild list is GM-first (low index). Pactboard ladder is recruit-first (high index / low authority).
  -- Assign rising contribution thresholds from bottom ranks upward.
  local ordered = {}
  for _, g in ipairs(guild) do
    table.insert(ordered, g)
  end
  -- Reverse so lowest authority (highest index) gets lowest minLifetime
  table.sort(ordered, function(a, b)
    return (a.index or 0) > (b.index or 0)
  end)

  local live = TP.Profile.Live()
  live.ranks = {}
  local step = 50
  local seenIds = {}
  for i, g in ipairs(ordered) do
    local prev = oldByName[g.name:lower()]
    local minLifetime = prev and prev.minLifetime
    if minLifetime == nil then
      minLifetime = (i - 1) * step
    end
    local id = slugify(g.name) .. "_" .. tostring(g.index or i)
    if seenIds[id] then
      id = id .. "_" .. i
    end
    seenIds[id] = true
    table.insert(live.ranks, {
      id = id,
      name = g.name,
      minLifetime = minLifetime,
      blizzardIndex = g.index,
    })
  end
  live._updated = TP.Now()
  sortLive()
  for _, r in ipairs(live.ranks) do
    if TP.Comm and TP.Comm.BroadcastRankUpsert then
      TP.Comm.BroadcastRankUpsert(r)
    end
  end
  TP.Print(string.format("Imported %d guild ranks into Pactboard.", #live.ranks))
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

function TP.Ranks.GetForScore(score)
  score = tonumber(score) or 0
  local ranks = profileRanks()
  local current = ranks[1]
  for _, rank in ipairs(ranks) do
    if score >= (rank.minLifetime or 0) then
      current = rank
    else
      break
    end
  end
  return current
end

function TP.Ranks.GetNext(score)
  score = tonumber(score) or 0
  local ranks = profileRanks()
  for _, rank in ipairs(ranks) do
    if score < (rank.minLifetime or 0) then
      return rank
    end
  end
  return nil
end

function TP.Ranks.SetMinDays(rankId, minDays)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  minDays = math.max(0, tonumber(minDays) or 0)
  for _, r in ipairs(TP.Ranks.EnsureLive()) do
    if r.id == rankId then
      r.minDays = minDays
      TP.Print(string.format("%s · tenure gate %d day(s)", r.name, minDays))
      touchAndBroadcast(r)
      return true
    end
  end
  TP.Print("Rank not found.")
  return false
end

function TP.Ranks.MeetsRequirements(personKey, rank)
  if not rank then
    return false, "no rank"
  end
  personKey = TP.PersonKeyForPlayer(personKey)
  local score = TP.DB.GetContribution(personKey)
  if score < (rank.minLifetime or 0) then
    return false, string.format("need %d lifetime (have %d)", rank.minLifetime or 0, score)
  end
  local needDays = tonumber(rank.minDays) or 0
  if needDays > 0 then
    local have = (TP.Members and TP.Members.TenureDays and TP.Members.TenureDays(personKey)) or 0
    if have < needDays then
      return false, string.format("need %dd in guild (have %dd)", needDays, have)
    end
  end
  return true, nil
end

function TP.Ranks.GetForPerson(personKey)
  personKey = TP.PersonKeyForPlayer(personKey)
  local score = TP.DB.GetContribution(personKey)
  local tenure = (TP.Members and TP.Members.TenureDays and TP.Members.TenureDays(personKey)) or 0
  local ranks = profileRanks()
  local earned = ranks[1]
  for _, rank in ipairs(ranks) do
    local lifeOk = score >= (rank.minLifetime or 0)
    local daysOk = tenure >= (tonumber(rank.minDays) or 0)
    if lifeOk and daysOk then
      earned = rank
    else
      break
    end
  end
  return earned
end

function TP.Ranks.Progress(personKey)
  personKey = TP.PersonKeyForPlayer(personKey)
  local score = TP.DB.GetContribution(personKey)
  local tenureDays = (TP.Members and TP.Members.TenureDays and TP.Members.TenureDays(personKey)) or 0
  local current = TP.Ranks.GetForPerson(personKey)
  local ranks = profileRanks()
  local nextRank = nil
  if current then
    for i, rank in ipairs(ranks) do
      if rank.id == current.id and ranks[i + 1] then
        nextRank = ranks[i + 1]
        break
      end
    end
  elseif ranks[1] then
    nextRank = ranks[1]
  end
  local into = 0
  local span = 1
  local pct = 1
  local blockReason = nil
  if nextRank then
    local floor = current and current.minLifetime or 0
    local ceil = nextRank.minLifetime or floor
    span = math.max(1, ceil - floor)
    into = score - floor
    pct = math.max(0, math.min(1, into / span))
    local ok, why = TP.Ranks.MeetsRequirements(personKey, nextRank)
    if not ok then
      blockReason = why
    end
  end
  return {
    personKey = personKey,
    score = score,
    tenureDays = tenureDays,
    current = current,
    next = nextRank,
    into = into,
    span = span,
    pct = pct,
    blockReason = blockReason,
  }
end

function TP.Ranks.PromotionCandidates()
  local out = {}
  TP.EnsureDB()
  for personKey, score in pairs(TP.db.contribution) do
    local prog = TP.Ranks.Progress(personKey)
    local meta = TP.db.rankMeta[personKey] or {}
    local earnedId = prog.current and prog.current.id
    if earnedId and meta.lastPromotedRankId ~= earnedId then
      -- Candidate if their earned Pactboard rank is above last promoted snapshot
      -- Always include if never promoted and above recruit
      local ranks = profileRanks()
      local earnedIdx, promotedIdx = 0, 0
      for i, r in ipairs(ranks) do
        if r.id == earnedId then earnedIdx = i end
        if r.id == meta.lastPromotedRankId then promotedIdx = i end
      end
      if earnedIdx > promotedIdx and (prog.current.minLifetime or 0) > 0 then
        table.insert(out, prog)
      end
    end
  end
  table.sort(out, function(a, b)
    return a.score > b.score
  end)
  return out
end

function TP.Ranks.OnContributionChanged(personKey, before, after)
  local beforeRank = TP.Ranks.GetForScore(before)
  local afterRank = TP.Ranks.GetForScore(after)
  if not afterRank or (beforeRank and beforeRank.id == afterRank.id) then
    return
  end
  if (afterRank.minLifetime or 0) <= (beforeRank and beforeRank.minLifetime or 0) then
    return
  end

  TP.EnsureDB()
  local meta = TP.db.rankMeta[personKey] or {}
  if meta.lastNotifiedRankId ~= afterRank.id then
    meta.lastNotifiedRankId = afterRank.id
    TP.db.rankMeta[personKey] = meta
    local selfKey = TP.PersonKeyForPlayer(TP.PlayerKey())
    if personKey == selfKey then
      TP.Print(
        string.format(
          "Rank unlocked: |cffffd100%s|r (lifetime %d). Officers can promote when ready.",
          afterRank.name,
          after
        )
      )
    elseif TP.IsOfficer() then
      TP.Print(
        string.format(
          "%s earned |cffffd100%s|r (%d lifetime). /pact promote %s",
          TP.ShortName(personKey),
          afterRank.name,
          after,
          TP.ShortName(personKey)
        )
      )
    end
  end
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Ranks.CheckSelfProgress(silent)
  local key = TP.PlayerKey()
  if not key then
    return
  end
  local prog = TP.Ranks.Progress(key)
  if silent then
    return prog
  end
  if prog.next then
    local need = prog.next.minLifetime - prog.score
    TP.Print(
      string.format(
        "You are |cffffd100%s|r — %d pts to %s.",
        prog.current.name,
        need,
        prog.next.name
      )
    )
  else
    TP.Print(string.format("You are |cffffd100%s|r — top contribution rank.", prog.current.name))
  end
  return prog
end

local function findGuildRosterIndex(playerKey)
  local short = TP.ShortName(playerKey)
  local full = TP.NormalizeKey(playerKey)
  local num = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, num do
    local name = GetGuildRosterInfo(i)
    if name then
      local key = name
      if not name:find("-") then
        key = TP.NormalizeKey(name)
      end
      if key == full or TP.ShortName(name) == short then
        return i, name
      end
    end
  end
  return nil
end

function TP.Ranks.PromoteToEarned(who)
  if not TP.IsOfficer() then
    TP.Print("Officers only.")
    return false
  end
  local personKey = TP.PersonKeyForPlayer(TP.NormalizeKey(who) or who)
  local prog = TP.Ranks.Progress(personKey)
  local rank = prog.current
  if not rank then
    TP.Print("No rank data.")
    return false
  end
  local okReq, why = TP.Ranks.MeetsRequirements(personKey, rank)
  if not okReq then
    TP.Print("Not eligible yet: " .. tostring(why))
    return false
  end

  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local maxIdx = profile.promoteMaxBlizzardIndex
  if rank.blizzardIndex ~= nil and maxIdx ~= nil and rank.blizzardIndex < maxIdx then
    TP.Print("That Pactboard rank maps above the promote safety cap. Promote manually in guild roster.")
    return false
  end

  local appliedGameRank = false
  if rank.blizzardIndex ~= nil and SetGuildMemberRank then
    local idx, rosterName = findGuildRosterIndex(personKey)
    if idx and rosterName then
      -- SetGuildMemberRank(name, rankIndex) — rankIndex is 1-based in some clients;
      -- blizzardIndex in profile is documented as GetGuildRosterInfo rankIndex style.
      local ok = pcall(SetGuildMemberRank, rosterName, rank.blizzardIndex)
      if not ok and C_GuildInfo and C_GuildInfo.SetGuildMemberRank then
        ok = pcall(C_GuildInfo.SetGuildMemberRank, idx, rank.blizzardIndex)
      end
      appliedGameRank = ok and true or false
    else
      TP.Print("Could not find " .. TP.ShortName(personKey) .. " on the guild roster (online/offline cache?).")
    end
  end

  TP.EnsureDB()
  local meta = TP.db.rankMeta[personKey] or {}
  meta.lastPromotedRankId = rank.id
  meta.lastPromotedAt = TP.Now()
  TP.db.rankMeta[personKey] = meta

  if appliedGameRank then
    TP.Print(string.format("Promoted %s to in-game rank for |cffffd100%s|r.", TP.ShortName(personKey), rank.name))
  else
    TP.Print(
      string.format(
        "Marked %s as promoted to |cffffd100%s|r in Pactboard%s.",
        TP.ShortName(personKey),
        rank.name,
        rank.blizzardIndex ~= nil and " (apply the guild roster rank if needed)" or ""
      )
    )
  end

  if TP.Comm then
    TP.Comm.BroadcastRankPromote(personKey, rank.id)
  end
  if TP.Discord and TP.Discord.Post then
    TP.Discord.Post(
      "digest",
      string.format("**Promotion** — %s → **%s**", TP.ShortName(personKey), rank.name),
      { title = "Promotion", description = TP.ShortName(personKey) .. " → " .. rank.name, color = 0xd4af37 }
    )
  end
  if TP.Settings and TP.Settings.Get("announceGuild") and TP.Roster and TP.Roster.Announce then
    TP.Roster.Announce(string.format("[Pactboard] %s promoted to %s", TP.ShortName(personKey), rank.name))
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

function TP.Ranks.MarkPromoted(personKey, rankId)
  TP.EnsureDB()
  personKey = TP.PersonKeyForPlayer(personKey)
  local meta = TP.db.rankMeta[personKey] or {}
  meta.lastPromotedRankId = rankId
  meta.lastPromotedAt = TP.Now()
  TP.db.rankMeta[personKey] = meta
end
