Pactboard = Pactboard or {}
local TP = Pactboard
TP.Comm = {}

local PREFIX = "Pact1"

function TP.Comm.Init()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  elseif RegisterAddonMessagePrefix then
    RegisterAddonMessagePrefix(PREFIX)
  end
  TP.PREFIX = PREFIX
end

local function send(msg)
  if not IsInGuild() then
    return
  end
  msg = string.sub(tostring(msg), 1, 240)
  local ok = pcall(function()
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
      C_ChatInfo.SendAddonMessage(PREFIX, msg, "GUILD")
    elseif SendAddonMessage then
      SendAddonMessage(PREFIX, msg, "GUILD")
    end
  end)
  return ok
end

local function enc(s)
  return tostring(s or ""):gsub(";", ","):gsub("\n", " ")
end

function TP.Comm.RequestSync()
  send("SYNCREQ")
end

function TP.Comm.BroadcastContribution(personKey, lifetime, delta, reason)
  send(string.format("CONTRIB;%s;%d;%d;%s", personKey, lifetime, delta or 0, enc(reason)))
end

function TP.Comm.BroadcastRankPromote(personKey, rankId)
  send(string.format("RANK;%s;%s", personKey, rankId))
end

local function upsertById(list, entry, maxKeep)
  maxKeep = maxKeep or 60
  for i, existing in ipairs(list) do
    if existing.id == entry.id then
      -- Keep richer local fields when remote omits them
      if (not entry.delivery or entry.delivery == "") and existing.delivery then
        entry.delivery = existing.delivery
      end
      if (not entry.note or entry.note == "") and existing.note then
        entry.note = existing.note
      end
      -- Older clients omit pin; keep local pin unless remote sent an explicit flag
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

function TP.Comm.MarkSync()
  markSync()
end

function TP.Comm.LastSyncAt()
  TP.EnsureDB()
  return (TP.db.settings and TP.db.settings.lastSyncAt) or 0
end

function TP.Comm.BroadcastCraft(entry)
  if entry then
    send(
      string.format(
        "CRAFT;%s;%s;%s;%s;%d;%d;%s;%s;%d",
        entry.id,
        entry.status or "open",
        entry.requester or "",
        entry.crafter or "-",
        entry.matsReady and 1 or 0,
        entry.created or TP.Now(),
        enc(entry.item),
        enc(entry.note),
        entry.pinned and 1 or 0
      )
    )
  else
    send("REFRESH;craft")
  end
end

function TP.Comm.BroadcastTrade(entry)
  if entry then
    local delivery = (TP.Trade and TP.Trade.NormalizeDelivery and TP.Trade.NormalizeDelivery(entry.delivery))
      or entry.delivery
      or "Meet"
    send(
      string.format(
        "TRADE;%s;%s;%s;%s;%s;%d;%s;%s;%s;%d",
        entry.id,
        entry.status or "open",
        entry.seller or "",
        entry.buyer or "-",
        enc(entry.price),
        entry.created or TP.Now(),
        enc(entry.item),
        enc(entry.note),
        enc(delivery),
        entry.pinned and 1 or 0
      )
    )
  else
    send("REFRESH;trade")
  end
end

function TP.Comm.BroadcastCraftDel(id)
  send("CRAFTDEL;" .. tostring(id))
end

function TP.Comm.BroadcastTradeDel(id)
  send("TRADEDEL;" .. tostring(id))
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
      "RANKDEF;%s;%s;%d;%s",
      rank.id,
      enc(rank.name),
      tonumber(rank.minLifetime) or 0,
      rank.blizzardIndex ~= nil and tostring(rank.blizzardIndex) or "-"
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

function TP.Comm.BroadcastAlert(kind, targetKey, item, actorKey)
  send(string.format("ALERT;%s;%s;%s;%s", kind or "craft", targetKey or "", enc(item), actorKey or ""))
end

function TP.Comm.OnAddonMessage(prefix, message, channel, sender)
  -- Accept legacy The Pact prefixes so mixed-version guilds still sync.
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

  local kind, a, b, c, d, e, f, g, h, i, j = strsplit(";", message)
  TP.EnsureDB()
  markSync()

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
    -- nil when older clients omit the pin field (preserve local pin on upsert)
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
    for i, row in ipairs(TP.db.crafts) do
      if row.id == a then
        table.remove(TP.db.crafts, i)
        break
      end
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "TRADEDEL" and a then
    for i, row in ipairs(TP.db.trades) do
      if row.id == a then
        table.remove(TP.db.trades, i)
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
    else
      found.blizzardIndex = found.blizzardIndex
    end
    table.sort(live.ranks, function(x, y)
      return (x.minLifetime or 0) < (y.minLifetime or 0)
    end)
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "RANKDEL" and a then
    local live = TP.Profile.Live()
    live.ranks = live.ranks or {}
    for i, r in ipairs(live.ranks) do
      if r.id == a then
        table.remove(live.ranks, i)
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
  elseif kind == "ALTVER" and a and b then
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
    if c and TP.db.pendingAlts then
      TP.db.pendingAlts[c] = nil
    end
    if TP.UI then
      TP.UI.Refresh()
    end
  elseif kind == "REFRESH" then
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
      -- Optional jump into the board (off by default — toast is enough)
      if TP.Settings and TP.Settings.Get("alertJump") and TP.UI and TP.UI.ShowTab then
        TP.UI.ShowTab(what == "trade" and "trade" or "craft")
      elseif TP.UI and TP.UI.Refresh then
        TP.UI.Refresh()
      end
    end
  elseif kind == "SYNCREQ" then
    local entries = {}
    for person, score in pairs(TP.db.contribution) do
      table.insert(entries, { person = person, score = score })
    end
    table.sort(entries, function(x, y)
      return x.score > y.score
    end)
    for i = 1, math.min(8, #entries) do
      local e = entries[i]
      send(string.format("CONTRIB;%s;%d;0;sync", e.person, e.score))
    end
    local live = TP.Profile and TP.Profile.Live() or {}
    for _, key in ipairs({ "discordInvite", "tagline", "craftPolicy", "tradePolicy", "guildName" }) do
      if live[key] then
        send(string.format("PROF;%s;%d;%s", key, live._updated or 0, enc(live[key])))
      end
    end
    if TP.Ranks and TP.Ranks.List then
      for i, r in ipairs(TP.Ranks.List()) do
        if i <= 12 then
          TP.After(0.05 * i, function()
            TP.Comm.BroadcastRankUpsert(r)
          end)
        end
      end
    end
    -- push open board rows so newcomers catch up (stagger to avoid chat throttle)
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
    local maxPush = 20
    for idx, item in ipairs(pushList) do
      if idx > maxPush then
        break
      end
      local delay = (idx - 1) * 0.15
      local kind, row = item.kind, item.row
      TP.After(delay, function()
        if kind == "craft" then
          TP.Comm.BroadcastCraft(row)
        else
          TP.Comm.BroadcastTrade(row)
        end
      end)
    end
    markSync()
  end
end
