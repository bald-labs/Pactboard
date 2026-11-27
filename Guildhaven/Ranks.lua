Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.Ranks = {}

local function profileRanks()
  local ranks = GuildhavenProfile and GuildhavenProfile.ranks
  if not ranks or #ranks == 0 then
    return {
      { id = "recruit", name = "Recruit", minLifetime = 0 },
      { id = "member", name = "Member", minLifetime = 25 },
    }
  end
  -- Ensure sorted by minLifetime ascending
  local copy = {}
  for i, r in ipairs(ranks) do
    copy[i] = r
  end
  table.sort(copy, function(a, b)
    return (a.minLifetime or 0) < (b.minLifetime or 0)
  end)
  return copy
end

function GH.Ranks.List()
  return profileRanks()
end

function GH.Ranks.GetForScore(score)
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

function GH.Ranks.GetNext(score)
  score = tonumber(score) or 0
  local ranks = profileRanks()
  for _, rank in ipairs(ranks) do
    if score < (rank.minLifetime or 0) then
      return rank
    end
  end
  return nil
end

function GH.Ranks.Progress(personKey)
  personKey = GH.PersonKeyForPlayer(personKey)
  local score = GH.DB.GetContribution(personKey)
  local current = GH.Ranks.GetForScore(score)
  local nextRank = GH.Ranks.GetNext(score)
  local into = 0
  local span = 1
  local pct = 1
  if nextRank then
    local floor = current and current.minLifetime or 0
    local ceil = nextRank.minLifetime or floor
    span = math.max(1, ceil - floor)
    into = score - floor
    pct = math.max(0, math.min(1, into / span))
  end
  return {
    personKey = personKey,
    score = score,
    current = current,
    next = nextRank,
    into = into,
    span = span,
    pct = pct,
  }
end

function GH.Ranks.PromotionCandidates()
  local out = {}
  GH.EnsureDB()
  for personKey, score in pairs(GH.db.contribution) do
    local prog = GH.Ranks.Progress(personKey)
    local meta = GH.db.rankMeta[personKey] or {}
    local earnedId = prog.current and prog.current.id
    if earnedId and meta.lastPromotedRankId ~= earnedId then
      -- Candidate if their earned Haven rank is above last promoted snapshot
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

function GH.Ranks.OnContributionChanged(personKey, before, after)
  local beforeRank = GH.Ranks.GetForScore(before)
  local afterRank = GH.Ranks.GetForScore(after)
  if not afterRank or (beforeRank and beforeRank.id == afterRank.id) then
    return
  end
  if (afterRank.minLifetime or 0) <= (beforeRank and beforeRank.minLifetime or 0) then
    return
  end

  GH.EnsureDB()
  local meta = GH.db.rankMeta[personKey] or {}
  if meta.lastNotifiedRankId ~= afterRank.id then
    meta.lastNotifiedRankId = afterRank.id
    GH.db.rankMeta[personKey] = meta
    local selfKey = GH.PersonKeyForPlayer(GH.PlayerKey())
    if personKey == selfKey then
      GH.Print(
        string.format(
          "Rank unlocked: |cffffd100%s|r (lifetime %d). Officers can promote when ready.",
          afterRank.name,
          after
        )
      )
    elseif GH.IsOfficer() then
      GH.Print(
        string.format(
          "%s earned |cffffd100%s|r (%d lifetime). /gh promote %s",
          GH.ShortName(personKey),
          afterRank.name,
          after,
          GH.ShortName(personKey)
        )
      )
    end
  end
  if GH.UI then
    GH.UI.Refresh()
  end
end

function GH.Ranks.CheckSelfProgress(silent)
  local key = GH.PlayerKey()
  if not key then
    return
  end
  local prog = GH.Ranks.Progress(key)
  if silent then
    return prog
  end
  if prog.next then
    local need = prog.next.minLifetime - prog.score
    GH.Print(
      string.format(
        "You are |cffffd100%s|r — %d pts to %s.",
        prog.current.name,
        need,
        prog.next.name
      )
    )
  else
    GH.Print(string.format("You are |cffffd100%s|r — top contribution rank.", prog.current.name))
  end
  return prog
end

local function findGuildRosterIndex(playerKey)
  local short = GH.ShortName(playerKey)
  local full = GH.NormalizeKey(playerKey)
  local num = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, num do
    local name = GetGuildRosterInfo(i)
    if name then
      local key = name
      if not name:find("-") then
        key = GH.NormalizeKey(name)
      end
      if key == full or GH.ShortName(name) == short then
        return i, name
      end
    end
  end
  return nil
end

function GH.Ranks.PromoteToEarned(who)
  if not GH.IsOfficer() then
    GH.Print("Officers only.")
    return false
  end
  local personKey = GH.PersonKeyForPlayer(GH.NormalizeKey(who) or who)
  local prog = GH.Ranks.Progress(personKey)
  local rank = prog.current
  if not rank then
    GH.Print("No rank data.")
    return false
  end

  local profile = GuildhavenProfile or {}
  local maxIdx = profile.promoteMaxBlizzardIndex
  if rank.blizzardIndex ~= nil and maxIdx ~= nil and rank.blizzardIndex < maxIdx then
    GH.Print("That Haven rank maps above the promote safety cap. Promote manually in guild roster.")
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
      GH.Print("Could not find " .. GH.ShortName(personKey) .. " on the guild roster (online/offline cache?).")
    end
  end

  GH.EnsureDB()
  local meta = GH.db.rankMeta[personKey] or {}
  meta.lastPromotedRankId = rank.id
  meta.lastPromotedAt = GH.Now()
  GH.db.rankMeta[personKey] = meta

  if appliedGameRank then
    GH.Print(string.format("Promoted %s to in-game rank for |cffffd100%s|r.", GH.ShortName(personKey), rank.name))
  else
    GH.Print(
      string.format(
        "Marked %s as promoted to |cffffd100%s|r in Haven%s.",
        GH.ShortName(personKey),
        rank.name,
        rank.blizzardIndex ~= nil and " (apply the guild roster rank if needed)" or ""
      )
    )
  end

  if GH.Comm then
    GH.Comm.BroadcastRankPromote(personKey, rank.id)
  end
  if GH.UI then
    GH.UI.Refresh()
  end
  return true
end

function GH.Ranks.MarkPromoted(personKey, rankId)
  GH.EnsureDB()
  personKey = GH.PersonKeyForPlayer(personKey)
  local meta = GH.db.rankMeta[personKey] or {}
  meta.lastPromotedRankId = rankId
  meta.lastPromotedAt = GH.Now()
  GH.db.rankMeta[personKey] = meta
end
