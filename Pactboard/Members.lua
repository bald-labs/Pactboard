--[[ Guild membership tenure + presence history (officers).

  Forever/Classic rarely expose join date. We record firstSeen when a character
  appears on the roster, allow officers to set joinedAt, and track last online
  via GetGuildRosterLastOnline / our own lastOnlineAt stamps.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Members = {}

local function ensure()
  TP.EnsureDB()
  TP.db.members = TP.db.members or {}
  return TP.db.members
end

local function foldOf(playerKey)
  if TP.FoldName then
    return TP.FoldName(playerKey)
  end
  return ((TP.ShortName(playerKey) or ""):lower():gsub("[%s%-_]+", " "))
end

local function rowFor(playerKey)
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  if not playerKey then
    return nil, nil
  end
  local members = ensure()
  -- Reuse existing row with the same folded name (Bald Templar / Bald Templar- / Bald-Templar)
  local fold = foldOf(playerKey)
  if fold ~= "" and fold ~= "?" then
    for k, r in pairs(members) do
      if foldOf(k) == fold then
        return r, k
      end
    end
  end
  members[playerKey] = members[playerKey] or {}
  return members[playerKey], playerKey
end

local function mergeMemberRows(keep, drop)
  if not keep or not drop or keep == drop then
    return
  end
  for field, val in pairs(drop) do
    if keep[field] == nil then
      keep[field] = val
    elseif field == "firstSeen" or field == "joinedAt" then
      local a, b = tonumber(keep[field]), tonumber(val)
      if b and (not a or b < a) then
        keep[field] = b
      end
    elseif field == "lastOnlineAt" then
      local a, b = tonumber(keep[field]), tonumber(val)
      if b and (not a or b > a) then
        keep[field] = b
      end
    end
  end
end

--- One-shot: merge "Bald Templar-" into "Bald Templar-Realm" style keys.
function TP.Members.DedupeKeys()
  local members = ensure()
  local byFold = {}
  local remove = {}
  for key, row in pairs(members) do
    local fold = foldOf(key)
    if fold == "" or fold == "?" then
      -- skip
    elseif not byFold[fold] then
      byFold[fold] = key
    else
      local keepKey = byFold[fold]
      local keep = members[keepKey]
      mergeMemberRows(keep, row)
      -- Prefer the key without a trailing hyphen / with a real realm suffix
      local preferNew = key:find("-", 1, true) and not key:match("%-$")
        and (not keepKey:find("-", 1, true) or keepKey:match("%-$"))
      if preferNew then
        mergeMemberRows(row, keep)
        members[key] = row
        remove[keepKey] = true
        byFold[fold] = key
      else
        remove[key] = true
      end
    end
  end
  for key in pairs(remove) do
    members[key] = nil
  end
end

local function secondsFromYMDH(y, m, d, h)
  y = tonumber(y) or 0
  m = tonumber(m) or 0
  d = tonumber(d) or 0
  h = tonumber(h) or 0
  return (((y * 12 + m) * 30 + d) * 24 + h) * 3600
end

function TP.Members.Get(playerKey)
  local row = rowFor(playerKey)
  return row
end

--- True newcomers only (not the whole guild from the first roster seed).
--- Requires alertNew from a live join after bootstrap; dismissible; short window.
function TP.Members.NewCandidates(maxAgeDays)
  maxAgeDays = tonumber(maxAgeDays) or 3
  local members = ensure()
  TP.EnsureDB()
  local dismissed = TP.Members.DismissLookup and TP.Members.DismissLookup() or {}
  local now = TP.Now()
  local cutoff = now - (maxAgeDays * 86400)
  local out = {}
  local seen = {}
  for key, row in pairs(members) do
    local short = (TP.ShortName(key) or ""):lower()
    if short ~= "" and short ~= "?" and not seen[short] then
      seen[short] = true
      if dismissed[short] then
        -- officer cleared this card
      elseif row.alertNew then
        local first = tonumber(row.alertNewAt) or tonumber(row.firstSeen) or 0
        if first >= cutoff then
          local linked = false
          if TP.Discord and TP.Discord.IsLinked then
            linked = TP.Discord.IsLinked(key) and true or false
          end
          if not linked then
            table.insert(out, {
              personKey = key,
              firstSeen = first,
              short = TP.ShortName(key),
            })
          end
        end
      end
    end
  end
  table.sort(out, function(a, b)
    return (a.firstSeen or 0) > (b.firstSeen or 0)
  end)
  return out
end

local function dismissKey(personKey)
  local short = (TP.ShortName(personKey) or ""):lower()
  if short == "" or short == "?" then
    return nil
  end
  return short
end

--- Persist dismiss across /reload. Stores structured rows for undo.
function TP.Members.DismissAttention(personKey, kind)
  TP.EnsureDB()
  TP.db.attentionDismissed = TP.db.attentionDismissed or {}
  local short = dismissKey(personKey)
  if not short then
    return
  end
  local prev = TP.db.attentionDismissed[short]
  -- Legacy: bare number timestamp -> upgrade
  if type(prev) == "number" then
    prev = { at = prev, kind = "legacy" }
  end
  TP.db.attentionDismissed[short] = {
    at = TP.Now(),
    kind = kind or (prev and prev.kind) or "attention",
    personKey = TP.NormalizeKey(personKey) or personKey,
    short = TP.ShortName(personKey),
  }
  TP.db.attentionDismissStack = TP.db.attentionDismissStack or {}
  table.insert(TP.db.attentionDismissStack, 1, {
    short = short,
    at = TP.Now(),
    kind = kind or "attention",
    personKey = TP.NormalizeKey(personKey) or personKey,
  })
  while #TP.db.attentionDismissStack > 30 do
    table.remove(TP.db.attentionDismissStack)
  end
  local row = rowFor(personKey)
  if row then
    row.alertNew = nil
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end

function TP.Members.IsAttentionDismissed(personKey)
  TP.EnsureDB()
  local short = dismissKey(personKey)
  if not short then
    return false
  end
  local row = TP.db.attentionDismissed and TP.db.attentionDismissed[short]
  return row ~= nil
end

function TP.Members.UndoAttention(personKey)
  TP.EnsureDB()
  TP.db.attentionDismissed = TP.db.attentionDismissed or {}
  local short = dismissKey(personKey)
  if short then
    TP.db.attentionDismissed[short] = nil
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  TP.Print("Restored " .. (TP.ShortName(personKey) or "?") .. " on Needs attention.")
end

--- Undo the most recent dismiss (sticky across /reload via SavedVariables).
function TP.Members.UndoLastDismiss()
  TP.EnsureDB()
  TP.db.attentionDismissStack = TP.db.attentionDismissStack or {}
  local top = table.remove(TP.db.attentionDismissStack, 1)
  if not top then
    TP.Print("Nothing to undo.")
    return false
  end
  TP.db.attentionDismissed = TP.db.attentionDismissed or {}
  TP.db.attentionDismissed[top.short] = nil
  TP.Print("Undo dismiss: " .. (top.short or "?"))
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return true
end

function TP.Members.DismissedCount()
  TP.EnsureDB()
  local n = 0
  for _ in pairs(TP.db.attentionDismissed or {}) do
    n = n + 1
  end
  return n
end

function TP.Members.ClearNewcomerAlerts()
  local members = ensure()
  for _, row in pairs(members) do
    row.alertNew = nil
  end
  TP.EnsureDB()
  TP.db.attentionDismissed = TP.db.attentionDismissed or {}
  TP.Print("Cleared newcomer cards on Lead.")
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end

--- True if dismissed table entry exists (supports legacy number or row).
function TP.Members.DismissLookup()
  TP.EnsureDB()
  local raw = TP.db.attentionDismissed or {}
  local out = {}
  for short, v in pairs(raw) do
    if v then
      out[short] = true
    end
  end
  return out
end

--- Officer override for when someone actually joined (unix time).
function TP.Members.SetJoinedAt(playerKey, ts)
  if not TP.CanManagePact or not TP.CanManagePact() then
    TP.Print("Officers only.")
    return false
  end
  local row, key = rowFor(playerKey)
  if not row then
    return false
  end
  ts = tonumber(ts)
  if not ts or ts <= 0 then
    row.joinedAt = nil
    TP.Print("Cleared join date for " .. TP.ShortName(key))
  else
    row.joinedAt = ts
    TP.Print(string.format("Set join date for %s - %s", TP.ShortName(key), date("%Y-%m-%d", ts)))
  end
  if TP.Comm and TP.Comm.BroadcastMemberMeta then
    TP.Comm.BroadcastMemberMeta(key, row)
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

--- Set join date to N days ago (handy officer shortcut).
function TP.Members.SetJoinedDaysAgo(playerKey, days)
  days = tonumber(days)
  if not days or days < 0 then
    TP.Print("Usage: days ago >= 0")
    return false
  end
  return TP.Members.SetJoinedAt(playerKey, TP.Now() - days * 86400)
end

--- Officer UI: pick a tenure preset (or custom days) for a member.
function TP.Members.PromptTenure(playerKey, anchor)
  if not (TP.CanManagePact and TP.CanManagePact()) and not (TP.IsOfficer and TP.IsOfficer()) then
    TP.Print("Officers only.")
    return
  end
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  if not playerKey then
    return
  end
  local short = TP.ShortName(playerKey)
  local cur = TP.Members.TenureDays(playerKey) or 0
  local opts = {
    { label = "Today (0d)", value = "0" },
    { label = "7 days", value = "7" },
    { label = "14 days", value = "14" },
    { label = "30d Sellsword", value = "30" },
    { label = "45 days", value = "45" },
    { label = "60d Mercenary", value = "60" },
    { label = "90 days", value = "90" },
    { label = "Custom (now " .. cur .. "d)", value = "custom" },
  }
  local function apply(days)
    if TP.Members.SetJoinedDaysAgo(playerKey, days) then
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast(short .. " - " .. tostring(days) .. "d in guild", 3)
      end
    end
  end
  if TP.UI and TP.UI.OpenPicker then
    TP.UI.OpenPicker(anchor, "Tenure - " .. short, opts, function(value)
      if value == "custom" then
        if TP.Util and TP.Util.PromptNumber then
          TP.Util.PromptNumber("Days in guild for " .. short .. ":", tostring(cur), function(n)
            if n then
              apply(n)
            else
              TP.Print("Enter a number of days.")
            end
          end)
        end
      elseif value then
        apply(tonumber(value))
      end
    end)
  elseif TP.Util and TP.Util.PromptNumber then
    TP.Util.PromptNumber("Days in guild for " .. short .. ":", tostring(cur), function(n)
      if n then
        apply(n)
      end
    end)
  end
end

--- Earliest join/first-seen across this character and linked alts (auto-tracked).
function TP.Members.JoinedAt(playerKey)
  local members = ensure()
  local earliest = nil
  local function tsFor(key)
    key = TP.NormalizeKey(key) or key
    if not key then
      return nil
    end
    local row = members[key]
    if not row then
      local short = (TP.ShortName(key) or ""):lower()
      for k, r in pairs(members) do
        if (TP.ShortName(k) or ""):lower() == short then
          row = r
          break
        end
      end
    end
    if not row then
      return nil
    end
    return row.joinedAt or row.firstSeen
  end
  local function consider(key)
    local ts = tsFor(key)
    if ts and (not earliest or ts < earliest) then
      earliest = ts
    end
  end
  local person = TP.PersonKeyForPlayer(playerKey) or playerKey
  consider(person)
  consider(playerKey)
  local card = TP.Atlas and TP.Atlas.Get and TP.Atlas.Get(person)
  if card and card.alts then
    for _, alt in ipairs(card.alts) do
      consider(alt)
    end
  end
  return earliest
end

function TP.Members.TenureDays(playerKey)
  local joined = TP.Members.JoinedAt(playerKey)
  if not joined then
    return 0
  end
  local days = math.floor((TP.Now() - joined) / 86400)
  if days < 0 then
    days = 0
  end
  return days
end

function TP.Members.FormatTenure(playerKey)
  local joined = TP.Members.JoinedAt(playerKey)
  if not joined then
    return "tracking..."
  end
  local days = math.floor((TP.Now() - joined) / 86400)
  if days < 0 then
    days = 0
  end
  local row = rowFor(playerKey)
  local overridden = row and row.joinedAt and true or false
  if days < 1 then
    return overridden and "joined today" or "tracked today"
  end
  if days < 14 then
    return days .. "d tracked"
  end
  if days < 60 then
    return string.format("%dw tracked", math.floor(days / 7))
  end
  return string.format("%d mo tracked", math.floor(days / 30))
end

--- Seconds since last online (0 if online / unknown).
function TP.Members.OfflineSeconds(playerKey)
  local row = rowFor(playerKey)
  if not row then
    return nil
  end
  if row.online then
    return 0
  end
  if row.lastOnlineAt and row.lastOnlineAt > 0 then
    return math.max(0, TP.Now() - row.lastOnlineAt)
  end
  if row.rosterOfflineSec and row.rosterOfflineSec > 0 then
    return row.rosterOfflineSec
  end
  return nil
end

function TP.Members.FormatOffline(playerKey)
  local sec = TP.Members.OfflineSeconds(playerKey)
  if sec == nil then
    return "offline ?"
  end
  if sec == 0 then
    return "online"
  end
  local days = math.floor(sec / 86400)
  local hours = math.floor((sec % 86400) / 3600)
  if days >= 30 then
    return string.format("offline %d mo", math.floor(days / 30))
  end
  if days >= 1 then
    return string.format("offline %dd", days)
  end
  if hours >= 1 then
    return string.format("offline %dh", hours)
  end
  local mins = math.max(1, math.floor(sec / 60))
  return string.format("offline %dm", mins)
end

--- Called from Roster rebuild / GUILD_ROSTER_UPDATE.
--- Cheap path when only online/offline flips (login storms).
function TP.Members.IngestRosterRow(info)
  if not info or not info.key then
    return
  end
  local key = TP.NormalizeKey(info.key) or info.key
  local row
  row, key = rowFor(key)
  if not row then
    return
  end
  local now = TP.Now()
  local isNew = false
  if not row.firstSeen then
    row.firstSeen = now
    isNew = true
    -- Only flag Lead "new" after the roster has been seeded once.
    -- First scan stamps everyone with firstSeen - that must not flood Lead.
    TP.EnsureDB()
    if TP.db.membersBootstrapped and not TP.db._rosterSeeding then
      row.alertNew = true
      row.alertNewAt = now
    end
  end

  local wantOnline = info.online and true or false
  local rankSame = (row.rankIndex == info.rankIndex)
    and (not info.rankName or row.rankName == info.rankName)
  local levelSame = (not info.level or row.level == info.level)
  local classSame = (not info.class or row.class == info.class)

  -- Fast path: known member, only presence changed
  if not isNew and row.short and rankSame and levelSame and classSame then
    if wantOnline then
      row.online = true
      row.lastOnlineAt = now
      row.rosterOfflineSec = 0
    else
      if row.online then
        row.lastOfflineAt = now
      end
      row.online = false
      if info.offlineSec and info.offlineSec > 0 then
        row.rosterOfflineSec = info.offlineSec
        row.lastOnlineAt = now - info.offlineSec
      end
    end
    row.updated = now
    return
  end

  -- Always refresh from ShortName so Forever spaced names stay correct
  -- (older builds truncated "Bald Templar" to "Bald" via strsplit).
  row.short = TP.ShortName(key)
  if (not row.short or row.short == "?") and info.short then
    row.short = info.short
  end
  row.level = info.level or row.level
  row.class = info.class or row.class
  row.rankName = info.rankName or row.rankName
  row.rankIndex = info.rankIndex
  if wantOnline then
    row.online = true
    row.lastOnlineAt = now
    row.rosterOfflineSec = 0
  else
    row.online = false
    if not row.lastOfflineAt then
      row.lastOfflineAt = now
    end
    if info.offlineSec and info.offlineSec > 0 then
      row.rosterOfflineSec = info.offlineSec
      -- Approximate last online from Blizzard's last-online clock
      row.lastOnlineAt = now - info.offlineSec
    elseif row.lastOnlineAt == nil and row.firstSeen then
      -- Never saw them online; treat firstSeen as last known
      row.lastOnlineAt = row.firstSeen
    end
  end
  row.updated = now
  -- Share earliest firstSeen so the guild converges on real tracked tenure
  if isNew and TP.Comm and TP.Comm.BroadcastMemberMeta then
    TP.Comm.BroadcastMemberMeta(key, row)
  end
  -- Officers: one-shot notice when a brand-new character appears on the roster
  if isNew and TP.IsOfficer and TP.IsOfficer() then
    local short = TP.ShortName(key)
    local me = TP.PlayerKey and TP.PlayerKey()
    if me and TP.ShortName(me) ~= short then
      TP._newMemberNotices = TP._newMemberNotices or {}
      if not TP._newMemberNotices[short] then
        TP._newMemberNotices[short] = now
        TP.Print(
          string.format(
            "New on roster: |cffffd100%s|r - tenure tracking started. Discord: /pact verify",
            short
          )
        )
        if TP.UI and TP.UI.Toast then
          TP.UI.Toast("New: " .. short, 3.5)
        end
      end
    end
  end
end

--- Officers: toast when someone becomes eligible for the next rank (tenure / life / Discord).
function TP.Members.ScanThresholdAlerts()
  if not TP.IsOfficer or not TP.IsOfficer() then
    return
  end
  if not TP.Ranks or not TP.Ranks.Progress then
    return
  end
  TP.EnsureDB()
  TP.db.rankMeta = TP.db.rankMeta or {}
  local now = TP.Now()
  if TP._thresholdScanAt and (now - TP._thresholdScanAt) < 90 then
    return
  end
  TP._thresholdScanAt = now

  local seen = {}
  local members = (TP.Roster and TP.Roster.Members and TP.Roster.Members({})) or {}
  for _, m in ipairs(members) do
    local pk = TP.PersonKeyForPlayer(m.key) or m.key
    local short = (TP.ShortName(pk) or ""):lower()
    if short ~= "" and not seen[short] then
      seen[short] = true
      local prog = TP.Ranks.Progress(pk)
      if prog and prog.next then
        local meta = TP.db.rankMeta[pk] or {}
        local nextId = prog.next.id
        local ok = select(1, TP.Ranks.MeetsRequirements(pk, prog.next))
        if ok and meta.readyAlertId ~= nextId then
          meta.readyAlertId = nextId
          TP.db.rankMeta[pk] = meta
          TP.Print(
            string.format(
              "%s is ready for |cffffd100%s|r (%dd tracked - %d life). /pact promote %s",
              TP.ShortName(pk),
              prog.next.name,
              prog.tenureDays or 0,
              prog.score or 0,
              TP.ShortName(pk)
            )
          )
          if TP.UI and TP.UI.Toast then
            TP.UI.Toast(TP.ShortName(pk) .. " ready for " .. prog.next.name, 4.5)
          end
        elseif not ok then
          local needDays = tonumber(prog.next.minDays) or 0
          if needDays > 0 and (prog.tenureDays or 0) >= needDays and meta.dayAlertId ~= nextId then
            meta.dayAlertId = nextId
            TP.db.rankMeta[pk] = meta
            TP.Print(
              string.format(
                "%s hit |cffffd100%dd|r for %s - still needs contribution/Discord. /pact who %s",
                TP.ShortName(pk),
                needDays,
                prog.next.name,
                TP.ShortName(pk)
              )
            )
          end
        end
      end
    end
  end
end

function TP.Members.ApplyRemote(personKey, joinedAt, firstSeen)
  local row, key = rowFor(personKey)
  if not row then
    return
  end
  joinedAt = tonumber(joinedAt)
  firstSeen = tonumber(firstSeen)
  if joinedAt and joinedAt > 0 then
    if not row.joinedAt or joinedAt < row.joinedAt then
      row.joinedAt = joinedAt
    end
  end
  if firstSeen and firstSeen > 0 then
    if not row.firstSeen or firstSeen < row.firstSeen then
      row.firstSeen = firstSeen
    end
  end
end

--- Scan guild roster into member meta (safe to call often).
--- Prefer Roster's parsed rows so Forever online/zone quirks stay in one place.
function TP.Members.RefreshFromRoster()
  if not IsInGuild or not IsInGuild() then
    return
  end
  if TP.Roster and TP.Roster.Members then
    for _, m in ipairs(TP.Roster.Members() or {}) do
      TP.Members.IngestRosterRow(m)
    end
    return
  end
  -- Fallback only - prefer Roster.Members() above so parsing stays in one place.
  local n = GetNumGuildMembers and GetNumGuildMembers() or 0
  for i = 1, n do
    local name, rankName, rankIndex, level, classDisplay, zone, _, _, a9, a10, classFile =
      GetGuildRosterInfo(i)
    if name and name ~= "" then
      local online = nil
      if type(a9) == "boolean" then
        online = a9
      elseif type(a10) == "boolean" then
        online = a10
      else
        online = (a9 == 1 or a9 == "1")
      end
      local z = tostring(zone or ""):lower()
      if z == "offline" or z == "<offline>" then
        online = false
      end
      local key = TP.NormalizeKey(name)
      local offlineSec = nil
      if not online and GetGuildRosterLastOnline then
        local y, m, d, h = GetGuildRosterLastOnline(i)
        if y ~= nil then
          offlineSec = secondsFromYMDH(y, m, d, h)
        end
      end
      TP.Members.IngestRosterRow({
        key = key,
        short = TP.ShortName(key),
        level = level,
        rankName = rankName,
        rankIndex = rankIndex,
        online = online and true or false,
        offlineSec = offlineSec,
        class = classFile or classDisplay,
        zone = zone,
      })
    end
  end
end

function TP.Members.Init()
  if TP._membersHooked then
    return
  end
  TP._membersHooked = true
  TP.Members.DedupeKeys()
  local f = CreateFrame("Frame")
  -- Do NOT hook GUILD_ROSTER_UPDATE here - Roster.rebuildCache already ingests.
  -- A second full pass on every login/logout was a major lag source.
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
      TP.After(2, function()
        if TP.Roster and TP.Roster.Request then
          TP.Roster.Request(true)
        end
        TP.Members.DedupeKeys()
        -- One ingest after login is enough; roster events handle the rest
        TP.Members.RefreshFromRoster()
      end)
    end
  end)
end
