Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.UI = {}

local TAB_ORDER = { "welcome", "atlas", "craft", "trade", "week" }
local TAB_LABELS = {
  welcome = "Welcome",
  atlas = "Atlas",
  craft = "Craft",
  trade = "Trade",
  week = "This Week",
}

local frame, content, tabButtons, activeTab
local lines = {}

local function clearLines()
  for _, l in ipairs(lines) do
    l:Hide()
    l:SetText("")
  end
end

local function getLine(i)
  if not lines[i] then
    local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetWidth(520)
    fs:SetWordWrap(true)
    lines[i] = fs
  end
  return lines[i]
end

local function layoutLines(startY)
  local y = startY or -8
  for i, l in ipairs(lines) do
    if l:IsShown() then
      l:ClearAllPoints()
      l:SetPoint("TOPLEFT", content, "TOPLEFT", 12, y)
      y = y - (l:GetStringHeight() + 6)
    end
  end
end

local editBoxes = {}

local function getEdit(name, parent, width)
  if editBoxes[name] then
    return editBoxes[name]
  end
  local eb = CreateFrame("EditBox", "GuildhavenEdit_" .. name, parent, "InputBoxTemplate")
  eb:SetAutoFocus(false)
  eb:SetHeight(20)
  eb:SetWidth(width or 160)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  editBoxes[name] = eb
  return eb
end

local function hideEdits()
  for _, eb in pairs(editBoxes) do
    eb:Hide()
  end
end

local function paintHeader()
  local profile = GuildhavenProfile or {}
  frame.title:SetText(profile.guildName or "Guildhaven")
  frame.subtitle:SetText(profile.tagline or "Premier guild desk")
  if frame.discordBtn then
    frame.discordBtn:SetText(profile.discordLabel or "Discord")
    local url = profile.discordInvite
    if url and url ~= "" then
      frame.discordBtn:Show()
      frame.discordBtn:Enable()
    else
      frame.discordBtn:Hide()
    end
  end
end

local function hideTabExtras()
  if frame.craftBtn then frame.craftBtn:Hide() end
  if frame.tradeBtn then frame.tradeBtn:Hide() end
  if frame.welcomeDiscordBtn then frame.welcomeDiscordBtn:Hide() end
  if frame.craftActions then
    for _, b in ipairs(frame.craftActions) do b:Hide() end
  end
  if frame.tradeActions then
    for _, b in ipairs(frame.tradeActions) do b:Hide() end
  end
  if frame.promoteButtons then
    for _, b in ipairs(frame.promoteButtons) do b:Hide() end
  end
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
  local claim = getEdit("atlasAlt", content, 180)
  claim:Show()
  claim:ClearAllPoints()
  claim:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -28)
  claim:SetText("")
  claim:SetScript("OnEnterPressed", function(self)
    GH.Atlas.ClaimAlt(self:GetText())
    self:SetText("")
    GH.UI.Refresh()
  end)

  local note = getEdit("atlasNote", content, 280)
  note:Show()
  note:ClearAllPoints()
  note:SetPoint("LEFT", claim, "RIGHT", 16, 0)
  local me = GH.Atlas.Get(GH.PersonKeyForPlayer(GH.PlayerKey()))
  note:SetText(me and me.publicNote or "")
  note:SetScript("OnEnterPressed", function(self)
    GH.Atlas.SetPublicNote(self:GetText())
    self:ClearFocus()
  end)

  add(" ")
  add(" ")
  add("|cffaaaaaaEnter alt name + Enter to claim. Note box + Enter saves your public blurb.|r")
  add(" ")

  for _, row in ipairs(GH.Atlas.List()) do
    local alts = #row.alts > 0 and (" |cff66ccffalts: " .. table.concat(
      (function()
        local t = {}
        for _, a in ipairs(row.alts) do table.insert(t, GH.ShortName(a)) end
        return t
      end)(),
      ", "
    ) .. "|r") or ""
    local prog = GH.Ranks.Progress(row.main)
    add(
      string.format(
        "|cffffffff%s|r  |cffffd100%s|r (%d life)%s",
        GH.ShortName(row.main),
        prog.current and prog.current.name or "?",
        prog.score,
        alts
      )
    )
    if row.publicNote ~= "" then
      add("  |cffaaaaaa" .. row.publicNote .. "|r")
    end
    if row.tags ~= "" then
      add("  |cff88ff88" .. row.tags .. "|r")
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

  local policy = (GuildhavenProfile and GuildhavenProfile.craftPolicy) or ""
  add("|cffffd100Craft queue|r — fulfilling crafts earns contribution toward rank.")
  add("|cffaaaaaa" .. policy .. "|r")

  local item = getEdit("craftItem", content, 200)
  local note = getEdit("craftNote", content, 160)
  item:Show()
  note:Show()
  item:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -40)
  note:SetPoint("LEFT", item, "RIGHT", 12, 0)
  if item:GetText() == "" then item:SetText("") end

  if not frame.craftBtn then
    local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetSize(90, 22)
    b:SetText("Request")
    b:SetScript("OnClick", function()
      GH.Craft.Post(item:GetText(), true, note:GetText())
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
  add("|cffaaaaaaItem (+ optional note), then Request. Click lines below to claim / complete.|r")
  add(" ")

  -- Action buttons pool
  frame.craftActions = frame.craftActions or {}
  for _, b in ipairs(frame.craftActions) do
    b:Hide()
  end

  local y = -95
  local actionIdx = 0
  for _, c in ipairs(GH.Craft.List()) do
    if c.status ~= "done" or (c.doneAt and (GH.Now() - c.doneAt) < 86400) then
      local statusColor = c.status == "open" and "00ff88" or (c.status == "claimed" and "ffcc00" or "aaaaaa")
      add(
        string.format(
          "|cff%s[%s]|r %s — %s%s",
          statusColor,
          c.status,
          c.item,
          GH.ShortName(c.requester),
          c.crafter and (" → " .. GH.ShortName(c.crafter)) or ""
        )
      )
      actionIdx = actionIdx + 1
      local btn = frame.craftActions[actionIdx]
      if not btn then
        btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        btn:SetSize(80, 20)
        frame.craftActions[actionIdx] = btn
      end
      btn:Show()
      btn:ClearAllPoints()
      btn:SetPoint("TOPRIGHT", content, "TOPRIGHT", -16, y)
      if c.status == "open" then
        btn:SetText("Claim")
        btn:SetScript("OnClick", function()
          GH.Craft.Claim(c.id)
        end)
      elseif c.status == "claimed" then
        btn:SetText("Done")
        btn:SetScript("OnClick", function()
          GH.Craft.Complete(c.id)
        end)
      else
        btn:SetText("OK")
        btn:Hide()
      end
      y = y - 22
    end
  end
  layoutLines(-90)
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

  local policy = (GuildhavenProfile and GuildhavenProfile.tradePolicy) or ""
  add("|cffffd100Trade board|r — Free to guild listings earn more contribution.")
  add("|cffaaaaaa" .. policy .. "|r")

  local item = getEdit("tradeItem", content, 180)
  local price = getEdit("tradePrice", content, 120)
  local note = getEdit("tradeNote", content, 140)
  item:Show()
  price:Show()
  note:Show()
  item:ClearAllPoints()
  price:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -40)
  price:SetPoint("LEFT", item, "RIGHT", 8, 0)
  note:SetPoint("LEFT", price, "RIGHT", 8, 0)
  if price:GetText() == "" then
    price:SetText("Free to guild")
  end

  if not frame.tradeBtn then
    local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetSize(70, 22)
    b:SetText("List")
    b:SetScript("OnClick", function()
      GH.Trade.Post(item:GetText(), price:GetText(), note:GetText())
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
  add("|cffaaaaaaItem · price · note → List. Claim, then Done after the trade.|r")
  add(" ")

  frame.tradeActions = frame.tradeActions or {}
  for _, b in ipairs(frame.tradeActions) do
    b:Hide()
  end

  local y = -95
  local actionIdx = 0
  for _, t in ipairs(GH.Trade.List()) do
    if t.status ~= "done" or (t.doneAt and (GH.Now() - t.doneAt) < 86400) then
      local statusColor = t.status == "open" and "00ff88" or (t.status == "claimed" and "ffcc00" or "aaaaaa")
      add(
        string.format(
          "|cff%s[%s]|r %s — %s (%s)%s",
          statusColor,
          t.status,
          t.item,
          GH.ShortName(t.seller),
          t.price,
          t.buyer and (" → " .. GH.ShortName(t.buyer)) or ""
        )
      )
      actionIdx = actionIdx + 1
      local btn = frame.tradeActions[actionIdx]
      if not btn then
        btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        btn:SetSize(80, 20)
        frame.tradeActions[actionIdx] = btn
      end
      btn:ClearAllPoints()
      btn:SetPoint("TOPRIGHT", content, "TOPRIGHT", -16, y)
      if t.status == "open" then
        btn:Show()
        btn:SetText("Claim")
        btn:SetScript("OnClick", function()
          GH.Trade.Claim(t.id)
        end)
      elseif t.status == "claimed" then
        btn:Show()
        btn:SetText("Done")
        btn:SetScript("OnClick", function()
          GH.Trade.Complete(t.id)
        end)
      else
        btn:Hide()
      end
      y = y - 22
    end
  end
  layoutLines(-90)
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

  local profile = GuildhavenProfile or {}
  add("|cffffd100" .. (profile.guildName or "Guildhaven") .. " — Welcome|r")
  add(" ")
  for _, page in ipairs(GH.Welcome.Pages()) do
    add("|cffffd100" .. page.title .. "|r")
    add(page.body)
    add(" ")
  end
  add("|cffffd100Checklist|r")
  for _, item in ipairs(GH.Welcome.Checklist()) do
    add("• " .. item)
  end
  add(" ")
  add("|cffaaaaaaUse the Discord button (top right) or type /gh discord for the invite.|r")

  if not frame.welcomeDiscordBtn then
    local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetSize(140, 24)
    b:SetText((GuildhavenProfile and GuildhavenProfile.discordLabel) or "Join Discord")
    b:SetScript("OnClick", function()
      GH.OpenDiscord()
    end)
    frame.welcomeDiscordBtn = b
  end
  frame.welcomeDiscordBtn:Show()
  frame.welcomeDiscordBtn:ClearAllPoints()
  frame.welcomeDiscordBtn:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", 12, 12)
  frame.welcomeDiscordBtn:SetText((GuildhavenProfile and GuildhavenProfile.discordLabel) or "Join Discord")

  GH.Welcome.MarkSeen()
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

  local selfProg = GH.Ranks.Progress(GH.PlayerKey())
  add("|cffffd100This Week|r  " .. GH.Week.Id() .. "  — activity feeds lifetime rank.")
  add(
    string.format(
      "You: |cffffd100%s|r · week %d · lifetime %d",
      selfProg.current and selfProg.current.name or "?",
      (GH.db.week.scores[GH.PersonKeyForPlayer(GH.PlayerKey())] or 0),
      selfProg.score
    )
  )
  if selfProg.next then
    local barFilled = math.floor(selfProg.pct * 20 + 0.5)
    local bar = string.rep("█", barFilled) .. string.rep("░", 20 - barFilled)
    add(
      string.format(
        "Next |cffffd100%s|r in %d pts  |cff66ff66%s|r",
        selfProg.next.name,
        selfProg.next.minLifetime - selfProg.score,
        bar
      )
    )
  else
    add("You hold the top contribution rank. Keep setting the pace.")
  end
  add(" ")
  add("|cffaaaaaaLeader rule: more activity & contribution = rank up. Crafts, trades, bonuses count.|r")
  add(" ")

  -- Rank ladder legend
  add("|cffffd100Rank ladder|r")
  for _, r in ipairs(GH.Ranks.List()) do
    local mark = (selfProg.current and selfProg.current.id == r.id) and " |cff00ff88◀ you|r" or ""
    add(string.format("  %s — %d lifetime%s", r.name, r.minLifetime or 0, mark))
  end
  add(" ")

  -- Officer promotion queue
  frame.promoteButtons = frame.promoteButtons or {}
  for _, b in ipairs(frame.promoteButtons) do
    b:Hide()
  end

  if GH.IsOfficer() then
    local candidates = GH.Ranks.PromotionCandidates()
    add("|cffffd100Promotion ready|r (officers)")
    if #candidates == 0 then
      add("  Nobody pending — keep encouraging the commons.")
    else
      local y = -200
      -- Approximate y after ladder; use dynamic from line count later via fixed offset near bottom of list
      for idx, cand in ipairs(candidates) do
        add(
          string.format(
            "  %s earned |cffffd100%s|r (%d life)",
            GH.ShortName(cand.personKey),
            cand.current.name,
            cand.score
          )
        )
        local btn = frame.promoteButtons[idx]
        if not btn then
          btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
          btn:SetSize(90, 20)
          frame.promoteButtons[idx] = btn
        end
        btn:Show()
        btn:SetText("Promote")
        btn:SetScript("OnClick", function()
          GH.Ranks.PromoteToEarned(cand.personKey)
        end)
      end
    end
    add(" ")
  end

  add("|cffffd100Weekly standings|r")
  local rank = 0
  for _, row in ipairs(GH.Week.Scores()) do
    rank = rank + 1
    if rank > 15 then
      break
    end
    local nextBit = row.nextName and string.format(" → %s (%d)", row.nextName, row.need) or " · max"
    add(
      string.format(
        "  %2d. %-12s  week %3d  life %4d  |cffffd100%s|r%s",
        rank,
        GH.ShortName(row.person),
        row.week,
        row.life,
        row.rankName,
        nextBit
      )
    )
  end

  add(" ")
  add("|cffffd100Recent contribution|r")
  for idx, ev in ipairs(GH.Week.Events()) do
    if idx > 8 then
      break
    end
    add(
      string.format(
        "  %+d %s — %s",
        ev.points,
        GH.ShortName(ev.person),
        tostring(ev.reason)
      )
    )
  end

  layoutLines(-8)

  -- Place promote buttons along the right after we know content; simple stack from top mid
  if GH.IsOfficer() then
    local y = -210
    for idx, btn in ipairs(frame.promoteButtons) do
      if btn:IsShown() then
        btn:ClearAllPoints()
        btn:SetPoint("TOPRIGHT", content, "TOPRIGHT", -16, y)
        y = y - 22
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
      btn:LockHighlight()
    else
      btn:UnlockHighlight()
    end
  end
  if frame.craftBtn then frame.craftBtn:Hide() end
  if frame.tradeBtn then frame.tradeBtn:Hide() end
  renderers[tab]()
end

function GH.UI.Refresh()
  if not frame or not frame:IsShown() then
    return
  end
  paintHeader()
  if activeTab and renderers[activeTab] then
    renderers[activeTab]()
  end
end

function GH.UI.ShowTab(tab)
  if not frame then
    GH.UI.Init()
  end
  frame:Show()
  setTab(tab)
end

function GH.UI.Toggle()
  if not frame then
    GH.UI.Init()
  end
  if frame:IsShown() then
    frame:Hide()
  else
    frame:Show()
    setTab(activeTab or "welcome")
  end
end

function GH.UI.Init()
  if frame then
    return
  end

  frame = CreateFrame("Frame", "GuildhavenFrame", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(580, 540)
  frame:SetPoint("CENTER")
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  tinsert(UISpecialFrames, "GuildhavenFrame")

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.title:SetPoint("TOP", frame, "TOP", 0, -4)
  frame.title:SetTextColor(1, 0.82, 0.2)

  frame.subtitle = frame.Inset:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  frame.subtitle:SetPoint("TOPLEFT", frame.Inset, "TOPLEFT", 10, -8)
  frame.subtitle:SetTextColor(0.85, 0.82, 0.72)

  tabButtons = {}
  local x = 8
  for _, id in ipairs(TAB_ORDER) do
    local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    btn:SetSize(86, 22)
    btn:SetPoint("TOPLEFT", frame.Inset, "TOPLEFT", x, -28)
    btn:SetText(TAB_LABELS[id])
    btn:SetScript("OnClick", function()
      setTab(id)
    end)
    tabButtons[id] = btn
    x = x + 90
  end

  -- Always-visible Discord invite button
  local discordBtn = CreateFrame("Button", nil, frame.Inset, "UIPanelButtonTemplate")
  discordBtn:SetSize(78, 22)
  discordBtn:SetPoint("TOPRIGHT", frame.Inset, "TOPRIGHT", -8, -28)
  discordBtn:SetText("Discord")
  discordBtn:SetScript("OnClick", function()
    GH.OpenDiscord()
  end)
  discordBtn:SetScript("OnEnter", function(self)
    local url = GuildhavenProfile and GuildhavenProfile.discordInvite or ""
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Guild Discord", 1, 0.82, 0.2)
    GameTooltip:AddLine("Copy invite link", 0.8, 0.8, 0.8)
    if url ~= "" then
      GameTooltip:AddLine(url, 0.9, 0.85, 0.5, true)
    end
    GameTooltip:Show()
  end)
  discordBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  frame.discordBtn = discordBtn

  content = CreateFrame("Frame", nil, frame.Inset)
  content:SetPoint("TOPLEFT", frame.Inset, "TOPLEFT", 4, -56)
  content:SetPoint("BOTTOMRIGHT", frame.Inset, "BOTTOMRIGHT", -4, 4)

  paintHeader()
  activeTab = "welcome"

  -- Minimap button
  local mini = CreateFrame("Button", "GuildhavenMinimapButton", Minimap or UIParent)
  mini:SetSize(31, 31)
  mini:SetFrameStrata("MEDIUM")
  mini:SetFrameLevel(8)
  mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  if Minimap then
    mini:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 2, -4)
  else
    mini:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
  end

  local border = mini:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT", mini, "TOPLEFT", 0, 0)

  local bg = mini:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetPoint("CENTER", mini, "CENTER", 0, 1)
  bg:SetTexture("Interface\\Buttons\\WHITE8X8")
  bg:SetVertexColor(0.05, 0.05, 0.05, 1)

  local label = mini:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  label:SetPoint("CENTER", mini, "CENTER", 0, 1)
  label:SetText("|cffffd100♠|r")
  local fontPath, _, fontFlags = label:GetFont()
  if fontPath then
    label:SetFont(fontPath, 14, fontFlags)
  end

  mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mini:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      GH.UI.ShowTab("welcome")
    else
      GH.UI.Toggle()
    end
  end)
  mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Guildhaven", 1, 0.82, 0.2)
    GameTooltip:AddLine("Left-click: open desk (/gh)", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right-click: Welcome", 0.65, 0.65, 0.65)
    GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  frame.minimapButton = mini
end
