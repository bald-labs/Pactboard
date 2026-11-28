Pactboard = Pactboard or {}
local TP = Pactboard
TP.Settings = {}

local DEFAULTS = {
  showMinimap = true,
  announceGuild = true,
  defaultTab = "welcome",
  rememberLastTab = true,
  lastTab = "welcome",
  compactCards = true,
  alertSound = true,
  alertToast = true,
  alertJump = false, -- don't force-open Craft/Trade when claimed
  staleDays = 7,
  lastSeenVersion = "",
  lastSyncAt = 0,
  discordJoined = false,
  layerHost = true, -- offer Invites when guildmates ask to swap layers
  layerAnnounce = true, -- also post ask line to guild chat
  layerAutoLeave = true, -- leave party after accepting a layer invite
  layerLeaveDelay = 15, -- seconds grouped before auto LeaveParty
  attentionNudge = true, -- toast when claims/posts go stale
}

function TP.Settings.All()
  TP.EnsureDB()
  local s = TP.db.settings
  for k, v in pairs(DEFAULTS) do
    if s[k] == nil then
      s[k] = v
    end
  end
  return s
end

function TP.Settings.Get(key)
  return TP.Settings.All()[key]
end

function TP.Settings.Set(key, value)
  TP.EnsureDB()
  TP.db.settings[key] = value
  if key == "showMinimap" and TP.UI and TP.UI.ApplyMinimap then
    TP.UI.ApplyMinimap()
  end
  if TP.UI then
    TP.UI.Refresh()
  end
  return true
end

function TP.Settings.Toggle(key)
  local cur = TP.Settings.Get(key)
  return TP.Settings.Set(key, not cur)
end
