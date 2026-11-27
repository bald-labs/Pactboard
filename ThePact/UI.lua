--[[
  The Pact — UI (WoW Forever / Mainline-safe)
  Uses BackdropTemplate only — does not depend on BasicFrameTemplateWithInset.Inset,
  which can leave a blank panel on Forever.
]]

ThePact = ThePact or {}
local TP = ThePact
TP.UI = {}

local TAB_ORDER = { "welcome", "atlas", "craft", "trade", "week" }
local TAB_LABELS = {
  welcome = "Welcome",
  atlas = "Atlas",
  craft = "Craft",
  trade = "Trade",
  week = "This Week",
}

local frame, content, scrollChild, tabButtons, activeTab
local lines = {}
local editBoxes = {}

local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    TP.Print("|cffff6666UI error:|r " .. tostring(err))
  end
  return ok
end

local function applyBackdrop(f)
  if not f.SetBackdrop then
    Mixin(f, BackdropTemplateMixin)
  end
  f:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false,
    edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  f:SetBackdropColor(0.06, 0.06, 0.06, 0.96)
  f:SetBackdropBorderColor(0.83, 0.69, 0.22, 0.95)
end

local function clearLines()
  for _, l in ipairs(lines) do
    l:Hide()
    l:SetText("")
  end
end

local function getLine(i)
  if not lines[i] then
    local fs = scrollChild:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    fs:SetWidth(500)
    fs:SetWordWrap(true)
    fs:SetTextColor(0.92, 0.90, 0.84)
    lines[i] = fs
  end
  return lines[i]
end

local function layoutLines(startY)
  local y = startY or -8
  for _, l in ipairs(lines) do
    if l:IsShown() then
      l:ClearAllPoints()
      l:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 12, y)
      y = y - (math.max(l:GetStringHeight(), 14) + 6)
    end
  end
  scrollChild:SetHeight(math.max(400, -y + 40))
end

local function getEdit(name, width)
  if editBoxes[name] then
    return editBoxes[name]
  end
  local eb = CreateFrame("EditBox", "ThePactEdit_" .. name, scrollChild, "InputBoxTemplate")
  eb:SetAutoFocus(false)
  eb:SetHeight(22)
  eb:SetWidth(width or 160)
  eb:SetFontObject("GameFontHighlight")
  eb:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  editBoxes[name] = eb
  return eb
end

local function hideEdits()
  for _, eb in pairs(editBoxes) do
    eb:Hide()
  end
end

local function hideTabExtras()
  if not frame then
    return
  end
  if frame.craftBtn then
    frame.craftBtn:Hide()
  end
  if frame.tradeBtn then
    frame.tradeBtn:Hide()
  end
  if frame.welcomeDiscordBtn then
    frame.welcomeDiscordBtn:Hide()
  end
  if frame.craftActions then
    for _, b in ipairs(frame.craftActions) do
      b:Hide()
    end
  end
  if frame.tradeActions then
    for _, b in ipairs(frame.tradeActions) do
      b:Hide()
    end
  end
  if frame.promoteButtons then
    for _, b in ipairs(frame.promoteButtons) do
      b:Hide()
    end
  end
end

local function paintHeader()
  local profile = ThePactProfile or {}
  if frame.title then
    frame.title:SetText(profile.guildName or "Mercenary Pact")
  end
  if frame.subtitle then
    frame.subtitle:SetText(profile.tagline or "The Pact — earn your keep.")
  end
  if frame.discordBtn then
    frame.discordBtn:SetText(profile.discordLabel or "Discord")
    if profile.discordInvite and profile.discordInvite ~= "" then
      frame.discordBtn:Show()
    else
      frame.discordBtn:Hide()
    end
  end
end

local function makeActionButton(pool, idx)
  local btn = pool[idx]
  if not btn then
    btn = CreateFrame("Button", nil, scrollChild, "UIPanelButtonTemplate")
    btn:SetSize(80, 22)
    pool[idx] = btn
  end
  return btn
end

local function renderAtlas()
  clearLines()
  hideEdits()
  hideTabExtras()
  local i = 1
  local function add(text)
    local l = getLine(i)
    l:SetText(text)
    l:Show()
    i = i + 1
  end

  add("|cffffd100Your card|r — claim alts so contribution stays with you.")
  add(" ")
  local claim = getEdit("atlasAlt", 180)
  claim:Show()
  claim:ClearAllPoints()
  claim:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 12, -36)
  claim:SetText("")
  claim:SetScript("OnEnterPressed", function(self)
    TP.Atlas.ClaimAlt(self:GetText())
    self:SetText("")
    TP.UI.Refresh()
  end)

  local note = getEdit("atlasNote", 280)
  note:Show()
  note:ClearAllPoints()
  note:SetPoint("LEFT", claim, "RIGHT", 12, 0)
  local me = TP.Atlas.Get(TP.PersonKeyForPlayer(TP.PlayerKey()))
  note:SetText((me and me.publicNote) or "")
  note:SetScript("OnEnterPressed", function(self)
    TP.Atlas.SetPublicNote(self:GetText())
    self:ClearFocus()
  end)

  add(" ")
  add(" ")
  add("|cffaaaaaaAlt name + Enter to claim. Note + Enter saves your public blurb.|r")
  add(" ")

  for _, row in ipairs(TP.Atlas.List()) do
    local alts = ""
    if #row.alts > 0 then
      local names = {}
      for _, a in ipairs(row.alts) do
        table.insert(names, TP.ShortName(a))
      end
      alts = " |cff88ccaaalts: " .. table.concat(names, ", ") .. "|r"
    end
    local prog = TP.Ranks.Progress(row.main)
    add(
      string.format(
        "|cffffffff%s|r  |cffffd100%s|r (%d life)%s",
        TP.ShortName(row.main),
        prog.current and prog.current.name or "?",
        prog.score,
        alts
      )
    )
    if row.publicNote ~= "" then
      add("  |cffaaaaaa" .. row.publicNote .. "|r")
    end
  end
  layoutLines(-70)
end

local function renderCraft()
  clearLines()
  hideEdits()
  hideTabExtras()
  local i = 1
  local function add(text)
    local l = getLine(i)
    l:SetText(text)
    l:Show()
    i = i + 1
  end

  local policy = (ThePactProfile and ThePactProfile.craftPolicy) or ""
  add("|cffffd100Craft queue|r — fulfilling crafts earns contribution toward rank.")
  add("|cffaaaaaa" .. policy .. "|r")
  add(" ")

  local item = getEdit("craftItem", 220)
  local note = getEdit("craftNote", 160)
  item:Show()
  note:Show()
  item:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 12, -48)
  note:SetPoint("LEFT", item, "RIGHT", 10, 0)

  if not frame.craftBtn then
    local b = CreateFrame("Button", nil, scrollChild, "UIPanelButtonTemplate")
    b:SetSize(90, 22)
    b:SetText("Request")
    b:SetScript("OnClick", function()
      TP.Craft.Post(item:GetText(), true, note:GetText())
      item:SetText("")
      note:SetText("")
    end)
    frame.craftBtn = b
  end
  frame.craftBtn:Show()
  frame.craftBtn:ClearAllPoints()
  frame.craftBtn:SetPoint("LEFT", note, "RIGHT", 8, 0)

  add(" ")
  add(" ")
  add("|cffaaaaaaItem (+ optional note), then Request.|r")
  add(" ")

  frame.craftActions = frame.craftActions or {}
  local y = -110
  local actionIdx = 0
  for _, c in ipairs(TP.Craft.List()) do
    if c.status ~= "done" or (c.doneAt and (TP.Now() - c.doneAt) < 86400) then
      local statusColor = c.status == "open" and "00ff88" or (c.status == "claimed" and "ffcc00" or "aaaaaa")
      add(
        string.format(
          "|cff%s[%s]|r %s — %s%s",
          statusColor,
          c.status,
          c.item,
          TP.ShortName(c.requester),
          c.crafter and (" → " .. TP.ShortName(c.crafter)) or ""
        )
      )
      actionIdx = actionIdx + 1
      local btn = makeActionButton(frame.craftActions, actionIdx)
      btn:Show()
      btn:ClearAllPoints()
      btn:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -8, y)
      if c.status == "open" then
        btn:SetText("Claim")
        btn:SetScript("OnClick", function()
          TP.Craft.Claim(c.id)
        end)
      elseif c.status == "claimed" then
        btn:SetText("Done")
        btn:SetScript("OnClick", function()
          TP.Craft.Complete(c.id)
        end)
      else
        btn:Hide()
      end
      y = y - 24
    end
  end
  layoutLines(-100)
end

local function renderTrade()
  clearLines()
  hideEdits()
  hideTabExtras()
  local i = 1
  local function add(text)
    local l = getLine(i)
    l:SetText(text)
    l:Show()
    i = i + 1
  end

  local policy = (ThePactProfile and ThePactProfile.tradePolicy) or ""
  add("|cffffd100Trade board|r — Free to guild listings earn more contribution.")
  add("|cffaaaaaa" .. policy .. "|r")
  add(" ")

  local item = getEdit("tradeItem", 180)
  local price = getEdit("tradePrice", 120)
  local note = getEdit("tradeNote", 140)
  item:Show()
  price:Show()
  note:Show()
  item:ClearAllPoints()
  price:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 12, -48)
  price:SetPoint("LEFT", item, "RIGHT", 8, 0)
  note:SetPoint("LEFT", price, "RIGHT", 8, 0)
  if price:GetText() == "" then
    price:SetText("Free to guild")
  end

  if not frame.tradeBtn then
    local b = CreateFrame("Button", nil, scrollChild, "UIPanelButtonTemplate")
    b:SetSize(70, 22)
    b:SetText("List")
    b:SetScript("OnClick", function()
      TP.Trade.Post(item:GetText(), price:GetText(), note:GetText())
      item:SetText("")
      note:SetText("")
      price:SetText("Free to guild")
    end)
    frame.tradeBtn = b
  end
  frame.tradeBtn:Show()
  frame.tradeBtn:ClearAllPoints()
  frame.tradeBtn:SetPoint("LEFT", note, "RIGHT", 8, 0)

  add(" ")
  add(" ")
  add("|cffaaaaaaItem · price · note → List.|r")
  add(" ")

  frame.tradeActions = frame.tradeActions or {}
  local y = -110
  local actionIdx = 0
  for _, t in ipairs(TP.Trade.List()) do
    if t.status ~= "done" or (t.doneAt and (TP.Now() - t.doneAt) < 86400) then
      local statusColor = t.status == "open" and "00ff88" or (t.status == "claimed" and "ffcc00" or "aaaaaa")
      add(
        string.format(
          "|cff%s[%s]|r %s — %s (%s)%s",
          statusColor,
          t.status,
          t.item,
          TP.ShortName(t.seller),
          t.price,
          t.buyer and (" → " .. TP.ShortName(t.buyer)) or ""
        )
      )
      actionIdx = actionIdx + 1
      local btn = makeActionButton(frame.tradeActions, actionIdx)
      btn:ClearAllPoints()
      btn:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -8, y)
      if t.status == "open" then
        btn:Show()
        btn:SetText("Claim")
        btn:SetScript("OnClick", function()
          TP.Trade.Claim(t.id)
        end)
      elseif t.status == "claimed" then
        btn:Show()
        btn:SetText("Done")
        btn:SetScript("OnClick", function()
          TP.Trade.Complete(t.id)
        end)
      else
        btn:Hide()
      end
      y = y - 24
    end
  end
  layoutLines(-100)
end

local function renderWelcome()
  clearLines()
  hideEdits()
  hideTabExtras()
  local i = 1
  local function add(text)
    local l = getLine(i)
    l:SetText(text)
    l:Show()
    i = i + 1
  end

  local profile = ThePactProfile or {}
  add("|cffffd100" .. (profile.guildName or "Mercenary Pact") .. " — Welcome|r")
  add(" ")
  for _, page in ipairs(TP.Welcome.Pages()) do
    add("|cffffd100" .. page.title .. "|r")
    add(page.body)
    add(" ")
  end
  add("|cffffd100Checklist|r")
  for _, item in ipairs(TP.Welcome.Checklist()) do
    add("• " .. item)
  end
  add(" ")
  add("|cffaaaaaaUse Discord (top right) or /tp discord for the invite.|r")

  if not frame.welcomeDiscordBtn then
    local b = CreateFrame("Button", nil, scrollChild, "UIPanelButtonTemplate")
    b:SetSize(140, 24)
    b:SetScript("OnClick", function()
      TP.OpenDiscord()
    end)
    frame.welcomeDiscordBtn = b
  end
  frame.welcomeDiscordBtn:SetText((ThePactProfile and ThePactProfile.discordLabel) or "Join Discord")
  frame.welcomeDiscordBtn:Show()
  frame.welcomeDiscordBtn:ClearAllPoints()
  frame.welcomeDiscordBtn:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 12, -420)

  TP.Welcome.MarkSeen()
  layoutLines(-8)
end

local function renderWeek()
  clearLines()
  hideEdits()
  hideTabExtras()
  local i = 1
  local function add(text)
    local l = getLine(i)
    l:SetText(text)
    l:Show()
    i = i + 1
  end

  local selfProg = TP.Ranks.Progress(TP.PlayerKey())
  local selfKey = TP.PersonKeyForPlayer(TP.PlayerKey())
  add("|cffffd100This Week|r  " .. TP.Week.Id() .. "  — activity feeds lifetime rank.")
  add(
    string.format(
      "You: |cffffd100%s|r · week %d · lifetime %d",
      selfProg.current and selfProg.current.name or "?",
      (TP.db.week.scores[selfKey] or 0),
      selfProg.score
    )
  )
  if selfProg.next then
    local barFilled = math.floor(selfProg.pct * 20 + 0.5)
    local bar = string.rep("=", barFilled) .. string.rep("-", 20 - barFilled)
    add(
      string.format(
        "Next |cffffd100%s|r in %d pts  [|cff66ff66%s|r]",
        selfProg.next.name,
        selfProg.next.minLifetime - selfProg.score,
        bar
      )
    )
  else
    add("You hold the top contribution rank.")
  end
  add(" ")
  add("|cffaaaaaaLeader rule: more activity & contribution = rank up.|r")
  add(" ")
  add("|cffffd100Rank ladder|r")
  for _, r in ipairs(TP.Ranks.List()) do
    local mark = (selfProg.current and selfProg.current.id == r.id) and " |cff00ff88< you|r" or ""
    add(string.format("  %s — %d lifetime%s", r.name, r.minLifetime or 0, mark))
  end
  add(" ")

  frame.promoteButtons = frame.promoteButtons or {}
  if TP.IsOfficer() then
    local candidates = TP.Ranks.PromotionCandidates()
    add("|cffffd100Promotion ready|r (officers)")
    if #candidates == 0 then
      add("  Nobody pending.")
    else
      for idx, cand in ipairs(candidates) do
        add(
          string.format(
            "  %s earned |cffffd100%s|r (%d life)",
            TP.ShortName(cand.personKey),
            cand.current.name,
            cand.score
          )
        )
        local btn = makeActionButton(frame.promoteButtons, idx)
        btn:Show()
        btn:SetText("Promote")
        btn:SetScript("OnClick", function()
          TP.Ranks.PromoteToEarned(cand.personKey)
        end)
      end
    end
    add(" ")
  end

  add("|cffffd100Weekly standings|r")
  local rank = 0
  for _, row in ipairs(TP.Week.Scores()) do
    rank = rank + 1
    if rank > 15 then
      break
    end
    local nextBit = row.nextName and string.format(" -> %s (%d)", row.nextName, row.need) or " · max"
    add(
      string.format(
        "  %2d. %-12s  week %3d  life %4d  |cffffd100%s|r%s",
        rank,
        TP.ShortName(row.person),
        row.week,
        row.life,
        row.rankName,
        nextBit
      )
    )
  end

  add(" ")
  add("|cffffd100Recent contribution|r")
  for idx, ev in ipairs(TP.Week.Events()) do
    if idx > 8 then
      break
    end
    add(string.format("  %+d %s — %s", ev.points, TP.ShortName(ev.person), tostring(ev.reason)))
  end

  layoutLines(-8)

  if TP.IsOfficer() and frame.promoteButtons then
    local y = -220
    for _, btn in ipairs(frame.promoteButtons) do
      if btn:IsShown() then
        btn:ClearAllPoints()
        btn:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -8, y)
        y = y - 24
      end
    end
  end
end

local renderers = {
  atlas = renderAtlas,
  craft = renderCraft,
  trade = renderTrade,
  welcome = renderWelcome,
  week = renderWeek,
}

local function setTab(tab)
  activeTab = tab
  for id, btn in pairs(tabButtons) do
    if id == tab then
      btn:Disable()
    else
      btn:Enable()
    end
  end
  hideTabExtras()
  if renderers[tab] then
    safe(renderers[tab])
  end
end

function TP.UI.Refresh()
  if not frame or not frame:IsShown() then
    return
  end
  paintHeader()
  if activeTab and renderers[activeTab] then
    safe(renderers[activeTab])
  end
end

function TP.UI.ShowTab(tab)
  if not frame then
    TP.UI.Init()
  end
  if not frame then
    return
  end
  frame:Show()
  setTab(tab or "welcome")
end

function TP.UI.Toggle()
  if not frame then
    TP.UI.Init()
  end
  if not frame then
    return
  end
  if frame:IsShown() then
    frame:Hide()
  else
    frame:Show()
    setTab(activeTab or "welcome")
  end
end

function TP.UI.Init()
  if frame then
    return
  end

  local ok, err = pcall(function()
    frame = CreateFrame("Frame", "ThePactFrame", UIParent, "BackdropTemplate")
    frame:SetSize(600, 560)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetFrameStrata("DIALOG")
    frame:Hide()
    applyBackdrop(frame)
    tinsert(UISpecialFrames, "ThePactFrame")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
    frame.title:SetTextColor(1, 0.82, 0.2)

    frame.subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.subtitle:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -4)
    frame.subtitle:SetTextColor(0.85, 0.82, 0.72)

    tabButtons = {}
    local x = 14
    for _, id in ipairs(TAB_ORDER) do
      local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
      btn:SetSize(92, 24)
      btn:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -52)
      btn:SetText(TAB_LABELS[id])
      btn:SetScript("OnClick", function()
        setTab(id)
      end)
      tabButtons[id] = btn
      x = x + 96
    end

    local discordBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    discordBtn:SetSize(80, 24)
    discordBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -36, -52)
    discordBtn:SetText("Discord")
    discordBtn:SetScript("OnClick", function()
      TP.OpenDiscord()
    end)
    frame.discordBtn = discordBtn

    local scroll = CreateFrame("ScrollFrame", "ThePactScroll", frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -84)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -34, 14)

    scrollChild = CreateFrame("Frame", nil, scroll)
    scrollChild:SetSize(540, 800)
    scroll:SetScrollChild(scrollChild)
    content = scrollChild

    paintHeader()
    activeTab = "welcome"

    -- Simple minimap button
    local mini = CreateFrame("Button", "ThePactMinimapButton", Minimap or UIParent)
    mini:SetSize(32, 32)
    mini:SetFrameStrata("MEDIUM")
    if Minimap then
      mini:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", -8, -8)
    else
      mini:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
    end
    mini:SetNormalTexture("Interface\\Buttons\\UI-SquareButton-Up")
    mini:SetPushedTexture("Interface\\Buttons\\UI-SquareButton-Down")
    mini:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    local label = mini:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER", 0, 0)
    label:SetText("|cffffd100TP|r")
    mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mini:SetScript("OnClick", function(_, button)
      if button == "RightButton" then
        TP.UI.ShowTab("welcome")
      else
        TP.UI.Toggle()
      end
    end)
    mini:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine("The Pact", 1, 0.82, 0.2)
      GameTooltip:AddLine("Left-click: open (/pact)", 0.85, 0.85, 0.85)
      GameTooltip:AddLine("Right-click: Welcome", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end)
    mini:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)
    frame.minimapButton = mini
  end)

  if not ok then
    TP.Print("|cffff6666Failed to build UI:|r " .. tostring(err))
    frame = nil
    return
  end

  TP.Print("UI ready. Opening Welcome.")
end
