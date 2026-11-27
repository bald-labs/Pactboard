Pactboard = Pactboard or {}
local TP = Pactboard
TP.Util = {}

local CLASS_COLORS = RAID_CLASS_COLORS
  or {
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
    PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
    HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
    ROGUE = { r = 1.0, g = 0.96, b = 0.41 },
    PRIEST = { r = 1.0, g = 1.0, b = 1.0 },
    SHAMAN = { r = 0.0, g = 0.44, b = 0.87 },
    MAGE = { r = 0.41, g = 0.8, b = 0.94 },
    WARLOCK = { r = 0.58, g = 0.51, b = 0.79 },
    DRUID = { r = 1.0, g = 0.49, b = 0.04 },
  }

function TP.Util.ClassColor(classFile)
  if not classFile then
    return 0.95, 0.78, 0.20
  end
  local c = CLASS_COLORS[classFile]
  if c then
    return c.r or c[1], c.g or c[2], c.b or c[3]
  end
  return 0.93, 0.90, 0.84
end

function TP.Util.ColoredName(playerKey, classFile)
  local short = TP.ShortName(playerKey)
  local r, g, b = TP.Util.ClassColor(classFile)
  return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, short)
end

-- Keep WoW item links intact while trimming plain text.
function TP.Util.TrimItem(text, maxLen)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  maxLen = maxLen or 180
  if text:find("|Hitem:", 1, true) then
    return text:sub(1, math.min(#text, 255))
  end
  return text:sub(1, maxLen)
end

function TP.Util.PlainItemName(text)
  text = tostring(text or "")
  local name = text:match("%[(.-)%]")
  if name and name ~= "" then
    return name
  end
  return text
end

function TP.Util.ItemIcon(text)
  text = tostring(text or "")
  local id = text:match("item:(%d+)")
  if id and GetItemIcon then
    local tex = GetItemIcon(tonumber(id))
    if tex then
      return tex
    end
  end
  return nil
end

function TP.Util.RelativeTime(ts)
  ts = tonumber(ts)
  if not ts then
    return ""
  end
  local ago = math.max(0, (TP.Now and TP.Now() or time()) - ts)
  if ago < 60 then
    return "just now"
  elseif ago < 3600 then
    return string.format("%dm ago", math.floor(ago / 60))
  elseif ago < 86400 then
    return string.format("%dh ago", math.floor(ago / 3600))
  elseif ago < 604800 then
    return string.format("%dd ago", math.floor(ago / 86400))
  end
  return string.format("%dw ago", math.floor(ago / 604800))
end

function TP.Util.StaleDays()
  local d = TP.Settings and TP.Settings.Get("staleDays")
  d = tonumber(d) or 7
  if d < 1 then
    d = 1
  end
  if d > 90 then
    d = 90
  end
  return d
end

function TP.Util.IsStale(created, status)
  if status and status ~= "open" and status ~= "claimed" then
    return false
  end
  created = tonumber(created)
  if not created then
    return false
  end
  local limit = TP.Util.StaleDays() * 86400
  return ((TP.Now and TP.Now() or time()) - created) >= limit
end

function TP.Util.Confirm(title, onAccept)
  StaticPopupDialogs["PACTBOARD_CONFIRM"] = StaticPopupDialogs["PACTBOARD_CONFIRM"]
    or {
      text = "%s",
      button1 = YES,
      button2 = NO,
      timeout = 0,
      whileDead = true,
      hideOnEscape = true,
      preferredIndex = 3,
      OnAccept = function(self)
        local fn = self.data
        if type(fn) == "function" then
          fn()
        end
      end,
    }
  StaticPopup_Show("PACTBOARD_CONFIRM", title, nil, onAccept)
end

function TP.Util.HookItemLinks()
  if TP._itemLinkHooked then
    return
  end
  TP._itemLinkHooked = true
  local prev = ChatEdit_InsertLink
  if not prev then
    return
  end
  function ChatEdit_InsertLink(text)
    if TP.UI and TP.UI.TryInsertItemLink and TP.UI.TryInsertItemLink(text) then
      return true
    end
    return prev(text)
  end
end
