Guildhaven = Guildhaven or {}
local GH = Guildhaven

GH.ADDON_NAME = "Guildhaven"
GH.VERSION = "1.1.0"
GH.PREFIX = "GHaven1"

-- After() works even if C_Timer is missing on very old clients.
function GH.After(seconds, fn)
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

function GH.PlayerKey(unit)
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

function GH.ShortName(playerKey)
  if not playerKey or playerKey == "" then
    return "?"
  end
  local name = strsplit("-", playerKey)
  return name or playerKey
end

function GH.NormalizeKey(input)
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

function GH.Now()
  return time()
end

function GH.WeekId(ts)
  ts = ts or time()
  local d = date("*t", ts)
  local week = math.floor((d.yday - 1) / 7) + 1
  return string.format("%04d-W%02d", d.year, week)
end

function GH.GenerateId(prefix)
  GH.db._seq = (GH.db._seq or 0) + 1
  return string.format("%s-%d-%d", prefix, time(), GH.db._seq)
end

function GH.IsOfficer()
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

function GH.Print(msg)
  local profile = GuildhavenProfile or {}
  local label = profile.guildName or "Guildhaven"
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[" .. label .. "]|r " .. tostring(msg))
end

StaticPopupDialogs["GUILDHAVEN_DISCORD"] = {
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

function GH.OpenDiscord()
  local profile = GuildhavenProfile or {}
  local url = profile.discordInvite
  if not url or url == "" then
    GH.Print("No Discord link set. Officers: set |cffffff00discordInvite|r in GuildProfile.lua")
    return
  end

  if CopyToClipboard then
    CopyToClipboard(url)
    GH.Print("Discord invite copied to clipboard.")
  else
    GH.Print("Discord invite:")
  end
  DEFAULT_CHAT_FRAME:AddMessage("|cff5865F2" .. url .. "|r")

  local guild = profile.guildName or "Guild"
  StaticPopup_Show(
    "GUILDHAVEN_DISCORD",
    guild .. " Discord — copy this invite into your browser:",
    nil,
    url
  )
end

function GH.EnsureDB()
  if not GuildhavenDB then
    GuildhavenDB = {}
  end
  local db = GuildhavenDB
  db.version = db.version or 1
  db.persons = db.persons or {}
  db.crafts = db.crafts or {}
  db.trades = db.trades or {}
  db.contribution = db.contribution or {} -- [personKey] = lifetime points
  db.rankMeta = db.rankMeta or {} -- [personKey] = { lastNotifiedRankId, lastPromotedRankId }
  db.week = db.week or { weekId = GH.WeekId(), scores = {}, events = {} }
  db.settings = db.settings or { showMinimap = true, welcomeSeen = {} }
  db._seq = db._seq or 0

  if db.week.weekId ~= GH.WeekId() then
    -- Soft week rollover: keep lifetime contribution; refresh weekly board.
    db.week = { weekId = GH.WeekId(), scores = {}, events = {} }
  end

  GH.db = db
  return db
end

function GH.PersonKeyForPlayer(playerKey)
  playerKey = GH.NormalizeKey(playerKey) or playerKey
  if GH.Atlas and GH.Atlas.ResolvePerson then
    return GH.Atlas.ResolvePerson(playerKey)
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
    if name == "Guildhaven" then
      GH.EnsureDB()
      if GH.Comm and GH.Comm.Init then
        GH.Comm.Init()
      end
    end
  elseif event == "PLAYER_LOGIN" then
    GH.EnsureDB()
    if GH.Atlas then GH.Atlas.EnsureSelf() end
    if GH.UI then GH.UI.Init() end
    if GH.Welcome then GH.Welcome.MaybePrompt() end
    if GH.Ranks then GH.Ranks.CheckSelfProgress(true) end
    GH.Print("Loaded v" .. GH.VERSION .. ". Type |cffffff00/guildhaven|r or |cffffff00/gh|r — contribution earns rank.")
  elseif event == "PLAYER_GUILD_UPDATE" then
    if IsInGuild() and GH.Comm then
      GH.Comm.RequestSync()
    end
  elseif event == "CHAT_MSG_SYSTEM" then
    if GH.Welcome then GH.Welcome.OnSystemMessage(...) end
  elseif event == "CHAT_MSG_ADDON" then
    if GH.Comm then GH.Comm.OnAddonMessage(...) end
  end
end)

local function handleSlash(msg)
  msg = trim(msg)
  local cmd, rest = msg:match("^(%S+)%s*(.*)$")
  cmd = cmd and cmd:lower() or ""
  rest = trim(rest)

  if cmd == "" or cmd == "open" then
    GH.UI.Toggle()
    return
  end
  if cmd == "atlas" or cmd == "craft" or cmd == "trade" or cmd == "welcome" or cmd == "week" then
    GH.UI.ShowTab(cmd)
    return
  end
  if cmd == "bonus" then
    local who, pts, reason = rest:match("^(%S+)%s+(%-?%d+)%s*(.*)$")
    if who and pts then
      GH.Week.OfficerBonus(who, tonumber(pts), reason)
    else
      GH.Print("Usage: /gh bonus Name 5 optional reason")
    end
    return
  end
  if cmd == "promote" then
    if rest == "" then
      GH.Print("Usage: /gh promote Name")
      return
    end
    GH.Ranks.PromoteToEarned(rest)
    return
  end
  if cmd == "resetweek" then
    if GH.IsOfficer() then
      GH.Week.Reset()
      GH.Print("Weekly scoreboard reset. Lifetime contribution kept.")
    else
      GH.Print("Officers only.")
    end
    return
  end
  if cmd == "discord" or cmd == "disc" then
    GH.OpenDiscord()
    return
  end
  if cmd == "help" then
    GH.Print(" /gh · /gh atlas|craft|trade|welcome|week|discord")
    GH.Print(" /gh bonus Name 5 [reason] · /gh promote Name · /gh resetweek")
    return
  end
  GH.Print("Unknown command. Try /gh help")
end

SLASH_GUILDHAVEN1 = "/guildhaven"
SLASH_GUILDHAVEN2 = "/gh"
SlashCmdList.GUILDHAVEN = handleSlash

-- Profile aliases (/haven, etc.)
local aliases = (GuildhavenProfile and GuildhavenProfile.slashAliases) or {}
for i, alias in ipairs(aliases) do
  _G["SLASH_GUILDHAVENALT" .. i] = "/" .. alias
end
if #aliases > 0 then
  SlashCmdList.GUILDHAVENALT = handleSlash
end
