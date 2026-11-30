Pactboard = Pactboard or {}
local TP = Pactboard

TP.ADDON_NAME = "Pactboard"
TP.VERSION = "3.28.2"

BINDING_HEADER_PACTBOARD = "Pactboard"
BINDING_NAME_PACTBOARD_TOGGLE = "Toggle Pactboard"
BINDING_NAME_PACTBOARD_CRAFT = "Open Craft"
BINDING_NAME_PACTBOARD_TRADE = "Open Trade"
BINDING_NAME_PACTBOARD_WEEK = "Open Ranks"
BINDING_NAME_PACTBOARD_ATLAS = "Open Atlas"
BINDING_NAME_PACTBOARD_SETTINGS = "Open Settings"
TP.PREFIX = "Pact1"

local afterPool = {}

function TP.After(seconds, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, fn)
    return
  end
  local f = table.remove(afterPool)
  if not f then
    f = CreateFrame("Frame")
  end
  f:Show()
  local elapsed = 0
  f:SetScript("OnUpdate", function(self, e)
    elapsed = elapsed + e
    if elapsed >= seconds then
      self:SetScript("OnUpdate", nil)
      self:Hide()
      table.insert(afterPool, self)
      local ok, err = pcall(fn)
      if not ok then
        TP.Print("Timer error: " .. tostring(err))
      end
    end
  end)
end

local function trim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function realmName()
  if GetNormalizedRealmName then
    local r = GetNormalizedRealmName()
    if r and r ~= "" then
      return r
    end
  end
  local r = (GetRealmName and GetRealmName()) or ""
  return (r:gsub("%s+", ""))
end

function TP.PlayerKey(unit)
  unit = unit or "player"
  local name, realm
  if UnitFullName then
    name, realm = UnitFullName(unit)
  end
  if not name or name == "" then
    name = UnitName and UnitName(unit) or nil
  end
  if not name or name == "" then
    return nil
  end
  -- UnitName can return "Name-Realm" on some builds
  if name:find("-", 1, true) and (not realm or realm == "") then
    return name
  end
  if not realm or realm == "" then
    realm = realmName()
  end
  if not realm or realm == "" then
    return name
  end
  return name .. "-" .. realm
end

--- Character name without realm. Forever allows spaces; those often appear as
--- hyphens inside Name-Realm keys ("Bald-Templar-Realm"). Never take only the
--- first hyphen segment - that turned "Bald Templar" into "Bald" and broke invites.
function TP.ShortName(playerKey)
  if not playerKey or playerKey == "" then
    return "?"
  end
  local s = tostring(playerKey)
  local realm = realmName()
  local stripped = false
  if realm and realm ~= "" then
    local variants = {
      "-" .. realm,
      "-" .. realm:gsub("%s+", ""),
      "-" .. realm:gsub("%s+", "-"),
    }
    local lower = s:lower()
    for i = 1, #variants do
      local suf = variants[i]
      if #s > #suf and lower:sub(-#suf) == suf:lower() then
        s = s:sub(1, #s - #suf)
        stripped = true
        break
      end
    end
  end
  if not stripped then
    -- Fallback only when the key clearly includes a realm:
    --   "Bald Templar-Realm" (space name + realm) or "Bald-Templar-Realm" (2+ hyphens).
    -- Do NOT strip a single "Bald-Templar" - that is the character name on Forever.
    local hyphenCount = 0
    for _ in s:gmatch("-") do
      hyphenCount = hyphenCount + 1
    end
    local looksLikeRealmKey = hyphenCount >= 2 or s:find("%s%-") ~= nil
    if looksLikeRealmKey then
      local charName, realmPart = s:match("^(.+)%-([^%-]+)$")
      if charName and realmPart and not realmPart:find("%s") then
        s = charName
      end
    end
  end
  s = s:gsub("[^%w%s%-_']", "")
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  -- Forever encodes spaces as hyphens in many Name-Realm keys - show the toon name.
  if s ~= "" and not s:find(" ", 1, true) and s:find("-", 1, true) then
    s = s:gsub("%-", " ")
  end
  -- Trailing hyphens are never part of a character name ("Bald Templar-").
  s = s:gsub("%-+$", ""):gsub("%s+$", "")
  if s == "" then
    return "?"
  end
  return s
end

--- Folded compare key: lower, collapse spaces/hyphens. Merges "Bald Templar" / "Bald-Templar" / "Bald Templar-".
function TP.FoldName(playerKey)
  local short = TP.ShortName(playerKey)
  if not short or short == "?" then
    return ""
  end
  return short:lower():gsub("[%s%-_]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
end

--- Single-token form for Discord !pact lines (spaces -> hyphens).
function TP.DiscordName(playerKey)
  local short = TP.ShortName(playerKey)
  if not short or short == "?" then
    return short
  end
  return short:gsub("%s+", "-")
end

--- Name for InviteUnit / Whisper. Forever expects the spaced character name.
function TP.ChatName(playerKey)
  return TP.ShortName(playerKey)
end

function TP.InviteUnit(playerKey)
  local name = TP.ChatName(playerKey)
  if not name or name == "" or name == "?" then
    return nil
  end
  local tried = { name }
  if name:find(" ", 1, true) then
    table.insert(tried, name:gsub("%s+", "-"))
  elseif name:find("-", 1, true) then
    table.insert(tried, name:gsub("%-", " "))
  end
  for i = 1, #tried do
    local n = tried[i]
    if InviteUnit then
      pcall(InviteUnit, n)
      return n
    elseif C_PartyInfo and C_PartyInfo.InviteUnit then
      pcall(C_PartyInfo.InviteUnit, n)
      return n
    end
  end
  return name
end

function TP.NormalizeKey(input)
  if not input or input == "" then
    return nil
  end
  input = trim(input)
  -- Drop trailing hyphens so "Bald Templar-" is not treated as Name-Realm.
  input = input:gsub("%-+$", ""):gsub("%s+$", "")
  if input == "" then
    return nil
  end
  if not input:find("-") then
    local realm = realmName()
    if realm and realm ~= "" then
      input = input .. "-" .. realm
    end
  end
  return input
end

function TP.Now()
  return time()
end

function TP.WeekId(ts)
  ts = ts or time()
  local d = date("*t", ts)
  local week = math.floor((d.yday - 1) / 7) + 1
  return string.format("%04d-W%02d", d.year, week)
end

function TP.GenerateId(prefix)
  TP.db._seq = (TP.db._seq or 0) + 1
  return string.format("%s-%d-%d", prefix, time(), TP.db._seq)
end

function TP.IsOfficer()
  if not IsInGuild() then
    return false
  end
  if CanEditOfficerNote and CanEditOfficerNote() then
    return true
  end
  if C_GuildInfo and C_GuildInfo.IsGuildOfficer then
    return C_GuildInfo.IsGuildOfficer()
  end
  return false
end

function TP.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[Pactboard]|r " .. tostring(msg))
end

StaticPopupDialogs["PACTBOARD_DISCORD"] = {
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
  EditBoxOnEscapePressed = function(self)
    self:GetParent():Hide()
  end,
}

function TP.OpenDiscord()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local url = profile.discordInvite
  if not url or url == "" then
    TP.Print("No Discord link set. Officers: use the Lead tab.")
    return
  end

  TP.EnsureDB()
  TP.db.settings = TP.db.settings or {}
  TP.db.settings.discordJoined = true

  if CopyToClipboard then
    CopyToClipboard(url)
    TP.Print("Discord invite copied.")
  else
    TP.Print("Discord invite:")
  end
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100" .. url .. "|r")

  local guild = profile.guildName or "Mercenary Pact"
  StaticPopup_Show(
    "PACTBOARD_DISCORD",
    guild .. " Discord - paste into your browser:",
    nil,
    url
  )
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end

function TP.EnsureDB()
  if not PactboardDB or not next(PactboardDB) then
    if _G.HavenDB and next(_G.HavenDB) then
      PactboardDB = _G.HavenDB
    elseif _G.ThePactDB and next(_G.ThePactDB) then
      PactboardDB = _G.ThePactDB
    elseif _G.BlackSpadeDB and next(_G.BlackSpadeDB) then
      PactboardDB = _G.BlackSpadeDB
    elseif _G.MercPactDB and next(_G.MercPactDB) then
      PactboardDB = _G.MercPactDB
    elseif _G.GuildhavenDB and next(_G.GuildhavenDB) then
      PactboardDB = _G.GuildhavenDB
    end
  end
  if not PactboardDB then
    PactboardDB = {}
  end
  local db = PactboardDB
  db.version = db.version or 3
  db.persons = db.persons or {}
  db.members = db.members or {}
  db.crafts = db.crafts or {}
  db.trades = db.trades or {}
  db.groups = db.groups or {}
  db.layerReqs = db.layerReqs or {}
  db.contribution = db.contribution or {}
  db.rankMeta = db.rankMeta or {}
  db.discordLinked = db.discordLinked or {}
  db.pendingAlts = db.pendingAlts or {}
  db.altInvites = db.altInvites or {}
  db.altInviteDismissed = db.altInviteDismissed or {}
  db.discordAltInvites = db.discordAltInvites or {}
  db.liveProfile = db.liveProfile or {}
  db.attentionDismissed = db.attentionDismissed or {}
  db.attentionDismissStack = db.attentionDismissStack or {}
  db.livePass = db.livePass or {}
  db.week = db.week or { weekId = TP.WeekId(), scores = {}, events = {} }
  db.settings = db.settings or { showMinimap = true, welcomeSeen = {}, announceGuild = true, defaultTab = "welcome" }
  if db.settings.announceGuild == nil then
    db.settings.announceGuild = true
  end
  if db.settings.defaultTab == nil then
    db.settings.defaultTab = "welcome"
  end
  if db.settings.rememberLastTab == nil then
    db.settings.rememberLastTab = true
  end
  if db.settings.alertJump == nil then
    db.settings.alertJump = false
  end
  if db.settings.compactCards == nil then
    db.settings.compactCards = true
  end
  db._seq = db._seq or 0

  for _, pdata in pairs(db.persons) do
    pdata.alts = pdata.alts or {}
    pdata.verified = pdata.verified or {}
  end

  if db.week.weekId ~= TP.WeekId() then
    db.week = { weekId = TP.WeekId(), scores = {}, events = {} }
  end

  TP.db = db
  return db
end

function TP.PersonKeyForPlayer(playerKey)
  playerKey = TP.NormalizeKey(playerKey) or playerKey
  if TP.Atlas and TP.Atlas.ResolvePerson then
    return TP.Atlas.ResolvePerson(playerKey)
  end
  return playerKey
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_GUILD_UPDATE")
eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")

eventFrame:SetScript("OnEvent", function(_, event, ...)
  if event == "ADDON_LOADED" then
    local name = ...
    if name == "Pactboard" then
      TP.EnsureDB()
      if TP.Comm and TP.Comm.Init then
        TP.Comm.Init()
      end
    end
  elseif event == "PLAYER_LOGIN" then
    TP.EnsureDB()
    if math.randomseed then
      math.randomseed(time() % 100000 + (TP.db._seq or 0))
    end
    if TP.Roster and TP.Roster.Init then
      TP.Roster.Init()
    end
    if TP.Members and TP.Members.Init then
      TP.Members.Init()
    end
    if TP.Atlas then
      TP.Atlas.EnsureSelf()
      if TP.Atlas.DedupePersons then
        TP.Atlas.DedupePersons()
      end
      -- Share specialty/notes so newcomers see Atlas cards after sync
      TP.After(6, function()
        local me = TP.PlayerKey()
        if me and TP.Comm and TP.Comm.BroadcastPerson then
          local person = TP.PersonKeyForPlayer and TP.PersonKeyForPlayer(me) or me
          local card = TP.db and TP.db.persons and TP.db.persons[person]
          if card and ((card.tags and card.tags ~= "") or (card.alts and #card.alts > 0)) then
            TP.Comm.BroadcastPerson(person)
          end
        end
        if me and TP.Members and TP.Comm and TP.Comm.BroadcastMemberMeta then
          local row = TP.Members.Get and TP.Members.Get(me)
          if row then
            TP.Comm.BroadcastMemberMeta(me, row)
          end
        end
      end)
    end
    if TP.UI then
      TP.UI.Init()
    end
    if TP.Attention and TP.Attention.Init then
      TP.Attention.Init()
    end
    if TP.Discord and TP.Discord.Init then
      TP.Discord.Init()
    end
    -- Seed Discord invites once at login (InviteDrop.lua loaded with the addon).
    -- Do not poll/loadstring from disk — that froze Forever when opening the UI.
    if TP.AltInvite and TP.AltInvite.Pull then
      TP.AltInvite.Pull({ notify = true, refresh = false })
    end
    if TP.Welcome then
      TP.Welcome.MaybePrompt()
    end
    if TP.Ranks then
      TP.Ranks.CheckSelfProgress(true)
    end
    if TP.IsOfficer and TP.IsOfficer() then
      TP.After(8, function()
        if not (TP.IsOfficer and TP.IsOfficer()) then
          return
        end
        local attn = TP.Officers and TP.Officers.NeedsAttention and TP.Officers.NeedsAttention()
        local n = attn and attn.total or 0
        if n > 0 then
          TP.Print(string.format("%d member(s) waiting - |cffffff00/pact ready|r or Lead -> Needs attention", n))
        end
      end)
    end
    TP.Print("Loaded v" .. TP.VERSION .. ". Type |cffffff00/pact|r")
    if TP.WhatsNew and TP.WhatsNew.MaybeAnnounce then
      TP.WhatsNew.MaybeAnnounce()
    end
    if TP.Atlas and TP.Atlas.PendingForMe then
      local pending = TP.Atlas.PendingForMe()
      if #pending > 0 then
        TP.Print(string.format("%d alt link(s) waiting - |cffffff00/pact atlas|r", #pending))
      end
    end
    if IsInGuild() and TP.Comm and TP.Comm.RequestSync then
      TP.After(3, function()
        TP.Comm.RequestSync()
      end)
    end
  elseif event == "PLAYER_GUILD_UPDATE" then
    if IsInGuild() and TP.Comm then
      TP.Comm.RequestSync()
    end
  elseif event == "CHAT_MSG_SYSTEM" then
    if TP.Welcome then
      TP.Welcome.OnSystemMessage(...)
    end
  elseif event == "CHAT_MSG_ADDON" then
    if TP.Comm then
      TP.Comm.OnAddonMessage(...)
    end
  end
end)

local function handleSlash(msg)
  msg = trim(msg)
  local cmd, rest = msg:match("^(%S+)%s*(.*)$")
  cmd = cmd and cmd:lower() or ""
  rest = trim(rest)

  if cmd == "" or cmd == "open" then
    TP.UI.Toggle()
    return
  end
  if cmd == "atlas" or cmd == "craft" or cmd == "trade" or cmd == "groups" or cmd == "layer" or cmd == "recruit" or cmd == "welcome" or cmd == "week" or cmd == "lead" or cmd == "settings" then
    -- bare /pact layer opens the tab; /pact layer ask handled below when rest is set
    if cmd == "layer" and rest ~= "" then
      -- fall through to layer subcommands
    else
      TP.UI.ShowTab(cmd)
      return
    end
  end
  if cmd == "lfgmsg" or cmd == "recruitmsg" then
    if TP.Recruit and TP.Recruit.PasteCurrent then
      TP.Recruit.PasteCurrent()
    end
    return
  end
  if cmd == "invites" or cmd == "altinvites" then
    local sub = (rest or ""):match("^(%S+)") or ""
    sub = sub:lower()
    if sub == "clear" or sub == "wipe" then
      if TP.AltInvite and TP.AltInvite.ClearAll then
        TP.AltInvite.ClearAll()
      end
      return
    end
    if TP.AltInvite and TP.AltInvite.Pull then
      TP.AltInvite.Pull({ notify = true, refresh = true })
    end
    local open = (TP.AltInvite and TP.AltInvite.List and TP.AltInvite.List({ openOnly = true })) or {}
    TP.Print(string.format("Open alt invites: %d  (/pact invites clear to dismiss all)", #open))
    for i, row in ipairs(open) do
      if i <= 8 then
        TP.Print(string.format("  - %s (from %s)", tostring(row.altName), TP.ShortName(row.requester) or "?"))
      end
    end
    if #open > 0 and TP.UI and TP.UI.ShowTab then
      TP.UI.ShowTab("atlas")
    end
    return
  end
  if cmd == "invite" or cmd == "ginvite" or cmd == "altinvite" then
    -- /pact invite Alt Name  - request a guild invite for an alt (anyone can fulfill on Atlas)
    if rest == "" then
      if TP.UI and TP.UI.ShowTab then
        TP.UI.ShowTab("atlas")
      end
      TP.Print("Usage: /pact invite AltName  - or open Atlas -> Guild invite for alts")
      return
    end
    if TP.AltInvite and TP.AltInvite.Request then
      TP.AltInvite.Request(rest)
    end
    return
  end
  if cmd == "verify" or cmd == "verify-discord" or cmd == "verifydiscord" or cmd == "dverify" then
    -- /pact verify Main Alt -> officer alt link (names may include spaces)
    -- bare /pact verify -> Discord character verify
    local main, alt = rest:match("^(.+)%s+(%S+)$")
    if main and alt and rest:find("%s") then
      TP.Atlas.OfficerVerify(trim(main), alt)
    elseif TP.Discord and TP.Discord.StartVerify then
      TP.Discord.StartVerify()
    end
    return
  end
  if cmd == "verified" or cmd == "discorddone" then
    if TP.Discord and TP.Discord.ConfirmVerified then
      TP.Discord.ConfirmVerified()
    end
    return
  end
  if cmd == "discordmark" then
    if TP.Discord and TP.Discord.OfficerMark then
      TP.Discord.OfficerMark(rest)
    end
    return
  end
  if cmd == "sworn" or cmd == "promotesworn" then
    if rest ~= "" and TP.Ranks and TP.Ranks.PromoteToSwornBlade then
      TP.Ranks.PromoteToSwornBlade(rest)
    else
      TP.Print("Usage: /pact sworn Name  (Discord-verified -> Sworn Blade)")
    end
    return
  end
  if cmd == "tenure" then
    local who, days = rest:match("^(.+)%s+(%d+)$")
    if who and days then
      TP.Members.SetJoinedDaysAgo(trim(who), tonumber(days))
    elseif rest ~= "" then
      local key = TP.NormalizeKey(rest) or rest
      TP.Print(string.format("%s - %s - %s", TP.ShortName(key), TP.Members.FormatTenure(key), TP.Members.FormatOffline(key)))
    else
      TP.Print("Usage: /pact tenure Name [daysAgo] - or /pact tenure Name")
    end
    return
  end
  if cmd == "unlink" then
    local main, alt = rest:match("^(.+)%s+(%S+)$")
    if main and alt then
      main = trim(main)
      TP.Util.Confirm("Unlink " .. alt .. " from " .. main .. "?", function()
        TP.Atlas.RemoveAlt(main, alt)
      end)
    else
      TP.Print("Usage: /pact unlink Main Alt  (or Atlas/Lead Unlink)")
    end
    return
  end
  if cmd == "bonus" then
    local who, pts, reason = rest:match("^(.+)%s+(%-?%d+)%s*(.*)$")
    if who and pts then
      TP.Week.OfficerBonus(trim(who), tonumber(pts), reason)
    else
      TP.Print("Usage: /pact bonus Name 5 [reason]")
    end
    return
  end
  if cmd == "promote" then
    if rest == "" then
      TP.Print("Usage: /pact promote Name")
      return
    end
    TP.Ranks.PromoteToEarned(rest)
    return
  end
  if cmd == "doctor" or cmd == "diag" or cmd == "smoke" then
    if TP.Doctor and TP.Doctor.Print then
      TP.Doctor.Print()
    else
      TP.Print("Doctor module missing - update Pactboard.")
    end
    return
  end
  if cmd == "live" or cmd == "pass" then
    if rest == "reset" and TP.Doctor and TP.Doctor.ResetLive then
      TP.Doctor.ResetLive()
      return
    end
    if TP.Doctor and TP.Doctor.LivePrint then
      TP.Doctor.LivePrint()
    else
      TP.Print("Live pass missing - update Pactboard.")
    end
    return
  end
  if cmd == "undo" then
    if TP.Members and TP.Members.UndoLastDismiss then
      TP.Members.UndoLastDismiss()
    else
      TP.Print("Nothing to undo.")
    end
    return
  end
  if cmd == "ready" then
    if not TP.IsOfficer() and not (TP.CanManagePact and TP.CanManagePact()) then
      TP.Print("Officers only.")
      return
    end
    local n = 0
    local newcomers = (TP.Members and TP.Members.NewCandidates and TP.Members.NewCandidates(3)) or {}
    if #newcomers > 0 then
      TP.Print("|cffffd100New on roster (7d, not Discord-linked)|r")
      for _, c in ipairs(newcomers) do
        n = n + 1
        TP.Print(string.format("  - %s  ->  /pact who %s", TP.ShortName(c.personKey), TP.ShortName(c.personKey)))
      end
    end
    local sworn = (TP.Ranks and TP.Ranks.DiscordSwornCandidates and TP.Ranks.DiscordSwornCandidates()) or {}
    if #sworn > 0 then
      TP.Print("|cffffd100Discord -> Sworn Blade|r")
      for _, c in ipairs(sworn) do
        n = n + 1
        TP.Print(string.format("  - %s  ->  /pact sworn %s", TP.ShortName(c.personKey), TP.ShortName(c.personKey)))
      end
    end
    local cands = (TP.Ranks and TP.Ranks.PromotionCandidates and TP.Ranks.PromotionCandidates()) or {}
    if #cands > 0 then
      TP.Print("|cffffd100Contribution promotions|r")
      for _, c in ipairs(cands) do
        n = n + 1
        TP.Print(
          string.format(
            "  - %s -> %s (%d life)  /pact promote %s",
            TP.ShortName(c.personKey),
            c.current and c.current.name or "?",
            c.score or 0,
            TP.ShortName(c.personKey)
          )
        )
      end
    end
    if n == 0 then
      TP.Print("Nobody waiting (newcomers / Discord-to-Sworn / contribution promotes).")
    else
      TP.Print("Lead tab -> Needs attention has the same list with buttons.")
    end
    return
  end
  if cmd == "ranks" then
    if rest == "import" then
      TP.Ranks.ImportFromGuild()
      return
    end
    if rest == "names" or rest == "pact" then
      TP.Ranks.ApplyDefaultNames()
      return
    end
    if rest == "ladder" then
      TP.Ranks.ApplyLeadershipLadder()
      return
    end
    TP.Print("Pactboard ranks:")
    for _, r in ipairs(TP.Ranks.List()) do
      local g = TP.Ranks.GuildRankName(r.blizzardIndex)
      local flags = ""
      if (r.minDays or 0) > 0 then
        flags = flags .. string.format(" - %dd", r.minDays)
      end
      if r.requireDiscord then
        flags = flags .. " - Discord"
      end
      if r.officerOnly then
        flags = flags .. " - officer"
      end
      TP.Print(
        string.format(
          "  %s - %d life%s%s",
          r.name,
          r.minLifetime or 0,
          flags,
          g and (" -> " .. g) or ""
        )
      )
    end
    TP.Print("/pact ranks import - /pact ranks ladder - /pact ready")
    return
  end
  if cmd == "resetweek" then
    if TP.IsOfficer() then
      TP.Week.Reset()
      TP.Print("Weekly scoreboard reset.")
    else
      TP.Print("Officers only.")
    end
    return
  end
  if cmd == "discord" or cmd == "disc" then
    TP.OpenDiscord()
    return
  end
  if cmd == "groups" or cmd == "group" or cmd == "lfg" or cmd == "lfm" then
    if TP.UI and TP.UI.ShowTab then
      TP.UI.ShowTab("groups")
    end
    return
  end
  if cmd == "layer" or cmd == "layers" or cmd == "swap" then
    local sub = (rest or ""):lower()
    if sub == "cancel" or sub == "stop" then
      if TP.Layer and TP.Layer.Cancel then
        TP.Layer.Cancel()
      end
      if TP.UI and TP.UI.ShowTab then
        TP.UI.ShowTab("layer")
      end
      return
    end
    if sub == "host" or sub == "host on" then
      if TP.Settings then
        TP.Settings.Set("layerHost", true)
        TP.Print("Layer host ON - Invite shows on the Layer tab.")
      end
      return
    end
    if sub == "host off" or sub == "nohost" then
      if TP.Settings then
        TP.Settings.Set("layerHost", false)
        TP.Print("Layer host OFF.")
      end
      return
    end
    if sub == "leave" or sub == "leave on" then
      if TP.Settings then
        TP.Settings.Set("layerAutoLeave", true)
        local d = TP.Layer and TP.Layer.LeaveDelay and TP.Layer.LeaveDelay() or 15
        TP.Print("Layer auto-leave ON (~" .. d .. "s after you accept).")
      end
      return
    end
    if sub == "leave off" then
      if TP.Settings then
        TP.Settings.Set("layerAutoLeave", false)
        TP.Print("Layer auto-leave OFF.")
      end
      return
    end
    if sub == "leave now" or sub == "now" then
      if TP.Layer and TP.Layer.LeaveNow then
        TP.Layer.LeaveNow()
      end
      return
    end
    if sub == "stay" then
      if TP.Layer and TP.Layer.CancelLeave then
        TP.Layer.CancelLeave()
      end
      return
    end
    if sub == "delay" or sub:find("^delay") then
      if TP.Layer and TP.Layer.CycleLeaveDelay then
        TP.Layer.CycleLeaveDelay()
      end
      return
    end
    if sub == "" then
      if TP.UI and TP.UI.ShowTab then
        TP.UI.ShowTab("layer")
      end
      return
    end
    if sub == "ask" then
      if TP.Layer and TP.Layer.Ask then
        TP.Layer.Ask()
      end
      if TP.UI and TP.UI.ShowTab then
        TP.UI.ShowTab("layer")
      end
      return
    end
    TP.Print("Usage: /pact layer | ask | cancel | host | leave | leave now | stay | delay")
    return
  end
  if cmd == "options" or cmd == "config" then
    TP.UI.ShowTab("settings")
    return
  end
  if cmd == "announce" then
    TP.Settings.Toggle("announceGuild")
    TP.Print("Guild announce " .. (TP.Settings.Get("announceGuild") and "ON" or "OFF"))
    return
  end
  if cmd == "export" or cmd == "standings" then
    if rest == "copy" or rest:find("^copy") then
      TP.Week.CopyStandings(tonumber(rest:match("(%d+)")) or 10)
    else
      TP.Week.ExportStandings(tonumber(rest) or 10)
    end
    return
  end
  if cmd == "copy" then
    TP.Week.CopyStandings(tonumber(rest) or 10)
    return
  end
  if cmd == "roster" then
    local sub = (rest or ""):lower()
    if TP.Roster and TP.Roster.Request then
      TP.Roster.Request(true)
    end
    if TP.Roster and TP.Roster.ExportSnapshot then
      -- Defer so GuildRoster() can settle before we snapshot
      local function doExport()
        local ok, n, where = TP.Roster.ExportSnapshot({ force = true })
        if ok and n and n > 0 then
          if where and not tostring(where):find("^sv%-only") then
            TP.Print(string.format("Roster exported (%d) → Discord. Try |cffffff00!pact roster|r", n))
          else
            TP.Print(string.format("Roster ready (%d) in memory. |cffffff00/reload|r once, then !pact roster", n))
            TP.Print("(Forever blocked live file write — reload flushes SavedVariables for the bridge.)")
          end
        else
          TP.Print("Roster export failed (" .. tostring(where or n or "empty") .. "). Open Atlas, wait 2s, /pact roster push again.")
        end
      end
      if TP.After then
        TP.After(1.25, doExport)
        TP.Print("Refreshing guild roster for Discord export...")
      else
        doExport()
      end
    end
    if sub == "push" or sub == "export" then
      return
    end
    -- fall through to online summary
    rest = "online"
  end
  if cmd == "who" or cmd == "roster" then
    if rest == "" or rest == "online" then
      if TP.Roster and TP.Roster.OnlineCount then
        TP.Roster.Request(true)
        local on, total = TP.Roster.OnlineCount()
        TP.Print(string.format("Guild roster: |cff55d46a%d online|r / %d total", on, total))
        local n = 0
        for _, m in ipairs(TP.Roster.Members({ onlineOnly = true }) or {}) do
          n = n + 1
          if n <= 15 then
            TP.Print("  - " .. m.short)
          end
        end
        if on > 15 then
          TP.Print("  ...")
        end
      end
      return
    end
    if cmd == "who" and TP.Atlas and TP.Atlas.Who then
      TP.Atlas.Who(rest)
    end
    return
  end
  if cmd == "find" then
    TP.Atlas.FindSpecialty(rest)
    return
  end
  if cmd == "bump" then
    TP.Week.BumpStale(tonumber(rest) or 5)
    return
  end
  if cmd == "digest" then
    if TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact()) then
      TP.Week.Digest()
    else
      TP.Print("Officers only.")
    end
    return
  end
  if cmd == "sync" or cmd == "resync" then
    if TP.Comm and TP.Comm.RequestSync then
      TP.Comm.RequestSync()
      TP.Print("Requested guild sync - waiting for peers...")
    end
    return
  end
  if cmd == "purge" then
    if not TP.IsOfficer() and not (TP.CanManagePact and TP.CanManagePact()) then
      TP.Print("Officers only.")
      return
    end
    TP.Util.Confirm("Purge done and stale crafts/trades?", function()
      local n = (TP.Craft.Purge({ done = true, stale = true }) or 0)
        + (TP.Trade.Purge({ done = true, stale = true }) or 0)
      TP.Print("Board purge finished (" .. n .. " removed).")
    end)
    return
  end
  if cmd == "queue" then
    local sub = (rest or ""):match("^(%S+)") or ""
    if sub == "clear" or sub == "wipe" then
      if TP.Discord and TP.Discord.ClearQueue then
        TP.Discord.ClearQueue()
      end
      return
    end
    local n = (TP.Discord and TP.Discord.QueueSize and TP.Discord.QueueSize()) or 0
    TP.Print(string.format("Discord webhook queue: %d  (/pact queue clear to wipe)", n))
    return
  end
  if cmd == "bridge" or cmd == "webhook" then
    if rest == "test" then
      if TP.Discord then
        TP.Discord.Test()
      end
      return
    end
    if rest == "clear" or rest == "queue clear" then
      if TP.Discord and TP.Discord.ClearQueue then
        TP.Discord.ClearQueue()
      end
      return
    end
    if rest == "status" or rest == "" then
      if TP.Discord then
        TP.Print(TP.Discord.StatusLine())
        local d = TP.Discord.Config()
        TP.Print(
          string.format(
            "Toggles guild=%s craft=%s trade=%s - queue %d",
            d.mirrorGuild and "on" or "off",
            d.mirrorCraft and "on" or "off",
            d.mirrorTrade and "on" or "off",
            #(d.queue or {})
          )
        )
        TP.Print("Companion: companion/pactboard-bridge.mjs - flush with /reload")
        TP.Print("Stuck 'Posted 2 queue 80'? /pact queue clear then restart bridge")
      end
      return
    end
    if (TP.CanManagePact and TP.CanManagePact()) or TP.IsOfficer() then
      if rest:find("discord.com/channels/", 1, true) or rest:find("discordapp.com/channels/", 1, true) then
        TP.Print("|cffff6666That's a channel link, not a webhook.|r")
        TP.Print("Discord -> Server Settings -> Integrations -> Webhooks -> New Webhook -> Copy Webhook URL")
        TP.Print("It looks like: https://discord.com/api/webhooks/ID/TOKEN")
        return
      end
      if rest:find("^https://discord.com/api/webhooks/") or rest:find("^https://discordapp.com/api/webhooks/") then
        TP.Discord.Set("webhook", rest)
        TP.Print("Discord webhook saved for the companion.")
        return
      end
    end
    TP.Print("Usage: /pact bridge | /pact bridge test | /pact bridge <webhook-url>")
    TP.Print("Webhook URL must start with https://discord.com/api/webhooks/")
    return
  end
  if cmd == "flush" then
    TP.Print(
      string.format(
        "Discord queue: %d event(s). |cffffff00/reload|r (or log out) writes them for the companion.",
        TP.Discord and TP.Discord.QueueSize() or 0
      )
    )
    return
  end
  if cmd == "version" or cmd == "ver" then
    TP.Print(string.format("Pactboard |cffffd100v%s|r - Interface 16001 - Forever", TP.VERSION))
    local on, total = 0, 0
    if TP.Roster and TP.Roster.OnlineCount then
      on, total = TP.Roster.OnlineCount()
    end
    local last = TP.Comm and TP.Comm.LastSyncAt and TP.Comm.LastSyncAt() or 0
    TP.Print(
      string.format(
        "Guild %s - roster %d/%d - last sync %s",
        IsInGuild() and (GetGuildInfo("player") or "yes") or "no",
        on,
        total,
        last > 0 and (TP.Util and TP.Util.RelativeTime and TP.Util.RelativeTime(last) or "yes") or "never"
      )
    )
    return
  end
  if cmd == "manual" or cmd == "guide" then
    if TP.UI and TP.UI.ShowTab then
      TP.UI.ShowTab("manual")
    else
      TP.Print("Open /pact first, then /pact manual.")
    end
    return
  end
  if cmd == "help" then
    TP.Print("/pact - /pact welcome|atlas|craft|trade|groups|layer|recruit|week|settings|lead")
    TP.Print("/pact layer [ask|cancel|host|leave] - /pact invite AltName - /pact invites clear - /pact groups")
    TP.Print("/pact verify - /pact verified - /pact sworn Name - /pact verify Main Alt")
    TP.Print("/pact unlink Main Alt - /pact tenure Name [daysAgo] - /pact bonus Name 5")
    TP.Print("/pact export [n|copy] - /pact copy - /pact digest - /pact bump - /pact sync - /pact purge")
    TP.Print("/pact bridge [test|webhook-url] - /pact flush - Discord companion")
    TP.Print("/pact ready - /pact manual - /pact version - keys 1-9 switch tabs")
    return
  end
  TP.Print("Unknown. Try /pact help")
end

SLASH_PACTBOARD1 = "/pact"
SLASH_PACTBOARD2 = "/pactboard"
SLASH_PACTBOARD3 = "/haven"
SlashCmdList.PACTBOARD = handleSlash

local aliases = (PactboardProfile and PactboardProfile.slashAliases) or {}
local reserved = { pact = true, pactboard = true, haven = true }
for i, alias in ipairs(aliases) do
  if not reserved[alias] then
    _G["SLASH_PACTBOARDALT" .. i] = "/" .. alias
  end
end
if #aliases > 0 then
  local extra = false
  for _, alias in ipairs(aliases) do
    if not reserved[alias] then
      extra = true
      break
    end
  end
  if extra then
    SlashCmdList.PACTBOARDALT = handleSlash
  end
end
