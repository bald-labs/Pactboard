--[[ Guild addon-channel sync (prefix Pact1).

  Classic/Forever limit ~255 bytes. We keep payloads <=240 and strip item links
  to plain names when a CRAFT/TRADE line would overflow.

  SYNCREQ replies are staggered + rate-limited so a full guild doesn't stampede.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Comm = {}

local PREFIX = "Pact1"
local MAX_LEN = 240

local syncState = {
  lastReplyAt = 0,
  lastReqAt = 0,
}

function TP.Comm.Init()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  elseif RegisterAddonMessagePrefix then
    RegisterAddonMessagePrefix(PREFIX)
  end
  TP.PREFIX = PREFIX
end

local function enc(s)
  return tostring(s or ""):gsub(";", ","):gsub("\n", " ")
end

local function plainWireItem(item)
  if TP.Util and TP.Util.PlainItemName then
    return TP.Util.PlainItemName(item)
  end
  local s = tostring(item or "")
  local name = s:match("%[(.-)%]")
  return name or s
end

local function send(msg)
  if not IsInGuild() then
    return false
  end
  msg = tostring(msg or "")
  if #msg > MAX_LEN then
    msg = string.sub(msg, 1, MAX_LEN)
  end
  local ok = pcall(function()
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
      C_ChatInfo.SendAddonMessage(PREFIX, msg, "GUILD")
    elseif SendAddonMessage then
      SendAddonMessage(PREFIX, msg, "GUILD")
    end
  end)
  return ok
end

local function sendCraft(entry)
  if not entry then
    return send("REFRESH;craft")
  end
  local item = enc(entry.item)
  local note = enc(entry.note)
  local fmt = "CRAFT;%s;%s;%s;%s;%d;%d;%s;%s;%d"
  local msg = string.format(
    fmt,
    entry.id,
    entry.status or "open",
    entry.requester or "",
    entry.crafter or "-",
    entry.matsReady and 1 or 0,
    entry.created or TP.Now(),
    item,
    note,
    entry.pinned and 1 or 0
  )
  if #msg > MAX_LEN then
    item = enc(plainWireItem(entry.item))
    note = enc(tostring(entry.note or ""):sub(1, 40))
    msg = string.format(
      fmt,
      entry.id,
      entry.status or "open",
      entry.requester or "",
      entry.crafter or "-",
      entry.matsReady and 1 or 0,
      entry.created or TP.Now(),
      item,
      note,
      entry.pinned and 1 or 0
    )
  end
  return send(msg)
end

local function sendTrade(entry)
  if not entry then
    return send("REFRESH;trade")
  end
  local delivery = (TP.Trade and TP.Trade.NormalizeDelivery and TP.Trade.NormalizeDelivery(entry.delivery))
    or entry.delivery
    or "Meet"
  local item = enc(entry.item)
  local note = enc(entry.note)
  local price = enc(entry.price)
  local fmt = "TRADE;%s;%s;%s;%s;%s;%d;%s;%s;%s;%d"
  local msg = string.format(
    fmt,
    entry.id,
    entry.status or "open",
    entry.seller or "",
    entry.buyer or "-",
    price,
    entry.created or TP.Now(),
    item,
    note,
    enc(delivery),
    entry.pinned and 1 or 0
  )
  if #msg > MAX_LEN then
    item = enc(plainWireItem(entry.item))
    note = enc(tostring(entry.note or ""):sub(1, 40))
    msg = string.format(
      fmt,
      entry.id,
      entry.status or "open",
      entry.seller or "",
      entry.buyer or "-",
      price,
      entry.created or TP.Now(),
      item,
      note,
      enc(delivery),
      entry.pinned and 1 or 0
    )
  end
  return send(msg)
end

local function nameDelay(key)
  key = tostring(key or "Z")
  local h = 0
  for i = 1, math.min(#key, 12) do
    h = h + string.byte(key, i)
  end
  return (h % 16) * 0.35 -- 0-5.25s stagger
end

local function upsertById(list, entry, maxKeep)
  maxKeep = maxKeep or 60
  for i, existing in ipairs(list) do
    if existing.id == entry.id then
      if (not entry.delivery or entry.delivery == "") and existing.delivery then
        entry.delivery = existing.delivery
      end
      if (not entry.note or entry.note == "") and existing.note then
        entry.note = existing.note
      end
      -- Prefer richer item link if remote sent a plain name
      if entry.item and existing.item and not entry.item:find("|H", 1, true) and existing.item:find("|H", 1, true) then
        local plain = plainWireItem(existing.item)
        if plain == entry.item or existing.item:find(entry.item, 1, true) then
          entry.item = existing.item
        end
      end
      if entry.pinned == nil and existing.pinned then
        entry.pinned = existing.pinned
      end
      list[i] = entry
      return
    end
  end
  table.insert(list, 1, entry)
  while #list > maxKeep do
    table.remove(list)
  end
end

local function markSync()
  TP.EnsureDB()
  TP.db.settings = TP.db.settings or {}
  TP.db.settings.lastSyncAt = TP.Now()
end

local function detachAlt(altKey, keepMain)
  for mainKey, pdata in pairs(TP.db.persons or {}) do
    if mainKey ~= keepMain and pdata then
      if pdata.alts then
        for i = #pdata.alts, 1, -1 do
          if pdata.alts[i] == altKey then
            table.remove(pdata.alts, i)
          end
        end
      end
      if pdata.verified then
        pdata.verified[altKey] = nil
      end
    end
  end
  if TP.db.persons[altKey] and altKey ~= keepMain then
    TP.db.persons[altKey] = nil
  end
end

local function applyPerson(main, updated, tags, note, officerNote, altsCsv, verifiedCsv)
  if not main or main == "" then
    return
  end
  TP.EnsureDB()
  local data = TP.db.persons[main]
  if not data then
    data = { main = main, alts = {}, verified = {}, publicNote = "", tags = "", officerNote = "" }
    TP.db.persons[main] = data
  end
  local remoteAt = tonumber(updated) or 0
  local localAt = tonumber(data._updated) or 0
  if remoteAt > 0 and localAt > remoteAt then
    return -- local edits are newer
  end
  if tags ~= nil then
    data.tags = tags
  end
  if note ~= nil then
    data.publicNote = note
  end
  if officerNote ~= nil then
    data.officerNote = officerNote
  end
  -- When alts field is present (including empty), replace local list so unlinks sync
  if altsCsv ~= nil then
    local newAlts = {}
    local seen = {}
    if altsCsv ~= "" then
      for alt in string.gmatch(altsCsv, "[^,]+") do
        alt = tostring(alt):gsub("^%s+", ""):gsub("%s+$", "")
        if alt ~= "" and not seen[alt] then
          seen[alt] = true
          detachAlt(alt, main)
          table.insert(newAlts, alt)
        end
      end
    end
    data.alts = newAlts
  end
  if verifiedCsv ~= nil then
    local newVerified = {}
    if verifiedCsv ~= "" then
      for alt in string.gmatch(verifiedCsv, "[^,]+") do
        alt = tostring(alt):gsub("^%s+", ""):gsub("%s+$", "")
        if alt ~= "" then
          newVerified[alt] = true
        end
      end
    end
    data.verified = newVerified
  end
  if remoteAt > 0 then
    data._updated = remoteAt
  end
end

function TP.Comm.MarkSync()
  markSync()
end

function TP.Comm.LastSyncAt()
  TP.EnsureDB()
  return (TP.db.settings and TP.db.settings.lastSyncAt) or 0
end

function TP.Comm.RequestSync()
  local now = TP.Now()
  if syncState.lastReqAt > 0 and (now - syncState.lastReqAt) < 8 then
    TP.Print("Sync already requested - wait a moment.")
    return
  end
  syncState.lastReqAt = now
  send("SYNCREQ")
end

function TP.Comm.BroadcastContribution(personKey, lifetime, delta, reason)
  send(string.format("CONTRIB;%s;%d;%d;%s", personKey, lifetime, delta or 0, enc(reason)))
end

function TP.Comm.BroadcastRankPromote(personKey, rankId)
  send(string.format("RANK;%s;%s", personKey, rankId))
end

function TP.Comm.BroadcastCraft(entry)
  sendCraft(entry)
end

function TP.Comm.BroadcastTrade(entry)
  sendTrade(entry)
end

function TP.Comm.BroadcastCraftDel(id)
  send("CRAFTDEL;" .. tostring(id))
end

function TP.Comm.BroadcastTradeDel(id)
  send("TRADEDEL;" .. tostring(id))
end

local function sendGroup(entry)
  if not entry then
    return send("REFRESH;group")
  end
  -- GROUP;id;status;mode;kind;poster;created;activity;role;need;note;needT;needH;needD;joined
  local joined = ""
  if TP.Groups and TP.Groups.PackJoined then
    joined = TP.Groups.PackJoined(entry)
  end
  local fmt = "GROUP;%s;%s;%s;%s;%s;%d;%s;%s;%s;%s;%d;%d;%d;%s"
  local msg = string.format(
    fmt,
    entry.id,
    entry.status or "open",
    entry.mode or "lfm",
    entry.kind or "dungeon",
    entry.poster or "",
    entry.created or TP.Now(),
    enc(entry.activity),
    enc(entry.role or "Any"),
    enc(entry.need or ""),
    enc(entry.note or ""),
    tonumber(entry.needTank) or 0,
    tonumber(entry.needHeal) or 0,
    tonumber(entry.needDps) or 0,
    enc(joined)
  )
  if #msg > MAX_LEN then
    joined = tostring(joined):sub(1, 40)
    msg = string.format(
      fmt,
      entry.id,
      entry.status or "open",
      entry.mode or "lfm",
      entry.kind or "dungeon",
      entry.poster or "",
      entry.created or TP.Now(),
      enc(tostring(entry.activity or ""):sub(1, 30)),
      enc(entry.role or "Any"),
      enc(tostring(entry.need or ""):sub(1, 16)),
      enc(tostring(entry.note or ""):sub(1, 20)),
      tonumber(entry.needTank) or 0,
      tonumber(entry.needHeal) or 0,
      tonumber(entry.needDps) or 0,
      enc(joined)
    )
  end
  return send(msg)
end

function TP.Comm.BroadcastGroup(entry)
  sendGroup(entry)
end

function TP.Comm.BroadcastGroupDel(id)
  send("GROUPDEL;" .. tostring(id))
end

function TP.Comm.BroadcastProfileField(key, value)
  local live = TP.Profile and TP.Profile.Live() or {}
  send(string.format("PROF;%s;%d;%s", key, live._updated or TP.Now(), enc(value)))
end

function TP.Comm.BroadcastWeight(key, value)
  send(string.format("WEIGHT;%s;%d", key, value))
end

function TP.Comm.BroadcastRankMin(rankId, minLifetime)
  send(string.format("RANKMIN;%s;%d", rankId, minLifetime))
end

function TP.Comm.BroadcastRankUpsert(rank)
  if not rank or not rank.id then
    return
  end
  send(
    string.format(
      "RANKDEF;%s;%s;%d;%s;%d;%d;%d",
      rank.id,
      enc(rank.name),
      tonumber(rank.minLifetime) or 0,
      rank.blizzardIndex ~= nil and tostring(rank.blizzardIndex) or "-",
      tonumber(rank.minDays) or 0,
      rank.requireDiscord and 1 or 0,
      rank.officerOnly and 1 or 0
    )
  )
end

function TP.Comm.BroadcastDiscordLinked(personKey, row)
  row = row or {}
  send(
    string.format(
      "DISCORD;%s;%d;%d;%s",
      personKey,
      tonumber(row.at) or TP.Now(),
      row.swornPromoted and 1 or 0,
      enc(row.discord or "")
    )
  )
end

function TP.Comm.BroadcastMemberMeta(personKey, row)
  row = row or {}
  send(
    string.format(
      "MEMBER;%s;%d;%d",
      personKey,
      tonumber(row.joinedAt) or 0,
      tonumber(row.firstSeen) or 0
    )
  )
end

function TP.Comm.BroadcastRankDel(rankId)
  send("RANKDEL;" .. tostring(rankId))
end

function TP.Comm.BroadcastPendingAlt(id, main, alt, code)
  send(string.format("PENDALT;%s;%s;%s;%s", id, main, alt, code))
end

function TP.Comm.BroadcastPendingClear(id)
  send(string.format("PENDCLR;%s", id))
end

function TP.Comm.BroadcastAltVerified(main, alt, pendingId)
  send(string.format("ALTVER;%s;%s;%s", main, alt, tostring(pendingId or "")))
end

function TP.Comm.BroadcastAltRemoved(main, alt)
  send(string.format("ALTREM;%s;%s", main, alt))
end

function TP.Comm.BroadcastAlert(kind, targetKey, item, actorKey)
  send(string.format("ALERT;%s;%s;%s;%s", kind or "craft", targetKey or "", enc(item), actorKey or ""))
end

function TP.Comm.BroadcastAltInvite(entry)
  if not entry or not entry.id then
    return
  end
  send(
    string.format(
      "ALTINV;%s;%s;%s;%s;%s;%d;%s",
      entry.id,
      entry.status or "open",
      entry.requester or "",
      enc(entry.altName),
      enc(entry.note),
      tonumber(entry.created) or TP.Now(),
      entry.invitedBy or "-"
    )
  )
end

function TP.Comm.BroadcastAltInviteDel(id)
  send("ALTINVDEL;" .. tostring(id))
end

function TP.Comm.BroadcastLayerReq(entry)
  if not entry then
    return false
  end
  return send(
    string.format(
      "LAYERREQ;%s;%s;%s;%d;%s",
      entry.id or "",
      entry.requester or "",
      enc(entry.zone),
      entry.created or TP.Now(),
      enc(entry.note)
    )
  )
end

function TP.Comm.BroadcastLayerOk(id, host)
  return send(string.format("LAYEROK;%s;%s", id or "", host or ""))
end

function TP.Comm.BroadcastLayerDel(id)
  return send(string.format("LAYERDEL;%s", id or ""))
end

function TP.Comm.BroadcastWeekReset(weekId)
  send(string.format("WEEKRESET;%s", weekId or TP.WeekId()))
end

--- Atlas card (tags / notes / alts) - truncated to fit the wire.
function TP.Comm.BroadcastPerson(mainKey)
  TP.EnsureDB()
  mainKey = TP.NormalizeKey(mainKey) or mainKey
  local data = TP.db.persons and TP.db.persons[mainKey]
  if not data then
    return
  end
  data._updated = TP.Now()
  local alts = table.concat(data.alts or {}, ",")
  local verified = {}
  for k, v in pairs(data.verified or {}) do
    if v then
      table.insert(verified, k)
    end
  end
  table.sort(verified)
  local tags = enc(tostring(data.tags or ""):sub(1, 60))
  local note = enc(tostring(data.publicNote or ""):sub(1, 80))
  local onote = enc(tostring(data.officerNote or ""):sub(1, 60))
  local msg = string.format(
    "PERSON;%s;%d;%s;%s;%s;%s;%s",
    mainKey,
    data._updated,
    tags,
    note,
    onote,
    enc(alts),
    enc(table.concat(verified, ","))
  )
  if #msg > MAX_LEN then
    -- Drop officer note + trim alts list
    local shortAlts = enc(table.concat(data.alts or {}, ","):sub(1, 80))
    msg = string.format(
      "PERSON;%s;%d;%s;%s;;%s;%s",
      mainKey,
      data._updated,
      tags,
      enc(tostring(data.publicNote or ""):sub(1, 40)),
      shortAlts,
      enc(table.concat(verified, ","):sub(1, 80))
    )
  end
  send(msg)
end

local function replyToSyncReq()
  local now = TP.Now()
  if syncState.lastReplyAt > 0 and (now - syncState.lastReplyAt) < 45 then
    return
  end
  syncState.lastReplyAt = now
  TP.EnsureDB()

  local entries = {}
  for person, score in pairs(TP.db.contribution or {}) do
    table.insert(entries, { person = person, score = score })
  end
  table.sort(entries, function(x, y)
    return x.score > y.score
  end)
  for i = 1, math.min(5, #entries) do
    local e = entries[i]
    send(string.format("CONTRIB;%s;%d;0;sync", e.person, e.score))
  end

  local live = TP.Profile and TP.Profile.Live() or {}
  for _, key in ipairs({ "discordInvite", "verifySecret", "tagline", "craftPolicy", "tradePolicy", "guildName" }) do
    if live[key] and tostring(live[key]) ~= "" then
      send(string.format("PROF;%s;%d;%s", key, live._updated or 0, enc(tostring(live[key]):sub(1, 160))))
    end
  end

  if TP.Ranks and TP.Ranks.List then
    for i, r in ipairs(TP.Ranks.List()) do
      if i <= 10 then
        TP.After(0.08 * i, function()
          TP.Comm.BroadcastRankUpsert(r)
        end)
      end
    end
  end

  -- Atlas cards with content (specialty / notes / alts)
  local personPush = {}
  for mainKey, data in pairs(TP.db.persons or {}) do
    local interesting = (data.tags and data.tags ~= "")
      or (data.publicNote and data.publicNote ~= "")
      or (data.alts and #data.alts > 0)
    if interesting then
      table.insert(personPush, mainKey)
    end
  end
  table.sort(personPush)
  for i, mainKey in ipairs(personPush) do
    if i > 12 then
      break
    end
    TP.After(0.12 * i, function()
      TP.Comm.BroadcastPerson(mainKey)
    end)
  end

  local pushList = {}
  for _, c in ipairs(TP.db.crafts or {}) do
    if c.status == "open" or c.status == "claimed" then
      table.insert(pushList, { kind = "craft", row = c })
    end
  end
  for _, t in ipairs(TP.db.trades or {}) do
    if t.status == "open" or t.status == "claimed" then
      table.insert(pushList, { kind = "trade", row = t })
    end
  end
  for _, g in ipairs(TP.db.groups or {}) do
    if g.status == "open" then
      table.insert(pushList, { kind = "group", row = g })
    end
  end
  for _, inv in ipairs(TP.db.altInvites or {}) do
    if inv.status == "open" then
      table.insert(pushList, { kind = "altinv", row = inv })
    end
  end
  local maxPush = 16
  for idx, item in ipairs(pushList) do
    if idx > maxPush then
      break
    end
    local delay = 0.5 + (idx - 1) * 0.2
    local kind, row = item.kind, item.row
    TP.After(delay, function()
      if kind == "craft" then
        TP.Comm.BroadcastCraft(row)
      elseif kind == "trade" then
        TP.Comm.BroadcastTrade(row)
      elseif kind == "altinv" then
        TP.Comm.BroadcastAltInvite(row)
      else
        TP.Comm.BroadcastGroup(row)
      end
    end)
  end
end

function TP.Comm.OnAddonMessage(prefix, message, channel, sender)
  if prefix ~= PREFIX and prefix ~= "Haven1" and prefix ~= "ThePact2" and prefix ~= "ThePact1" and prefix ~= "Pact0" then
    return
  end
  if not message then
    return
  end
  local selfKey = TP.PlayerKey()
  local senderKey = TP.NormalizeKey(sender)
  if senderKey and selfKey and senderKey == selfKey then
    return
  end

  local kind, a, b, c, d, e, f, g, h, i, j, k, l, m, n = strsplit(";", message)
  TP.EnsureDB()
  -- Only mark sync when we actually receive peer data (not our own request echo)
  if kind ~= "SYNCREQ" then
    markSync()
  end

  if kind == "CRAFT" and a and b then
    local entry = {
      id = a,
      status = b,
      requester = c,
      crafter = (d and d ~= "-") and d or nil,
      matsReady = (tonumber(e) or 0) == 1,
      created = tonumber(f) or TP.Now(),
      item = g or "?",
      note = h or "",
    }
    if i ~= nil and i ~= "" then
      entry.pinned = (tonumber(i) or 0) == 1
    end
    if entry.status == "done" then
      entry.doneAt = TP.Now()
    end
    upsertById(TP.db.crafts, entry)
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "TRADE" and a and b then
    local entry = {
      id = a,
      status = b,
      seller = c,
      buyer = (d and d ~= "-") and d or nil,
      price = e or "",
      created = tonumber(f) or TP.Now(),
      item = g or "?",
      note = h or "",
      delivery = (TP.Trade and TP.Trade.NormalizeDelivery and TP.Trade.NormalizeDelivery(i)) or (i or "Meet"),
    }
    if j ~= nil and j ~= "" then
      entry.pinned = (tonumber(j) or 0) == 1
    end
    if entry.status == "done" then
      entry.doneAt = TP.Now()
    end
    upsertById(TP.db.trades, entry)
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "CRAFTDEL" and a then
    for idx, row in ipairs(TP.db.crafts) do
      if row.id == a then
        table.remove(TP.db.crafts, idx)
        break
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "TRADEDEL" and a then
    for idx, row in ipairs(TP.db.trades) do
      if row.id == a then
        table.remove(TP.db.trades, idx)
        break
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "GROUP" and a and b then
    -- id;status;mode;kind;poster;created;activity;role;need;note;needT;needH;needD;joined
    local entry = {
      id = a,
      status = b,
      mode = c or "lfm",
      kind = d or "dungeon",
      poster = e or "",
      created = tonumber(f) or TP.Now(),
      activity = g or "?",
      role = h or "Any",
      need = i or "",
      note = j or "",
      needTank = tonumber(k) or 0,
      needHeal = tonumber(l) or 0,
      needDps = tonumber(m) or 0,
      joined = (TP.Groups and TP.Groups.UnpackJoined and TP.Groups.UnpackJoined(n)) or {},
    }
    if TP.Groups and TP.Groups.Upsert then
      TP.Groups.Upsert(entry)
    else
      TP.db.groups = TP.db.groups or {}
      upsertById(TP.db.groups, entry)
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "GROUPDEL" and a then
    TP.db.groups = TP.db.groups or {}
    for idx, row in ipairs(TP.db.groups) do
      if row.id == a then
        table.remove(TP.db.groups, idx)
        break
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "CONTRIB" and a and b then
    local personKey = a
    local lifetime = tonumber(b) or 0
    local delta = tonumber(c) or 0
    local localLife = TP.db.contribution[TP.PersonKeyForPlayer(personKey)] or 0
    if lifetime > localLife then
      local person = TP.PersonKeyForPlayer(personKey)
      local before = localLife
      TP.db.contribution[person] = lifetime
      if delta > 0 then
        TP.db.week.scores[person] = (TP.db.week.scores[person] or 0) + delta
      end
      if TP.Ranks then
        TP.Ranks.OnContributionChanged(person, before, lifetime)
      end
      if TP.UI then
        TP.UI.Refresh()
      end
    end
  elseif kind == "RANK" and a and b then
    if TP.Ranks then
      TP.Ranks.MarkPromoted(a, b)
      if TP.UI then
        TP.UI.Refresh()
      end
    end
  elseif kind == "PROF" and a then
    if TP.Profile then
      TP.Profile.ApplyRemote(a, c or "", tonumber(b))
      if TP.UI then
        TP.UI.Refresh()
      end
    end
  elseif kind == "WEIGHT" and a and b then
    local live = TP.Profile.Live()
    live.weekWeights = live.weekWeights or {}
    live.weekWeights[a] = tonumber(b) or 0
  elseif kind == "RANKMIN" and a and b then
    if TP.Ranks and TP.Ranks.EnsureLive then
      TP.Ranks.EnsureLive()
    end
    local live = TP.Profile.Live()
    live.ranks = live.ranks or {}
    for _, r in ipairs(live.ranks) do
      if r.id == a then
        r.minLifetime = tonumber(b) or r.minLifetime
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "RANKDEF" and a then
    if TP.Ranks and TP.Ranks.EnsureLive then
      TP.Ranks.EnsureLive()
    end
    local live = TP.Profile.Live()
    local found
    for _, r in ipairs(live.ranks) do
      if r.id == a then
        found = r
        break
      end
    end
    if not found then
      found = { id = a }
      table.insert(live.ranks, found)
    end
    found.name = b ~= "" and b or found.name or a
    found.minLifetime = tonumber(c) or found.minLifetime or 0
    if d and d ~= "-" and d ~= "" then
      found.blizzardIndex = tonumber(d)
    end
    if e ~= nil and e ~= "" then
      found.minDays = tonumber(e) or found.minDays or 0
    end
    if f ~= nil and f ~= "" then
      found.requireDiscord = (tonumber(f) or 0) == 1
    end
    if g ~= nil and g ~= "" then
      found.officerOnly = (tonumber(g) or 0) == 1
    end
    table.sort(live.ranks, function(x, y)
      return (x.minLifetime or 0) < (y.minLifetime or 0)
    end)
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "DISCORD" and a then
    TP.db.discordLinked = TP.db.discordLinked or {}
    local personKey = TP.PersonKeyForPlayer(a) or a
    local row = TP.db.discordLinked[personKey] or {}
    local wasLinked = row.at ~= nil
    row.at = tonumber(b) or row.at or TP.Now()
    local nowSworn = (tonumber(c) or 0) == 1
    local becameSworn = nowSworn and not row.swornPromoted
    row.swornPromoted = nowSworn or row.swornPromoted
    if d and d ~= "" then
      row.discord = d
    end
    TP.db.discordLinked[personKey] = row
    if TP.IsOfficer and TP.IsOfficer() then
      if not wasLinked and not row.swornPromoted then
        TP.Print(
          string.format(
            "%s linked Discord - promote to Sworn Blade: |cffffff00/pact sworn %s|r",
            TP.ShortName(personKey),
            TP.ShortName(personKey)
          )
        )
        if TP.UI and TP.UI.Toast then
          TP.UI.Toast(TP.ShortName(personKey) .. " Discord linked", 4)
        end
      elseif becameSworn then
        TP.Print(string.format("%s marked Sworn Blade (Discord).", TP.ShortName(personKey)))
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "RANKDEL" and a then
    local live = TP.Profile.Live()
    live.ranks = live.ranks or {}
    for idx, r in ipairs(live.ranks) do
      if r.id == a then
        table.remove(live.ranks, idx)
        break
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "PENDALT" and a and b and c then
    TP.db.pendingAlts = TP.db.pendingAlts or {}
    TP.db.pendingAlts[a] = { id = a, main = b, alt = c, code = d or "", created = TP.Now() }
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "PENDCLR" and a then
    if TP.db.pendingAlts then
      TP.db.pendingAlts[a] = nil
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "ALTINV" and a and b then
    local prev = TP.AltInvite and TP.AltInvite.Find and TP.AltInvite.Find(a)
    local wasOpen = prev and prev.status == "open"
    local entry = {
      id = a,
      status = b,
      requester = c or "",
      altName = d or "?",
      note = e or "",
      created = tonumber(f) or TP.Now(),
      invitedBy = (g and g ~= "-") and g or nil,
    }
    if TP.AltInvite and TP.AltInvite.Upsert then
      TP.AltInvite.Upsert(entry)
    else
      TP.db.altInvites = TP.db.altInvites or {}
      local found = false
      for i, row in ipairs(TP.db.altInvites) do
        if row.id == a then
          TP.db.altInvites[i] = entry
          found = true
          break
        end
      end
      if not found then
        table.insert(TP.db.altInvites, 1, entry)
      end
    end
    if entry.status == "open" and not wasOpen then
      TP.Print(
        string.format(
          "|cffffd100Alt invite:|r %s needs |cffffd100%s|r in the guild - Atlas -> Invite",
          TP.ShortName(entry.requester),
          tostring(entry.altName)
        )
      )
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast("Invite needed - " .. tostring(entry.altName), 4)
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "ALTINVDEL" and a then
    TP.db.altInvites = TP.db.altInvites or {}
    for idx, row in ipairs(TP.db.altInvites) do
      if row.id == a then
        table.remove(TP.db.altInvites, idx)
        break
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "ALTVER" and a and b then
    detachAlt(b, a)
    if not TP.db.persons[a] then
      TP.db.persons[a] = { main = a, alts = {}, verified = {}, publicNote = "", tags = "", officerNote = "" }
    end
    local data = TP.db.persons[a]
    data.alts = data.alts or {}
    data.verified = data.verified or {}
    local found = false
    for _, x in ipairs(data.alts) do
      if x == b then
        found = true
        break
      end
    end
    if not found then
      table.insert(data.alts, b)
    end
    data.verified[b] = true
    data._updated = TP.Now()
    if c and c ~= "" and c ~= "officer" and TP.db.pendingAlts then
      TP.db.pendingAlts[c] = nil
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "ALTREM" and a and b then
    local data = TP.db.persons and TP.db.persons[a]
    if data and data.alts then
      for idx = #data.alts, 1, -1 do
        if data.alts[idx] == b then
          table.remove(data.alts, idx)
        end
      end
      if data.verified then
        data.verified[b] = nil
      end
      data._updated = TP.Now()
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "MEMBER" and a then
    if TP.Members and TP.Members.ApplyRemote then
      TP.Members.ApplyRemote(a, b, c)
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "PERSON" and a then
    applyPerson(a, b, c, d, e, f, g)
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "WEEKRESET" then
    local wid = a
    if wid and wid ~= "" then
      TP.db.week = { weekId = wid, scores = {}, events = {} }
    else
      TP.db.week = { weekId = TP.WeekId(), scores = {}, events = {} }
    end
    TP.Print("Week scores reset by " .. TP.ShortName(senderKey or sender or "?"))
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "REFRESH" then
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "LAYERREQ" and a and b then
    if TP.Layer and TP.Layer.ApplyRemote then
      TP.Layer.ApplyRemote({
        id = a,
        requester = b,
        zone = c or "?",
        created = tonumber(d) or TP.Now(),
        note = e or "",
        status = "open",
      })
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "LAYEROK" and a then
    if TP.Layer and TP.Layer.ApplyOk then
      TP.Layer.ApplyOk(a, b)
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "LAYERDEL" and a then
    if TP.Layer and TP.Layer.ApplyDel then
      TP.Layer.ApplyDel(a)
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "ALERT" and a and b then
    local me = TP.PlayerKey()
    if me and b == me then
      local what = a == "trade" and "trade" or "craft"
      local line = string.format(
        "Your %s was claimed: %s by %s",
        what,
        c or "?",
        TP.ShortName(d or "?")
      )
      TP.Print(
        string.format(
          "Your %s was claimed: |cffffd100%s|r by |cffffd100%s|r",
          what,
          c or "?",
          TP.ShortName(d or "?")
        )
      )
      if TP.UI and TP.UI.Ding then
        TP.UI.Ding(line)
      end
      if TP.Discord and TP.Discord.Alert then
        TP.Discord.Alert(what, c or "?", d)
      end
      if TP.Settings and TP.Settings.Get("alertJump") and TP.UI and TP.UI.ShowTab then
        TP.UI.ShowTab(what == "trade" and "trade" or "craft")
      elseif TP.UI and TP.UI.Refresh then
        TP.UI.Refresh()
      end
    end
  elseif kind == "SYNCREQ" then
    local delay = nameDelay(selfKey)
    -- Officers reply sooner so they usually win the stampede
    if TP.IsOfficer and TP.IsOfficer() then
      delay = delay * 0.35
    end
    TP.After(delay, function()
      replyToSyncReq()
    end)
  end
end
