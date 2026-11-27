--[[
  The Pact — polished Forever UI
  Black cloth + gold trim. Dense panels, not empty void.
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

local frame, scroll, scrollChild, tabButtons, activeTab
local rowPool, textPool, editBoxes = {}, {}, {}
local chrome = {}

local GOLD = { 1, 0.82, 0.22 }
local CREAM = { 0.93, 0.90, 0.82 }
local MUTED = { 0.65, 0.62, 0.55 }

local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    TP.Print("|cffff6666UI error:|r " .. tostring(err))
  end
  return ok
end

local function paintBackdrop(f, bgA, borderA)
  if not f.SetBackdrop then
    Mixin(f, BackdropTemplateMixin)
  end
  f:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  f:SetBackdropColor(0.05, 0.05, 0.05, bgA or 0.97)
  f:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], borderA or 0.85)
end

local function hidePool(pool)
  for _, w in ipairs(pool) do
    w:Hide()
  end
end

local function getText(i, size)
  if not textPool[i] then
    local fs = scrollChild:CreateFontString(nil, "ARTWORK", size or "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    textPool[i] = fs
  end
  return textPool[i]
end

local function getRow(i)
  if not rowPool[i] then
    local row = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    paintBackdrop(row, 0.92, 0.55)
    row:SetBackdropColor(0.10, 0.10, 0.10, 0.92)
    row.title = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.title:SetPoint("TOPLEFT", 10, -8)
    row.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    row.body = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.body:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.body:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.body:SetJustifyH("LEFT")
    row.body:SetWordWrap(true)
    row.body:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
    row.meta = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    row.meta:SetPoint("BOTTOMLEFT", 10, 8)
    row.meta:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    row.btn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.btn:SetSize(78, 22)
    row.btn:SetPoint("BOTTOMRIGHT", -8, 8)
    row.btn:Hide()
    rowPool[i] = row
  end
  return rowPool[i]
end

local function getEdit(name, width)
  if not editBoxes[name] then
    local wrap = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    paintBackdrop(wrap, 0.95, 0.4)
    wrap:SetBackdropColor(0.08, 0.08, 0.08, 0.95)
    wrap:SetSize(width or 180, 28)
    local eb = CreateFrame("EditBox", "ThePactEdit_" .. name, wrap, "InputBoxTemplate")
    eb:SetAutoFocus(false)
    eb:SetHeight(20)
    eb:SetPoint("LEFT", 8, 0)
    eb:SetPoint("RIGHT", -8, 0)
    eb:SetFontObject("GameFontHighlight")
    eb:SetScript("OnEscapePressed", function(self)
      self:ClearFocus()
    end)
    wrap.edit = eb
    editBoxes[name] = wrap
  end
  return editBoxes[name]
end

local function hideEdits()
  for _, wrap in pairs(editBoxes) do
    wrap:Hide()
  end
end

local function hideExtras()
  if chrome.primaryBtn then
    chrome.primaryBtn:Hide()
  end
  if chrome.secondaryBtn then
    chrome.secondaryBtn:Hide()
  end
  if chrome.actionBtns then
    for _, b in ipairs(chrome.actionBtns) do
      b:Hide()
    end
  end
end

local function makeChromeButton(key, label, width)
  if not chrome[key] then
    local b = CreateFrame("Button", nil, scrollChild, "UIPanelButtonTemplate")
    b:SetSize(width or 120, 26)
    chrome[key] = b
  end
  chrome[key]:SetText(label)
  return chrome[key]
end

local function layoutY()
  return chrome._y or -8
end

local function bump(dy)
  chrome._y = layoutY() - dy
  return chrome._y
end

local function addHeading(text)
  local i = (chrome._ti or 0) + 1
  chrome._ti = i
  local fs = getText(i, "GameFontNormalLarge")
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, layoutY())
  fs:SetWidth(520)
  fs:SetText(text)
  fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  fs:Show()
  bump(fs:GetStringHeight() + 10)
end

local function addPara(text, width)
  local i = (chrome._ti or 0) + 1
  chrome._ti = i
  local fs = getText(i, "GameFontHighlight")
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, layoutY())
  fs:SetWidth(width or 520)
  fs:SetText(text)
  fs:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
  fs:Show()
  bump(fs:GetStringHeight() + 8)
end

local function addMuted(text)
  local i = (chrome._ti or 0) + 1
  chrome._ti = i
  local fs = getText(i, "GameFontDisableSmall")
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, layoutY())
  fs:SetWidth(520)
  fs:SetText(text)
  fs:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
  fs:Show()
  bump(fs:GetStringHeight() + 8)
end

local function addCard(title, body, meta, btnLabel, onClick)
  local i = (chrome._ri or 0) + 1
  chrome._ri = i
  local row = getRow(i)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 12, layoutY())
  row:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -12, layoutY())
  row.title:SetText(title or "")
  row.body:SetText(body or "")
  row.meta:SetText(meta or "")
  local bodyH = math.max(row.body:GetStringHeight(), 12)
  local h = 18 + row.title:GetStringHeight() + 4 + bodyH + 28
  row:SetHeight(h)
  if btnLabel and onClick then
    row.btn:Show()
    row.btn:SetText(btnLabel)
    row.btn:SetScript("OnClick", onClick)
  else
    row.btn:Hide()
  end
  row:Show()
  bump(h + 8)
end

local function resetLayout()
  hidePool(textPool)
  hidePool(rowPool)
  hideEdits()
  hideExtras()
  chrome._y = -10
  chrome._ti = 0
  chrome._ri = 0
end

local function finishLayout()
  scrollChild:SetHeight(math.max(460, -layoutY() + 30))
  if scroll and scroll.SetVerticalScroll then
    scroll:SetVerticalScroll(0)
  end
end

local function paintHeader()
  local profile = ThePactProfile or {}
  frame.brand:SetText("The Pact")
  frame.guild:SetText(profile.guildName or "Mercenary Pact")
  frame.tagline:SetText(profile.tagline or "Earn your keep.")
  if frame.discordBtn then
    frame.discordBtn:SetText(profile.discordLabel or "Discord")
  end
end

local function renderWelcome()
  resetLayout()
  local profile = ThePactProfile or {}

  addHeading("Welcome to the desk")
  addPara(
    "This is Mercenary Pact's in-game hub. Discord handles voice and schedules — The Pact handles who you are, what you need crafted, what you can trade, and who has been putting in work."
  )
  bump(4)

  for _, page in ipairs(TP.Welcome.Pages()) do
    addCard(page.title, page.body, nil, nil, nil)
  end

  addHeading("First steps")
  for _, item in ipairs(TP.Welcome.Checklist()) do
    addPara("•  " .. item)
  end
  bump(6)

  local discord = makeChromeButton("primaryBtn", (profile.discordLabel or "Join Discord"), 150)
  discord:ClearAllPoints()
  discord:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, layoutY())
  discord:SetScript("OnClick", function()
    TP.OpenDiscord()
  end)
  discord:Show()
  bump(36)

  addMuted("Tip: /thepact  ·  /pact  ·  /tp   |   Right-click the minimap button for Welcome.")
  TP.Welcome.MarkSeen()
  finishLayout()
end

local function renderAtlas()
  resetLayout()
  addHeading("Atlas")
  addPara("Claim your alts so crafts, trades, and rank credit stick to you as a person — not one character.")
  bump(4)

  local claim = getEdit("atlasAlt", 200)
  claim:ClearAllPoints()
  claim:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, layoutY())
  claim:Show()
  claim.edit:SetText("")
  claim.edit:SetScript("OnEnterPressed", function(self)
    TP.Atlas.ClaimAlt(self:GetText())
    self:SetText("")
    TP.UI.Refresh()
  end)

  local note = getEdit("atlasNote", 280)
  note:ClearAllPoints()
  note:SetPoint("LEFT", claim, "RIGHT", 10, 0)
  note:Show()
  local me = TP.Atlas.Get(TP.PersonKeyForPlayer(TP.PlayerKey()))
  note.edit:SetText((me and me.publicNote) or "")
  note.edit:SetScript("OnEnterPressed", function(self)
    TP.Atlas.SetPublicNote(self:GetText())
    self:ClearFocus()
  end)
  bump(36)
  addMuted("Left: alt name + Enter to claim.  Right: public note + Enter to save.")
  bump(6)

  local list = TP.Atlas.List()
  if #list == 0 then
    addCard("No cards yet", "Claim an alt above or wait for guildmates to open The Pact.", nil, nil, nil)
  else
    for _, row in ipairs(list) do
      local prog = TP.Ranks.Progress(row.main)
      local altText = ""
      if #row.alts > 0 then
        local names = {}
        for _, a in ipairs(row.alts) do
          table.insert(names, TP.ShortName(a))
        end
        altText = "Alts: " .. table.concat(names, ", ")
      else
        altText = "No alts claimed"
      end
      local body = (row.publicNote ~= "" and row.publicNote .. "\n" or "") .. altText
      addCard(
        string.format("%s  ·  %s", TP.ShortName(row.main), prog.current and prog.current.name or "?"),
        body,
        string.format("%d lifetime contribution", prog.score),
        nil,
        nil
      )
    end
  end
  finishLayout()
end

local function renderCraft()
  resetLayout()
  local policy = (ThePactProfile and ThePactProfile.craftPolicy) or ""
  addHeading("Craft")
  addPara("Post what you need. Crafters claim and complete — that earns contribution toward rank.")
  addMuted(policy)
  bump(4)

  local item = getEdit("craftItem", 240)
  local note = getEdit("craftNote", 180)
  item:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, layoutY())
  note:SetPoint("LEFT", item, "RIGHT", 8, 0)
  item:Show()
  note:Show()

  local req = makeChromeButton("primaryBtn", "Request", 90)
  req:ClearAllPoints()
  req:SetPoint("LEFT", note, "RIGHT", 8, 0)
  req:SetScript("OnClick", function()
    TP.Craft.Post(item.edit:GetText(), true, note.edit:GetText())
    item.edit:SetText("")
    note.edit:SetText("")
  end)
  req:Show()
  bump(40)
  addMuted("Item name or enchant  ·  optional note  ·  Request")
  bump(8)

  local any = false
  for _, c in ipairs(TP.Craft.List()) do
    if c.status ~= "done" or (c.doneAt and (TP.Now() - c.doneAt) < 86400) then
      any = true
      local meta = string.format(
        "%s%s",
        TP.ShortName(c.requester),
        c.crafter and (" → " .. TP.ShortName(c.crafter)) or ""
      )
      local label, handler
      if c.status == "open" then
        label, handler = "Claim", function()
          TP.Craft.Claim(c.id)
        end
      elseif c.status == "claimed" then
        label, handler = "Done", function()
          TP.Craft.Complete(c.id)
        end
      end
      addCard(
        string.format("[%s]  %s", c.status, c.item),
        meta,
        c.matsReady and "Mats ready" or "Mats TBD",
        label,
        handler
      )
    end
  end
  if not any then
    addCard("Queue empty", "No open craft requests. Be the first to post one.", nil, nil, nil)
  end
  finishLayout()
end

local function renderTrade()
  resetLayout()
  local policy = (ThePactProfile and ThePactProfile.tradePolicy) or ""
  addHeading("Trade")
  addPara("List BoEs and mats for the guild. Free to guild listings earn more contribution.")
  addMuted(policy)
  bump(4)

  local item = getEdit("tradeItem", 180)
  local price = getEdit("tradePrice", 130)
  local note = getEdit("tradeNote", 150)
  item:ClearAllPoints()
  price:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, layoutY())
  price:SetPoint("LEFT", item, "RIGHT", 8, 0)
  note:SetPoint("LEFT", price, "RIGHT", 8, 0)
  item:Show()
  price:Show()
  note:Show()
  if price.edit:GetText() == "" then
    price.edit:SetText("Free to guild")
  end

  local listBtn = makeChromeButton("primaryBtn", "List", 70)
  listBtn:ClearAllPoints()
  listBtn:SetPoint("LEFT", note, "RIGHT", 8, 0)
  listBtn:SetScript("OnClick", function()
    TP.Trade.Post(item.edit:GetText(), price.edit:GetText(), note.edit:GetText())
    item.edit:SetText("")
    note.edit:SetText("")
    price.edit:SetText("Free to guild")
  end)
  listBtn:Show()
  bump(40)
  addMuted("Item  ·  price  ·  note  ·  List")
  bump(8)

  local any = false
  for _, t in ipairs(TP.Trade.List()) do
    if t.status ~= "done" or (t.doneAt and (TP.Now() - t.doneAt) < 86400) then
      any = true
      local meta = string.format(
        "%s%s",
        TP.ShortName(t.seller),
        t.buyer and (" → " .. TP.ShortName(t.buyer)) or ""
      )
      local label, handler
      if t.status == "open" then
        label, handler = "Claim", function()
          TP.Trade.Claim(t.id)
        end
      elseif t.status == "claimed" then
        label, handler = "Done", function()
          TP.Trade.Complete(t.id)
        end
      end
      addCard(
        string.format("[%s]  %s", t.status, t.item),
        meta,
        t.price,
        label,
        handler
      )
    end
  end
  if not any then
    addCard("Board empty", "No listings yet. Drop a BoE or mats for the guild.", nil, nil, nil)
  end
  finishLayout()
end

local function renderWeek()
  resetLayout()
  local selfProg = TP.Ranks.Progress(TP.PlayerKey())
  local selfKey = TP.PersonKeyForPlayer(TP.PlayerKey())
  local weekPts = TP.db.week.scores[selfKey] or 0

  addHeading("This Week  ·  " .. TP.Week.Id())
  addPara("More activity and contribution = rank up. Crafts, free trades, and officer bonuses all count.")
  bump(4)

  local barFilled = math.floor((selfProg.next and selfProg.pct or 1) * 24 + 0.5)
  local bar = string.rep("█", barFilled) .. string.rep("░", 24 - barFilled)
  local nextLine = selfProg.next
      and string.format("Next: %s in %d pts", selfProg.next.name, selfProg.next.minLifetime - selfProg.score)
    or "Top contribution rank"

  addCard(
    string.format("You  ·  %s", selfProg.current and selfProg.current.name or "?"),
    string.format("This week: %d    Lifetime: %d\n%s\n%s", weekPts, selfProg.score, nextLine, bar),
    "Keep helping the commons to climb",
    nil,
    nil
  )

  addHeading("Rank ladder")
  for _, r in ipairs(TP.Ranks.List()) do
    local mark = (selfProg.current and selfProg.current.id == r.id) and "  ← you" or ""
    addPara(string.format("%s — %d lifetime%s", r.name, r.minLifetime or 0, mark))
  end
  bump(6)

  if TP.IsOfficer() then
    addHeading("Promotion ready")
    local candidates = TP.Ranks.PromotionCandidates()
    if #candidates == 0 then
      addCard("All clear", "Nobody is waiting on a promote right now.", nil, nil, nil)
    else
      for _, cand in ipairs(candidates) do
        local person = cand.personKey
        addCard(
          string.format("%s earned %s", TP.ShortName(person), cand.current.name),
          string.format("%d lifetime contribution", cand.score),
          "Officer action",
          "Promote",
          function()
            TP.Ranks.PromoteToEarned(person)
          end
        )
      end
    end
  end

  addHeading("Standings")
  local rank = 0
  for _, row in ipairs(TP.Week.Scores()) do
    rank = rank + 1
    if rank > 12 then
      break
    end
    local nextBit = row.nextName and string.format("→ %s (%d)", row.nextName, row.need) or "max"
    addCard(
      string.format("#%d  %s  ·  %s", rank, TP.ShortName(row.person), row.rankName),
      string.format("Week %d    Life %d    %s", row.week, row.life, nextBit),
      nil,
      nil,
      nil
    )
  end

  addHeading("Recent")
  local evs = TP.Week.Events()
  if #evs == 0 then
    addMuted("No contribution events yet this week.")
  else
    for idx, ev in ipairs(evs) do
      if idx > 8 then
        break
      end
      addPara(string.format("%+d  %s — %s", ev.points, TP.ShortName(ev.person), tostring(ev.reason)))
    end
  end
  finishLayout()
end

local renderers = {
  welcome = renderWelcome,
  atlas = renderAtlas,
  craft = renderCraft,
  trade = renderTrade,
  week = renderWeek,
}

local function styleTab(btn, selected)
  if selected then
    btn:Disable()
    btn:SetNormalFontObject("GameFontHighlight")
  else
    btn:Enable()
    btn:SetNormalFontObject("GameFontNormal")
  end
end

local function setTab(tab)
  activeTab = tab
  for id, btn in pairs(tabButtons) do
    styleTab(btn, id == tab)
  end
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
    frame:SetSize(640, 600)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetFrameStrata("DIALOG")
    frame:Hide()
    paintBackdrop(frame, 0.98, 0.95)
    tinsert(UISpecialFrames, "ThePactFrame")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    -- Brand header
    frame.brand = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.brand:SetPoint("TOPLEFT", 18, -14)
    frame.brand:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    frame.brand:SetText("The Pact")

    frame.guild = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.guild:SetPoint("LEFT", frame.brand, "RIGHT", 10, 0)
    frame.guild:SetTextColor(CREAM[1], CREAM[2], CREAM[3])

    frame.tagline = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.tagline:SetPoint("TOPLEFT", frame.brand, "BOTTOMLEFT", 0, -2)
    frame.tagline:SetTextColor(MUTED[1], MUTED[2], MUTED[3])

    local rule = frame:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.55)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 16, -48)
    rule:SetPoint("TOPRIGHT", -16, -48)

    tabButtons = {}
    local x = 16
    for _, id in ipairs(TAB_ORDER) do
      local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
      btn:SetSize(96, 26)
      btn:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -58)
      btn:SetText(TAB_LABELS[id])
      btn:SetScript("OnClick", function()
        setTab(id)
      end)
      tabButtons[id] = btn
      x = x + 100
    end

    local discordBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    discordBtn:SetSize(86, 26)
    discordBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -40, -58)
    discordBtn:SetText("Discord")
    discordBtn:SetScript("OnClick", function()
      TP.OpenDiscord()
    end)
    frame.discordBtn = discordBtn

    local panel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", 12, -92)
    panel:SetPoint("BOTTOMRIGHT", -12, 12)
    paintBackdrop(panel, 0.94, 0.35)
    panel:SetBackdropColor(0.07, 0.07, 0.07, 0.94)
    frame.panel = panel

    scroll = CreateFrame("ScrollFrame", "ThePactScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)

    scrollChild = CreateFrame("Frame", nil, scroll)
    scrollChild:SetSize(560, 900)
    scroll:SetScrollChild(scrollChild)

    paintHeader()
    activeTab = "welcome"

    local mini = CreateFrame("Button", "ThePactMinimapButton", Minimap or UIParent)
    mini:SetSize(32, 32)
    mini:SetFrameStrata("MEDIUM")
    if Minimap then
      mini:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", -10, -8)
    else
      mini:SetPoint("CENTER", UIParent, "CENTER", 220, 0)
    end
    mini:SetNormalTexture("Interface\\Buttons\\UI-SquareButton-Up")
    mini:SetPushedTexture("Interface\\Buttons\\UI-SquareButton-Down")
    mini:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    local label = mini:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER")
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
      GameTooltip:AddLine("The Pact", 1, 0.82, 0.22)
      GameTooltip:AddLine("Left-click: open desk", 0.85, 0.85, 0.85)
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
  end
end
