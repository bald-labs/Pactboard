ThePact = ThePact or {}
local TP = ThePact

TP.ADDON_NAME = "ThePact"
TP.VERSION = "1.4.1"
TP.PREFIX = "ThePact2"

-- After() works even if C_Timer is missing on very old clients.
function TP.After(seconds, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, fn)
    return
  end
  local f = CreateFrame("Frame")
  local elapsed = 0
  f:SetScript("OnUpdate", function(self, e)
    elapsed = elapsed + e
    if elapsed >= seconds then
      self:SetScript("OnUpdate", nil)
      fn()
    end
  end)
end

local function trim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function TP.PlayerKey(unit)
  unit = unit or "player"
  local name, realm = UnitFullName(unit)
  if not name then
    return nil
  end
  if not realm or realm == "" then
    realm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName():gsub("%s+", "")
  end
  return name .. "-" .. realm
end

function TP.ShortName(playerKey)
  if not playerKey or playerKey == "" then
    return "?"
  end
  local name = strsplit("-", tostring(playerKey))
  name = tostring(name or playerKey)
  -- strip junk that some Forever name APIs can leave behind
  name = name:gsub("[^%w%s%-_']", "")
  name = name:gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then
    return "?"
  end
  return name
end

function TP.NormalizeKey(input)
  if not input or input == "" then
    return nil
  end
  input = trim(input)
  if not input:find("-") then
    local realm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName():gsub("%s+", "")
    input = input .. "-" .. realm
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
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or ThePactProfile or {}
  local label = profile.guildName or "The Pact"
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[" .. label .. "]|r " .. tostring(msg))
end

StaticPopupDialogs["THEPACT_DISCORD"] = {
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
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or ThePactProfile or {}
  local url = profile.discordInvite
  if not url or url == "" then
    TP.Print("No Discord link set. Officers: use the Lead tab or edit ThePactProfile.lua")
    return
  end

  if CopyToClipboard then
    CopyToClipboard(url)
    TP.Print("Discord invite copied to clipboard.")
  else
    TP.Print("Discord invite:")
  end
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100" .. url .. "|r")

  local guild = profile.guildName or "Mercenary Pact"
  StaticPopup_Show(
    "THEPACT_DISCORD",
    guild .. " Discord — copy this invite into your browser:",
    nil,
    url
  )
end

function TP.EnsureDB()
  -- Migrate older SavedVariables names if present.
  if not ThePactDB or not next(ThePactDB) then
    if _G.BlackSpadeDB and next(_G.BlackSpadeDB) then
      ThePactDB = _G.BlackSpadeDB
    elseif _G.MercPactDB and next(_G.MercPactDB) then
      ThePactDB = _G.MercPactDB
    elseif _G.GuildhavenDB and next(_G.GuildhavenDB) then
      ThePactDB = _G.GuildhavenDB
    end
  end
  if not ThePactDB then
    ThePactDB = {}
  end
  local db = ThePactDB
  db.version = db.version or 2
  db.persons = db.persons or {}
  db.crafts = db.crafts or {}
  db.trades = db.trades or {}
  db.contribution = db.contribution or {}
  db.rankMeta = db.rankMeta or {}
  db.pendingAlts = db.pendingAlts or {}
  db.liveProfile = db.liveProfile or {}
  db.week = db.week or { weekId = TP.WeekId(), scores = {}, events = {} }
  db.settings = db.settings or { showMinimap = true, welcomeSeen = {} }
  db._seq = db._seq or 0

  -- normalize person records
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
    if name == "ThePact" then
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
    if TP.Atlas then TP.Atlas.EnsureSelf() end
    if TP.UI then TP.UI.Init() end
    if TP.Welcome then TP.Welcome.MaybePrompt() end
    if TP.Ranks then TP.Ranks.CheckSelfProgress(true) end
    TP.Print("Loaded v" .. TP.VERSION .. ". Type |cffffff00/thepact|r or |cffffff00/pact|r — contribution earns rank.")
    if TP.Atlas and TP.Atlas.PendingForMe then
      local pending = TP.Atlas.PendingForMe()
      if #pending > 0 then
        TP.Print(
          string.format(
            "You have %d alt link(s) to confirm — open |cffffff00/tp atlas|r.",
            #pending
          )
        )
      end
    end
  elseif event == "PLAYER_GUILD_UPDATE" then
    if IsInGuild() and TP.Comm then
      TP.Comm.RequestSync()
    end
  elseif event == "CHAT_MSG_SYSTEM" then
    if TP.Welcome then TP.Welcome.OnSystemMessage(...) end
  elseif event == "CHAT_MSG_ADDON" then
    if TP.Comm then TP.Comm.OnAddonMessage(...) end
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
  if cmd == "atlas" or cmd == "craft" or cmd == "trade" or cmd == "welcome" or cmd == "week" or cmd == "lead" then
    TP.UI.ShowTab(cmd)
    return
  end
  if cmd == "verify" then
    local main, alt = rest:match("^(%S+)%s+(%S+)$")
    if main and alt then
      TP.Atlas.OfficerVerify(main, alt)
    else
      TP.Print("Usage: /tp verify Main Alt")
    end
    return
  end
  if cmd == "bonus" then
    local who, pts, reason = rest:match("^(%S+)%s+(%-?%d+)%s*(.*)$")
    if who and pts then
      TP.Week.OfficerBonus(who, tonumber(pts), reason)
    else
      TP.Print("Usage: /tp bonus Name 5 optional reason")
    end
    return
  end
  if cmd == "promote" then
    if rest == "" then
      TP.Print("Usage: /tp promote Name")
      return
    end
    TP.Ranks.PromoteToEarned(rest)
    return
  end
  if cmd == "resetweek" then
    if TP.IsOfficer() then
      TP.Week.Reset()
      TP.Print("Weekly scoreboard reset. Lifetime contribution kept.")
    else
      TP.Print("Officers only.")
    end
    return
  end
  if cmd == "discord" or cmd == "disc" then
    TP.OpenDiscord()
    return
  end
  if cmd == "help" then
    TP.Print(" /tp · /tp welcome|atlas|craft|trade|week|lead|discord")
    TP.Print(" /tp bonus Name 5 [reason] · /tp promote Name · /tp verify Main Alt")
    TP.Print(" /tp resetweek")
    return
  end
  TP.Print("Unknown command. Try /tp help")
end

SLASH_THEPACT1 = "/thepact"
SLASH_THEPACT2 = "/pact"
SLASH_THEPACT3 = "/tp"
SlashCmdList.THEPACT = handleSlash

-- Extra aliases from ThePactProfile.slashAliases
local aliases = (ThePactProfile and ThePactProfile.slashAliases) or {}
for i, alias in ipairs(aliases) do
  _G["SLASH_THEPACTALT" .. i] = "/" .. alias
end
if #aliases > 0 then
  SlashCmdList.THEPACTALT = handleSlash
end
