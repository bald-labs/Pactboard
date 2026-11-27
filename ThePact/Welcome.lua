ThePact = ThePact or {}
local TP = ThePact
TP.Welcome = {}

function TP.Welcome.Pages()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or ThePactProfile or {}
  return profile.welcomePages or {}
end

function TP.Welcome.Checklist()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or ThePactProfile or {}
  return profile.welcomeChecklist or {}
end

function TP.Welcome.MaybePrompt()
  TP.EnsureDB()
  local key = TP.PlayerKey()
  if not key then
    return
  end
  local seen = TP.db.settings.welcomeSeen or {}
  if seen[key] then
    return
  end
  -- Soft prompt once per character
  TP.After(5, function()
    if ThePactDB and ThePactDB.settings and not ThePactDB.settings.welcomeSeen[key] then
      TP.Print("New here? Open the Welcome tab: |cffffff00/tp welcome|r")
    end
  end)
end

function TP.Welcome.MarkSeen()
  TP.EnsureDB()
  local key = TP.PlayerKey()
  if not key then
    return
  end
  TP.db.settings.welcomeSeen = TP.db.settings.welcomeSeen or {}
  TP.db.settings.welcomeSeen[key] = true
end

function TP.Welcome.OnSystemMessage(msg)
  if not msg then
    return
  end
  -- Best-effort: first guild join style system messages vary by client
  local lower = msg:lower()
  if lower:find("you have joined", 1, true) or lower:find("joined the guild", 1, true) then
    TP.EnsureDB()
    local key = TP.PlayerKey()
    if key then
      TP.db.settings.welcomeSeen[key] = nil
      TP.After(3, function()
        TP.Print("Welcome to the guild — start with |cffffff00/tp welcome|r. Contribution earns rank.")
        if TP.UI then TP.UI.ShowTab("welcome") end
      end)
    end
  end
end
