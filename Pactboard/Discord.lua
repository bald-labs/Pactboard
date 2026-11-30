--[[
  Pactboard -> Discord bridge.

  Forever addons cannot call the network. This module queues structured
  events into PactboardDB.discord.queue. The Pactboard companion
  (companion/pactboard-bridge.mjs) reads SavedVariables and POSTs to a Discord
  webhook.

  If your guild already uses Forever's built-in guild<->Discord link, craft
  and trade guild-chat lines also appear there with no companion.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Discord = {}

local MAX_QUEUE = 80
local GUILD_RATE = 1.2 -- seconds between mirrored guild lines

local function cfg()
  TP.EnsureDB()
  local s = TP.db.settings
  s.discord = s.discord or {}
  local d = s.discord
  if d.enabled == nil then
    d.enabled = true
  end
  if d.mirrorGuild == nil then
    d.mirrorGuild = true
  end
  if d.mirrorCraft == nil then
    d.mirrorCraft = true
  end
  if d.mirrorTrade == nil then
    d.mirrorTrade = true
  end
  if d.mirrorGroups == nil then
    d.mirrorGroups = true
  end
  if d.mirrorDigest == nil then
    d.mirrorDigest = true
  end
  if d.mirrorAlerts == nil then
    d.mirrorAlerts = true
  end
  d.webhook = d.webhook or ""
  d.queue = d.queue or {}
  d.lastGuildAt = d.lastGuildAt or 0
  d.seq = d.seq or 0
  return d
end

function TP.Discord.Config()
  return cfg()
end

function TP.Discord.Set(key, value)
  local d = cfg()
  d[key] = value
  if TP.UI then
    TP.UI.Refresh()
  end
end

function TP.Discord.Toggle(key)
  local d = cfg()
  d[key] = not d[key]
  if TP.UI then
    TP.UI.Refresh()
  end
  return d[key]
end

function TP.Discord.Strip(text)
  text = tostring(text or "")
  -- color / texture / hyperlink wrappers -> readable Discord text
  text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
  text = text:gsub("|r", "")
  text = text:gsub("|H.-|h%[(.-)%]|h", "[%1]")
  text = text:gsub("|H.-|h(.-)|h", "%1")
  text = text:gsub("|T.-|t", "")
  text = text:gsub("|n", "\n")
  text = text:gsub("||", "|")
  return text:gsub("^%s+", ""):gsub("%s+$", "")
end

local function enqueue(kind, content, embed)
  local d = cfg()
  if not d.enabled then
    return nil
  end
  d.seq = (d.seq or 0) + 1
  local entry = {
    id = string.format("%s-%d-%d", kind, TP.Now(), d.seq),
    t = TP.Now(),
    kind = kind,
    content = TP.Discord.Strip(content),
    embed = embed,
    player = TP.ShortName(TP.PlayerKey()),
  }
  table.insert(d.queue, 1, entry)
  while #d.queue > MAX_QUEUE do
    table.remove(d.queue)
  end
  return entry
end

function TP.Discord.QueueSize()
  return #(cfg().queue or {})
end

--- Wipe the outbound Discord webhook queue (stops companion "Posted 2 · queue 80" spam).
function TP.Discord.ClearQueue()
  local d = cfg()
  local n = #(d.queue or {})
  d.queue = {}
  TP.Print(n > 0 and ("Cleared Discord webhook queue (" .. n .. ").") or "Discord webhook queue already empty.")
  return n
end

function TP.Discord.Post(kind, content, embed)
  return enqueue(kind, content, embed)
end

function TP.Discord.Craft(entry)
  local d = cfg()
  if not d.mirrorCraft or not entry then
    return
  end
  local item = TP.Util and TP.Util.PlainItemName(entry.item) or entry.item
  local mats = entry.matsReady and "mats ready" or "mats TBD"
  local note = entry.note and entry.note ~= "" and ("\nNote: " .. TP.Discord.Strip(entry.note)) or ""
  local who = TP.ShortName(entry.requester)
  local line = string.format("**Craft needed** - %s (%s) from **%s**%s\n`/pact craft`", item, mats, who, note)
  enqueue("craft", line, {
    title = "Craft request",
    description = string.format("%s (%s)%s", item, mats, note),
    color = 0xd4af37,
    fields = {
      { name = "Requester", value = who, inline = true },
      { name = "Status", value = entry.status or "open", inline = true },
    },
  })
end

function TP.Discord.Group(entry)
  local d = cfg()
  if not d.mirrorGroups or not entry or entry.status ~= "open" then
    return
  end
  local who = TP.ShortName(entry.poster)
  local summary = (TP.Groups and TP.Groups.Summary and TP.Groups.Summary(entry))
    or tostring(entry.activity or "?")
  local note = entry.note and entry.note ~= "" and ("\nNote: " .. TP.Discord.Strip(entry.note)) or ""
  local line = string.format("**Group** - %s from **%s**%s\n`/pact groups`", summary, who, note)
  enqueue("group", line, {
    title = "Group listing",
    description = summary .. note,
    color = 0x55a0d4,
    fields = {
      { name = "Poster", value = who, inline = true },
      { name = "Mode", value = tostring(entry.mode or "lfm"):upper(), inline = true },
    },
  })
end

function TP.Discord.Trade(entry)
  local d = cfg()
  if not d.mirrorTrade or not entry then
    return
  end
  local item = TP.Util and TP.Util.PlainItemName(entry.item) or entry.item
  local delivery = (TP.Trade and TP.Trade.NormalizeDelivery and TP.Trade.NormalizeDelivery(entry.delivery))
    or entry.delivery
    or "Meet"
  local note = entry.note and entry.note ~= "" and ("\nNote: " .. TP.Discord.Strip(entry.note)) or ""
  local who = TP.ShortName(entry.seller)
  local line = string.format(
    "**Trade** - %s - %s - %s from **%s**%s\n`/pact trade`",
    item,
    tostring(entry.price or ""),
    delivery,
    who,
    note
  )
  enqueue("trade", line, {
    title = "Trade listing",
    description = string.format("%s - %s - %s%s", item, tostring(entry.price or ""), delivery, note),
    color = 0xc4a035,
    fields = {
      { name = "Seller", value = who, inline = true },
      { name = "Delivery", value = delivery, inline = true },
    },
  })
end

function TP.Discord.AltInvite(entry)
  if not entry or not entry.altName then
    return
  end
  local who = TP.ShortName(entry.requester) or "?"
  local alt = tostring(entry.altName)
  -- Same board line the companion posts — Forever sync → Atlas for the guild.
  local line = string.format(
    "[Pactboard] Need guild invite for %s (from %s) - /pact atlas",
    alt,
    who
  )
  enqueue("altinvite", line, {
    title = "Guild invite needed",
    description = line,
    color = 0xe67e22,
  })
end

function TP.Discord.Alert(kind, item, actor)
  local d = cfg()
  if not d.mirrorAlerts then
    return
  end
  local line = string.format(
    "**%s claimed** - %s by **%s**",
    kind == "trade" and "Trade" or "Craft",
    TP.Discord.Strip(item),
    TP.ShortName(actor)
  )
  enqueue("alert", line, {
    title = "Claimed",
    description = line,
    color = 0x55a868,
  })
end

function TP.Discord.Digest(text)
  local d = cfg()
  if not d.mirrorDigest then
    return
  end
  enqueue("digest", text, {
    title = "Pactboard digest",
    description = TP.Discord.Strip(text),
    color = 0x8b7355,
  })
end

function TP.Discord.Test()
  local entry = enqueue("test", "**Pactboard bridge test** - if you see this, the companion + webhook are working.", {
    title = "Pactboard test",
    description = "Companion read the queue and posted to Discord.",
    color = 0xd4af37,
  })
  TP.Print("Queued Discord test. Run the companion, then |cffffff00/reload|r (or log out) to flush.")
  return entry
end

local ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

local function verifySecret()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local s = tostring(profile.verifySecret or cfg().verifySecret or "MercPactVerify")
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  if s == "" then
    s = "MercPactVerify"
  end
  return s
end

local function dayBucket(ts)
  return math.floor((ts or TP.Now()) / 86400)
end

--- Must match companion makeVerifyCode() exactly.
--- Normalize spaces to hyphens so "Bald Templar" and "Bald-Templar" share a code.
function TP.Discord.MakeVerifyCode(shortName, day)
  shortName = tostring(shortName or ""):gsub("%s+", "-")
  if shortName == "" or shortName == "?" then
    return nil
  end
  day = tonumber(day) or dayBucket()
  local s = string.upper(verifySecret() .. "|" .. shortName .. "|" .. tostring(day))
  local h = 0
  for i = 1, #s do
    h = (h * 33 + string.byte(s, i)) % 2147483647
  end
  local out = {}
  for i = 1, 6 do
    local idx = (h % #ALPHABET) + 1
    out[i] = ALPHABET:sub(idx, idx)
    h = math.floor(h / #ALPHABET)
    if h < 1 then
      h = (h + 2147483647) % 2147483647
    end
  end
  return table.concat(out)
end

function TP.Discord.VerifyCommand(shortName, code)
  local token = (TP.DiscordName and TP.DiscordName(shortName or TP.PlayerKey()))
    or TP.ShortName(shortName or TP.PlayerKey())
  token = tostring(token or ""):gsub("%s+", "-")
  code = code or TP.Discord.MakeVerifyCode(token)
  return string.format("!pact %s %s", token, code)
end

--- Start Discord character verify. Works for every member - no /reload, no wowDir.
--- Paste "!pact Name CODE" in #get-verified; the always-on companion bot flips roles.
function TP.Discord.StartVerify()
  local d = cfg()
  local me = TP.PlayerKey()
  if not me then
    TP.Print("Could not read your character name yet - try again in a moment.")
    return nil
  end
  local short = (TP.DiscordName and TP.DiscordName(me)) or TP.ShortName(me)
  short = tostring(short or ""):gsub("%s+", "-")
  local code = TP.Discord.MakeVerifyCode(short)
  local cmd = TP.Discord.VerifyCommand(short, code)
  d.verify = d.verify or {}
  d.verify.pendingCode = code
  d.verify.pendingKey = me
  d.verify.pendingAt = TP.Now()
  d.verify.linked = d.verify.linked or {}

  -- Optional notice for webhook dashboards (not required for the bot to work)
  enqueue("verify", string.format("VERIFY|%s|%s|%s", code, me, short), {
    title = "Character verify",
    description = string.format("%s - paste `%s` in Discord #get-verified", short, cmd),
    color = 0x5865f2,
  })

  TP.Print(
    string.format(
      "Discord verify - paste this in Discord |cffffd100#get-verified|r:\n|cffffff00%s|r",
      cmd
    )
  )
  if StaticPopup_Show and StaticPopupDialogs then
    StaticPopupDialogs["PACTBOARD_VERIFY"] = StaticPopupDialogs["PACTBOARD_VERIFY"]
      or {
        text = "%s",
        button1 = OKAY,
        hasEditBox = true,
        editBoxWidth = 320,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
        OnShow = function(self)
          local data = self.data
          local box = self.editBox or (self.GetEditBox and self:GetEditBox())
          if box and data then
            box:SetText(data)
            box:HighlightText()
            box:SetFocus()
          end
        end,
        EditBoxOnEnterPressed = function(self)
          self:GetParent():Hide()
        end,
        EditBoxOnEscapePressed = function(self)
          self:GetParent():Hide()
        end,
      }
    StaticPopup_Show(
      "PACTBOARD_VERIFY",
      "Paste in Discord #get-verified:",
      nil,
      cmd
    )
  end
  if CopyToClipboard then
    CopyToClipboard(cmd)
    TP.Print("Copied to clipboard.")
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return code
end

function TP.Discord.IsLinked(personKey)
  TP.EnsureDB()
  personKey = TP.PersonKeyForPlayer(personKey or TP.PlayerKey())
  if not personKey then
    return false
  end
  local row = TP.db.discordLinked and TP.db.discordLinked[personKey]
  if row then
    return true, row
  end
  -- Legacy local short-name map
  local d = cfg()
  d.verify = d.verify or {}
  local short = TP.ShortName(personKey)
  if short and d.verify.linked and d.verify.linked[short] then
    return true, d.verify.linked[short]
  end
  return false, nil
end

function TP.Discord.VerifyStatus()
  local d = cfg()
  d.verify = d.verify or {}
  local me = TP.PlayerKey()
  if me and TP.Discord.IsLinked(me) then
    return "verified", select(2, TP.Discord.IsLinked(me))
  end
  local short = me and TP.ShortName(me) or nil
  if short and d.verify.linked and d.verify.linked[short] then
    return "verified", d.verify.linked[short]
  end
  if d.verify.pendingCode and d.verify.pendingAt and (TP.Now() - d.verify.pendingAt) < 1800 then
    return "pending", d.verify.pendingCode
  end
  return "none", nil
end

function TP.Discord.MarkLinked(characterKey, discordTag)
  TP.EnsureDB()
  local d = cfg()
  d.verify = d.verify or {}
  d.verify.linked = d.verify.linked or {}
  characterKey = TP.NormalizeKey(characterKey) or tostring(characterKey or "")
  if characterKey == "" then
    return nil
  end
  local personKey = TP.PersonKeyForPlayer(characterKey) or characterKey
  local short = TP.ShortName(personKey)
  local row = {
    at = TP.Now(),
    discord = discordTag or "",
    by = TP.PlayerKey(),
  }
  d.verify.linked[short] = row
  TP.db.discordLinked = TP.db.discordLinked or {}
  local prev = TP.db.discordLinked[personKey]
  if prev and prev.swornPromoted then
    row.swornPromoted = true
    row.swornAt = prev.swornAt
  end
  TP.db.discordLinked[personKey] = row
  if d.verify.pendingKey and TP.ShortName(d.verify.pendingKey) == short then
    d.verify.pendingCode = nil
    d.verify.pendingKey = nil
  end
  if TP.Comm and TP.Comm.BroadcastDiscordLinked then
    TP.Comm.BroadcastDiscordLinked(personKey, row)
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return row
end

--- Member confirms Discord role was granted (bot cannot write into WoW).
function TP.Discord.ConfirmVerified()
  local me = TP.PlayerKey()
  if not me then
    TP.Print("Character not ready - try again.")
    return false
  end
  TP.Discord.MarkLinked(me, "")
  TP.Print(
    "Discord linked for |cffffd100"
      .. TP.ShortName(me)
      .. "|r. Officers can promote you to Sworn Blade (Lead -> Discord -> Sworn Blade)."
  )
  if TP.Doctor and TP.Doctor.MarkLive then
    TP.Doctor.MarkLive("verify")
  end
  if TP.IsOfficer and TP.IsOfficer() and TP.Ranks and TP.Ranks.PromoteToSwornBlade then
    -- Officers verifying themselves can self-promote
    TP.Ranks.PromoteToSwornBlade(me)
  end
  return true
end

function TP.Discord.OfficerMark(who)
  if not TP.IsOfficer or not TP.IsOfficer() then
    TP.Print("Officers only.")
    return false
  end
  local key = TP.NormalizeKey(who) or who
  if not key or key == "" then
    TP.Print("Usage: /pact discordmark Name")
    return false
  end
  TP.Discord.MarkLinked(key, "")
  TP.Print("Marked " .. TP.ShortName(key) .. " as Discord-verified.")
  return true
end

function TP.Discord.OnGuildChat(text, sender)
  local d = cfg()
  if not d.enabled or not d.mirrorGuild then
    return
  end
  text = TP.Discord.Strip(text)
  if text == "" then
    return
  end
  -- skip empty / very long
  if #text > 400 then
    text = text:sub(1, 397) .. "..."
  end
  local now = TP.Now()
  if now - (d.lastGuildAt or 0) < GUILD_RATE then
    return
  end
  d.lastGuildAt = now
  local who = TP.ShortName(sender or "?")
  local line = string.format("**%s:** %s", who, text)
  enqueue("guild", line, nil)
end

function TP.Discord.Init()
  if TP._discordHooked then
    return
  end
  TP._discordHooked = true
  local f = CreateFrame("Frame")
  f:RegisterEvent("CHAT_MSG_GUILD")
  -- Forever Discord↔guild bridges (names vary by build)
  for _, ev in ipairs({
    "CHAT_MSG_GUILD_DISCORD",
    "CHAT_MSG_DISCORD",
    "CHAT_MSG_DISCORD_GUILD",
    "CHAT_MSG_OFFICER",
  }) do
    pcall(function()
      f:RegisterEvent(ev)
    end)
  end
  f:SetScript("OnEvent", function(_, event, msg, sender)
    if event == "CHAT_MSG_GUILD" then
      TP.Discord.OnGuildChat(msg, sender)
    end
    -- Any guild/Discord-bridge line can carry [Pactboard] Need guild invite…
    if TP.AltInvite and TP.AltInvite.OnChatLine then
      TP.AltInvite.OnChatLine(msg, sender)
    end
  end)
end

function TP.Discord.StatusLine()
  local d = cfg()
  if not d.enabled then
    return "Discord bridge: OFF"
  end
  local n = #(d.queue or {})
  local bits = {}
  if d.mirrorGuild then
    table.insert(bits, "guild")
  end
  if d.mirrorCraft then
    table.insert(bits, "craft")
  end
  if d.mirrorTrade then
    table.insert(bits, "trade")
  end
  local wh = (d.webhook and d.webhook ~= "") and "webhook set" or "set webhook in companion or Lead"
  return string.format("Discord bridge: ON - %s - queue %d - %s", table.concat(bits, "/"), n, wh)
end

--- Short fingerprint so officers can spot addon vs companion secret mismatches.
function TP.Discord.SecretFingerprint()
  local s = verifySecret()
  local h = 0
  for i = 1, #s do
    h = (h * 33 + string.byte(s, i)) % 1000000
  end
  return string.format("%06d", h)
end

function TP.Discord.SecretPreview()
  local s = verifySecret()
  if #s <= 4 then
    return s
  end
  return s:sub(1, 4) .. "..."
end

--- Companion status for Settings (heartbeat written by pactboard-bridge.mjs).
function TP.Discord.CompanionStatus()
  TP.EnsureDB()
  local d = cfg()
  local hb = TP.db.companionHeartbeat
  local fp = TP.Discord.SecretFingerprint()
  local queue = #(d.queue or {})
  local webhook = d.webhook and d.webhook ~= ""
  local lines = {}
  local badge = "IDLE"
  local badgeColor = nil -- filled by UI
  local ok = true

  table.insert(lines, "Queue " .. queue .. (queue > 0 and " - /reload to flush" or " - clear"))
  table.insert(lines, "Webhook: " .. (webhook and "set" or "missing (companion config.json or Lead)"))
  table.insert(lines, "Verify secret: " .. TP.Discord.SecretPreview() .. " - fp " .. fp)

  if hb and tonumber(hb.at) then
    local age = TP.Now() - tonumber(hb.at)
    local ageTxt = age < 90 and "just now"
      or (age < 3600 and (math.floor(age / 60) .. "m ago") or (math.floor(age / 3600) .. "h ago"))
    local bot = hb.bot and ("bot " .. (hb.botName ~= "" and hb.botName or "ON")) or "bot OFF"
    table.insert(lines, "Heartbeat: " .. ageTxt .. " - " .. bot)
    local fix = nil
    if hb.secretFp and tostring(hb.secretFp) ~= fp then
      table.insert(lines, "SECRET MISMATCH vs companion (fp " .. tostring(hb.secretFp) .. ")")
      fix =
        "Fix: set Lead verify secret and companion/config.json verifySecret to the same string, then restart the bridge."
      ok = false
      badge = "SECRET"
    elseif age > 900 then
      table.insert(lines, "Heartbeat stale - bridge not writing.")
      fix =
        "Fix: in companion folder run `node pactboard-bridge.mjs` (keep it open). Set wowDir so it can write SavedVariables, then /reload."
      ok = false
      badge = "STALE"
    elseif hb.ok == false then
      table.insert(lines, tostring(hb.detail or "Companion reported an issue"))
      fix = "Fix: check companion console errors, then restart `node pactboard-bridge.mjs`."
      ok = false
      badge = "WARN"
    else
      badge = "LIVE"
    end
    if hb.lastPoll and tonumber(hb.lastPoll) > 0 then
      local pollAge = TP.Now() - tonumber(hb.lastPoll)
      if pollAge < 3600 then
        table.insert(lines, "Last verify poll: " .. math.max(1, math.floor(pollAge / 60)) .. "m ago")
      end
    end
    if hb.openInvites ~= nil then
      table.insert(lines, "Open Discord→Atlas invites: " .. tostring(tonumber(hb.openInvites) or 0))
    end
    table.insert(lines, "Bot cmds: !pact help | status | invite | invites | cancel | clear")
    if fix then
      table.insert(lines, fix)
    end
  else
    table.insert(
      lines,
      "No heartbeat yet - run companion/pactboard-bridge.mjs (writes status when wowDir is set)."
    )
    table.insert(
      lines,
      "Fix: `cd companion` -> `node pactboard-bridge.mjs` -> leave it running -> /reload in-game."
    )
    badge = queue > 0 and "QUEUE" or "IDLE"
    if queue > 0 then
      ok = false
    end
  end

  return {
    lines = lines,
    body = table.concat(lines, "\n"),
    badge = badge,
    ok = ok,
    fingerprint = fp,
    queue = queue,
    needsRestart = badge == "STALE" or badge == "SECRET" or badge == "WARN",
  }
end
