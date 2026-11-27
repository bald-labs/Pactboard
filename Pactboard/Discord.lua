--[[
  Pactboard → Discord bridge.

  Forever addons cannot call the network. This module queues structured
  events into PactboardDB.discord.queue. The Pactboard companion
  (companion/pactboard-bridge.mjs) reads SavedVariables and POSTs to a Discord
  webhook.

  If your guild already uses Forever's built-in guild↔Discord link, craft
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
  -- color / texture / hyperlink wrappers → readable Discord text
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
  local line = string.format("**Craft needed** — %s (%s) from **%s**%s\n`/pact craft`", item, mats, who, note)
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
    "**Trade** — %s · %s · %s from **%s**%s\n`/pact trade`",
    item,
    tostring(entry.price or ""),
    delivery,
    who,
    note
  )
  enqueue("trade", line, {
    title = "Trade listing",
    description = string.format("%s · %s · %s%s", item, tostring(entry.price or ""), delivery, note),
    color = 0xc4a035,
    fields = {
      { name = "Seller", value = who, inline = true },
      { name = "Delivery", value = delivery, inline = true },
    },
  })
end

function TP.Discord.Alert(kind, item, actor)
  local d = cfg()
  if not d.mirrorAlerts then
    return
  end
  local line = string.format(
    "**%s claimed** — %s by **%s**",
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
  local entry = enqueue("test", "**Pactboard bridge test** — if you see this, the companion + webhook are working.", {
    title = "Pactboard test",
    description = "Companion read the queue and posted to Discord.",
    color = 0xd4af37,
  })
  TP.Print("Queued Discord test. Run the companion, then |cffffff00/reload|r (or log out) to flush.")
  return entry
end

local function randomCode()
  local alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  local out = {}
  for i = 1, 6 do
    local idx = math.random(1, #alphabet)
    out[i] = alphabet:sub(idx, idx)
  end
  return table.concat(out)
end

--- Start Discord character verify. Player then pastes the code in #verify.
--- Companion bot assigns Mercenary Pact role and removes Pending Verify.
function TP.Discord.StartVerify()
  local d = cfg()
  local me = TP.PlayerKey()
  if not me then
    TP.Print("Could not read your character name yet — try again in a moment.")
    return nil
  end
  local code = randomCode()
  local short = TP.ShortName(me)
  d.verify = d.verify or {}
  d.verify.pendingCode = code
  d.verify.pendingKey = me
  d.verify.pendingAt = TP.Now()
  d.verify.linked = d.verify.linked or {}

  local line = string.format(
    "VERIFY|%s|%s|%s",
    code,
    me,
    short
  )
  enqueue("verify", line, {
    title = "Character verify",
    description = string.format("%s started Discord verify. Code `%s`", short, code),
    color = 0x5865f2,
  })

  local instruct = string.format(
    "Discord verify code: |cffffd100%s|r\nIn your guild Discord verify channel, type:\n|cffffff00!pact %s|r\nThen |cffffff00/reload|r so the companion can pick it up.",
    code,
    code
  )
  TP.Print(instruct)
  if StaticPopup_Show and StaticPopupDialogs then
    StaticPopupDialogs["PACTBOARD_VERIFY"] = StaticPopupDialogs["PACTBOARD_VERIFY"]
      or {
        text = "%s",
        button1 = OKAY,
        hasEditBox = true,
        editBoxWidth = 280,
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
      "Paste this in Discord verify:\n!pact " .. code,
      nil,
      "!pact " .. code
    )
  end
  if CopyToClipboard then
    CopyToClipboard("!pact " .. code)
    TP.Print("Copied |cffffff00!pact " .. code .. "|r to clipboard.")
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return code
end

function TP.Discord.VerifyStatus()
  local d = cfg()
  d.verify = d.verify or {}
  local me = TP.PlayerKey()
  local short = me and TP.ShortName(me) or nil
  if short and d.verify.linked and d.verify.linked[short] then
    return "verified", d.verify.linked[short]
  end
  if d.verify.pendingCode and d.verify.pendingAt and (TP.Now() - d.verify.pendingAt) < 1800 then
    return "pending", d.verify.pendingCode
  end
  return "none", nil
end

function TP.Discord.MarkLinked(characterShort, discordTag)
  local d = cfg()
  d.verify = d.verify or {}
  d.verify.linked = d.verify.linked or {}
  characterShort = tostring(characterShort or "")
  if characterShort == "" then
    return
  end
  d.verify.linked[characterShort] = {
    at = TP.Now(),
    discord = discordTag or "",
  }
  if d.verify.pendingKey and TP.ShortName(d.verify.pendingKey) == characterShort then
    d.verify.pendingCode = nil
    d.verify.pendingKey = nil
  end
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
    text = text:sub(1, 397) .. "…"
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
  -- Forever may emit Discord-bridged guild lines on a dedicated event
  pcall(function()
    f:RegisterEvent("CHAT_MSG_GUILD_DISCORD")
  end)
  f:SetScript("OnEvent", function(_, event, msg, sender)
    if event == "CHAT_MSG_GUILD" then
      TP.Discord.OnGuildChat(msg, sender)
    elseif event == "CHAT_MSG_GUILD_DISCORD" then
      -- Already on Discord via Forever — do not re-queue (avoids loops)
      return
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
  return string.format("Discord bridge: ON · %s · queue %d · %s", table.concat(bits, "/"), n, wh)
end
