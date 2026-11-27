Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.Welcome = {}

function GH.Welcome.Pages()
  return (GuildhavenProfile and GuildhavenProfile.welcomePages) or {}
end

function GH.Welcome.Checklist()
  return (GuildhavenProfile and GuildhavenProfile.welcomeChecklist) or {}
end

function GH.Welcome.MaybePrompt()
  GH.EnsureDB()
  local key = GH.PlayerKey()
  if not key then
    return
  end
  local seen = GH.db.settings.welcomeSeen or {}
  if seen[key] then
    return
  end
  -- Soft prompt once per character
  GH.After(5, function()
    if GuildhavenDB and GuildhavenDB.settings and not GuildhavenDB.settings.welcomeSeen[key] then
      GH.Print("New here? Open the Welcome tab: |cffffff00/gh welcome|r")
    end
  end)
end

function GH.Welcome.MarkSeen()
  GH.EnsureDB()
  local key = GH.PlayerKey()
  if not key then
    return
  end
  GH.db.settings.welcomeSeen = GH.db.settings.welcomeSeen or {}
  GH.db.settings.welcomeSeen[key] = true
end

function GH.Welcome.OnSystemMessage(msg)
  if not msg then
    return
  end
  -- Best-effort: first guild join style system messages vary by client
  local lower = msg:lower()
  if lower:find("you have joined", 1, true) or lower:find("joined the guild", 1, true) then
    GH.EnsureDB()
    local key = GH.PlayerKey()
    if key then
      GH.db.settings.welcomeSeen[key] = nil
      GH.After(3, function()
        GH.Print("Welcome to the guild — start with |cffffff00/gh welcome|r. Contribution earns rank.")
        if GH.UI then GH.UI.ShowTab("welcome") end
      end)
    end
  end
end
