--[[
  Pactboard UI - black/gold guild desk with roster/item pickers.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.UI = {}

local TAB_ORDER = { "welcome", "atlas", "craft", "trade", "groups", "layer", "recruit", "week", "settings", "lead" }
-- Short strip labels (id keys stay stable for slash / saved defaultTab).
local TAB_LABELS = {
  welcome = "Home",
  atlas = "Atlas",
  craft = "Craft",
  trade = "Trade",
  groups = "Group",
  layer = "Layer",
  recruit = "Recruit",
  week = "Ranks",
  settings = "Prefs",
  lead = "Lead",
}
local TAB_HINTS = {
  welcome = "Desk and checklist",
  atlas = "Roster, alts, specialty",
  craft = "Enchant / craft requests",
  trade = "BoEs and mats",
  groups = "LFM / LFG listings",
  layer = "Guild layer swap",
  recruit = "Zone recruit pastes",
  week = "Contribution and rank path",
  settings = "Options and Discord",
  lead = "Officer tools",
}
-- Left inset inside the scroll child (ScrollFrame templates clip the first ~16px)
local CONTENT_X = 20

local GOLD = { 0.95, 0.78, 0.20 }
local CREAM = { 0.94, 0.91, 0.86 }
local MUTED = { 0.70, 0.66, 0.58 } -- brighter for Forever readability
local GOOD = { 0.50, 0.86, 0.58 }
local WARN = { 0.98, 0.74, 0.28 }
local BAD = { 0.92, 0.42, 0.38 }
local INK = { 0.03, 0.03, 0.03 }

local frame, scroll, scrollChild, tabButtons, activeTab, picker, pickerCatcher
local textPool, rowPool, editBoxes, chrome, picks = {}, {}, {}, {}, {}
local filters = {
  craft = "open",
  trade = "open",
  craftQuery = "",
  tradeQuery = "",
  craftSort = "newest",
  tradeSort = "newest",
  atlasQuery = "",
  atlasTag = "all",
  atlasOnline = "all",
  groupsKind = "all",
  groupsMode = "all",
  recruitQuery = "",
  tenureQuery = "",
  tenurePage = 1,
  weekPage = 1,
  atlasPage = 1,
}
local itemLinkTarget -- edit box waiting for shift-click item
local toastFrame
local searchRefreshPending = false

local function scheduleSearchRefresh()
  if searchRefreshPending then
    return
  end
  searchRefreshPending = true
  TP.After(0.3, function()
    searchRefreshPending = false
    if TP.UI then
      TP.UI.Refresh()
    end
  end)
end

local function assignAction(slots, label, handler)
  if not label or not handler then
    return
  end
  if not slots.label then
    slots.label, slots.handler = label, handler
  elseif not slots.label2 then
    slots.label2, slots.handler2 = label, handler
  elseif not slots.label3 then
    slots.label3, slots.handler3 = label, handler
  end
end

local WEIGHT_LABELS = {
  craftFulfilled = "Craft done",
  tradeFreeCompleted = "Free trade",
  tradePricedCompleted = "Priced trade",
}

local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    TP.Print("|cffff6666UI:|r " .. tostring(err))
  end
  return ok
end

local function paint(f, a, ba, edge)
  if not f.SetBackdrop then
    Mixin(f, BackdropTemplateMixin)
  end
  -- WHITE8X8 as edgeFile draws a thick off-center gold slab on Forever.
  -- Real tooltip border keeps the window flush and centered.
  local es = tonumber(edge) or 14
  if es < 8 then
    es = 14
  end
  f:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = es,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  f:SetBackdropColor(INK[1], INK[2], INK[3], a or 0.97)
  f:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], ba or 0.5)
end

local function paintSoft(f, a)
  if not f.SetBackdrop then
    Mixin(f, BackdropTemplateMixin)
  end
  -- Cards: bg only + hairline textures (no edgeFile slab).
  f:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
  })
  f:SetBackdropColor(0.09, 0.085, 0.07, a or 0.95)
  if not f._hair then
    f._hair = {}
    for i = 1, 4 do
      local t = f:CreateTexture(nil, "BORDER")
      t:SetTexture("Interface\\Buttons\\WHITE8X8")
      t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.38)
      f._hair[i] = t
    end
    f._hair[1]:SetPoint("TOPLEFT", 0, 0)
    f._hair[1]:SetPoint("TOPRIGHT", 0, 0)
    f._hair[1]:SetHeight(1)
    f._hair[2]:SetPoint("BOTTOMLEFT", 0, 0)
    f._hair[2]:SetPoint("BOTTOMRIGHT", 0, 0)
    f._hair[2]:SetHeight(1)
    f._hair[3]:SetPoint("TOPLEFT", 0, 0)
    f._hair[3]:SetPoint("BOTTOMLEFT", 0, 0)
    f._hair[3]:SetWidth(1)
    f._hair[4]:SetPoint("TOPRIGHT", 0, 0)
    f._hair[4]:SetPoint("BOTTOMRIGHT", 0, 0)
    f._hair[4]:SetWidth(1)
  end
end

local function hideWidget(w)
  -- Forever/WoW frames are userdata; also accept tables with Hide.
  -- Never index numbers/strings — chrome stores counters like _secRuleI.
  local t = type(w)
  if t ~= "userdata" and t ~= "table" then
    return
  end
  if w.Hide then
    w:Hide()
  end
end

local function hideAll(pool)
  for _, w in pairs(pool) do
    hideWidget(w)
  end
end

-- Forever: use UIPanelButtonTemplate for reliable clicks.
-- Custom BackdropTemplate buttons often fail hit-testing on Interface 16001.
local function makeBtn(parent)
  local b
  local ok = pcall(function()
    b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  end)
  if not ok or not b then
    b = CreateFrame("Button", nil, parent)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("CENTER")
    b:SetFontString(fs)
  end
  b:EnableMouse(true)
  if b.RegisterForClicks then
    b:RegisterForClicks("AnyUp")
  end
  local parentLevel = parent and parent.GetFrameLevel and parent:GetFrameLevel() or 1
  b:SetFrameLevel(parentLevel + 30)
  if b.GetFontString then
    local fs = b:GetFontString()
    if fs then
      fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    end
  end
  b._pact = true
  return b
end

local function styleBtn(b)
  -- Kept for call sites; Forever-safe buttons don't need backdrop re-skin.
  if not b then
    return
  end
  b:EnableMouse(true)
  if b.RegisterForClicks then
    b:RegisterForClicks("AnyUp")
  end
  local parent = b:GetParent()
  if parent and parent.GetFrameLevel then
    b:SetFrameLevel(parent:GetFrameLevel() + 30)
  end
end

local function fitBtnWidth(label)
  local plain = tostring(label or "")
    :gsub("|c%x%x%x%x%x%x%x%x", "")
    :gsub("|r", "")
    :gsub("|T.-|t", "")
  local n = #plain
  -- Forever UIPanel buttons clip hard - pad generously (was 7px/char + max 130)
  return math.max(54, math.min(160, 24 + n * 8))
end

local function fitTabWidth(label)
  local plain = tostring(label or "")
    :gsub("|c%x%x%x%x%x%x%x%x", "")
    :gsub("|r", "")
  local n = #plain
  -- Slightly tighter so Home..Prefs fit beside Discord without clipping
  return math.max(46, math.min(90, 14 + n * 6.5))
end

local function armBtn(btn, label, handler)
  if label and handler then
    styleBtn(btn)
    btn:SetText(label)
    btn:SetWidth(fitBtnWidth(label))
    btn:SetHeight(22)
    btn:SetScript("OnClick", handler)
    btn:EnableMouse(true)
    btn:Show()
  else
    btn:SetScript("OnClick", nil)
    btn:Hide()
  end
end

local function getText(i, template)
  if not textPool[i] then
    textPool[i] = scrollChild:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
    textPool[i]:SetJustifyH("LEFT")
    textPool[i]:SetWordWrap(true)
  end
  return textPool[i]
end

local function getRow(i)
  if not rowPool[i] then
    local row = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    paintSoft(row, 0.96)
    row.accent = row:CreateTexture(nil, "ARTWORK")
    row.accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.accent:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.95)
    row.accent:SetWidth(4)
    row.accent:SetPoint("TOPLEFT", 1, -1)
    row.accent:SetPoint("BOTTOMLEFT", 1, 1)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28)
    row.icon:SetPoint("TOPLEFT", 12, -10)
    row.icon:Hide()

    row.badgeBg = CreateFrame("Frame", nil, row, "BackdropTemplate")
    if not row.badgeBg.SetBackdrop then
      Mixin(row.badgeBg, BackdropTemplateMixin)
    end
    row.badgeBg:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 10,
      insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    row.badgeBg:SetBackdropColor(0.14, 0.13, 0.10, 1)
    row.badgeBg:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.55)
    row.badgeBg:SetHeight(18)
    row.badgeBg:SetPoint("TOPRIGHT", -8, -8)
    row.badge = row.badgeBg:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.badge:SetPoint("CENTER")

    row.title = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.title:SetPoint("TOPLEFT", 14, -8)
    row.title:SetPoint("RIGHT", row.badgeBg, "LEFT", -8, 0)
    row.title:SetJustifyH("LEFT")
    row.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    row.body = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.body:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -5)
    row.body:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    row.body:SetJustifyH("LEFT")
    row.body:SetWordWrap(true)
    row.body:SetTextColor(CREAM[1], CREAM[2], CREAM[3])

    row.barBg = row:CreateTexture(nil, "ARTWORK")
    row.barBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.barBg:SetVertexColor(0.15, 0.15, 0.15, 1)
    row.barBg:SetHeight(4)
    row.barBg:SetPoint("TOPLEFT", row.body, "BOTTOMLEFT", 0, -6)
    row.barBg:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    row.barBg:Hide()
    row.barFill = row:CreateTexture(nil, "OVERLAY")
    row.barFill:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.barFill:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.9)
    row.barFill:SetHeight(4)
    row.barFill:SetPoint("TOPLEFT", row.barBg, "TOPLEFT")
    row.barFill:SetPoint("BOTTOMLEFT", row.barBg, "BOTTOMLEFT")
    row.barFill:Hide()

    row.meta = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    row.meta:SetPoint("BOTTOMLEFT", 12, 8)
    row.meta:SetTextColor(MUTED[1], MUTED[2], MUTED[3])

    row.btn = makeBtn(row)
    row.btn:SetSize(78, 22)
    row.btn:SetPoint("BOTTOMRIGHT", -10, 7)
    row.btn2 = makeBtn(row)
    row.btn2:SetSize(78, 22)
    row.btn2:SetPoint("RIGHT", row.btn, "LEFT", -6, 0)
    row.btn2:Hide()
    row.btn3 = makeBtn(row)
    row.btn3:SetSize(78, 22)
    row.btn3:SetPoint("RIGHT", row.btn2, "LEFT", -6, 0)
    row.btn3:Hide()

    -- Hover tooltips only - do not steal clicks from child buttons (Forever)
    row:EnableMouse(true)
    if row.SetMouseClickEnabled then
      row:SetMouseClickEnabled(false)
    end
    row:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:ClearLines()
      local linked = false
      if self.tipItem and self.tipItem:find("|Hitem:", 1, true) then
        local hyper = self.tipItem:match("|H(item:[^|]+)|h")
        if hyper then
          linked = pcall(GameTooltip.SetHyperlink, GameTooltip, hyper)
        end
      end
      if not linked then
        if self.tipTitle then
          GameTooltip:AddLine(self.tipTitle, GOLD[1], GOLD[2], GOLD[3])
        end
        if self.tipBody then
          GameTooltip:AddLine(self.tipBody, CREAM[1], CREAM[2], CREAM[3], true)
        end
      end
      GameTooltip:Show()
      self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.95)
      if self.accent then
        self.accent:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
      end
    end)
    row:SetScript("OnLeave", function(self)
      GameTooltip:Hide()
      self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.38)
      local ac = self._accentColor or GOLD
      if self.accent then
        self.accent:SetVertexColor(ac[1], ac[2], ac[3], 0.95)
      end
    end)

    rowPool[i] = row
  end
  return rowPool[i]
end

local function getEdit(name, width)
  if not editBoxes[name] then
    local wrap = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    paint(wrap, 0.98, 0.35, 1)
    wrap:SetBackdropColor(0.05, 0.05, 0.05, 1)
    wrap:SetHeight(26)
    wrap:SetWidth(width or 200)
    local eb = CreateFrame("EditBox", "PactboardEdit_" .. name, wrap)
    eb:SetAutoFocus(false)
    eb:SetFontObject("GameFontHighlight")
    eb:SetTextInsets(8, 8, 0, 0)
    eb:SetPoint("TOPLEFT", 2, -2)
    eb:SetPoint("BOTTOMRIGHT", -2, 2)
    eb:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
    eb:SetScript("OnEscapePressed", function(self)
      self:ClearFocus()
      if itemLinkTarget == self then
        itemLinkTarget = nil
      end
    end)
    eb:SetScript("OnEditFocusGained", function(self)
      if name == "craftOther" or name == "tradeOther" then
        itemLinkTarget = self
      end
    end)
    eb:SetScript("OnEditFocusLost", function(self)
      if itemLinkTarget == self then
        itemLinkTarget = nil
      end
    end)
    wrap.edit = eb
    editBoxes[name] = wrap
  end
  editBoxes[name]:SetWidth(width or 200)
  return editBoxes[name]
end

local setPick

function TP.UI.TryInsertItemLink(text)
  if not text or text == "" then
    return false
  end
  if not frame or not frame:IsShown() then
    return false
  end
  if itemLinkTarget and itemLinkTarget:IsVisible() then
    itemLinkTarget:SetText(text)
    itemLinkTarget:SetFocus()
    if itemLinkTarget:GetName() and itemLinkTarget:GetName():find("craftOther", 1, true) then
      setPick("craftItem", "__other__", "Other...")
    elseif itemLinkTarget:GetName() and itemLinkTarget:GetName():find("tradeOther", 1, true) then
      setPick("tradeItem", "__other__", "Other...")
    end
    TP.Print("Item link inserted. Hit Request / List when ready.")
    return true
  end
  -- Auto-open Other field on craft/trade tabs
  if activeTab == "craft" or activeTab == "trade" then
    local key = activeTab == "craft" and "craftOther" or "tradeOther"
    local pickKey = activeTab == "craft" and "craftItem" or "tradeItem"
    setPick(pickKey, "__other__", "Other...")
    local other = getEdit(key, activeTab == "craft" and 220 or 180)
    other:Show()
    other.edit:SetText(text)
    other.edit:SetFocus()
    itemLinkTarget = other.edit
    TP.Print("Item link caught - review and post.")
    return true
  end
  return false
end

local closePicker

local function ensurePicker()
  if picker then
    return picker
  end

  -- Full-screen Button catcher - Forever needs a Button (not Frame) for reliable clicks
  pickerCatcher = CreateFrame("Button", "PactboardPickerCatcher", UIParent)
  pickerCatcher:SetAllPoints(UIParent)
  pickerCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
  pickerCatcher:SetFrameLevel(90)
  pickerCatcher:EnableMouse(true)
  pickerCatcher:RegisterForClicks("AnyUp", "AnyDown")
  pickerCatcher:Hide()
  local function catcherClose()
    closePicker()
  end
  pickerCatcher:SetScript("OnClick", catcherClose)
  pickerCatcher:SetScript("OnMouseDown", catcherClose)
  pickerCatcher:SetScript("OnMouseUp", catcherClose)

  local parentFrame = frame or UIParent
  picker = CreateFrame("Frame", "PactboardPicker", parentFrame, "BackdropTemplate")
  paint(picker, 0.98, 0.8, 1)
  picker:SetBackdropColor(0.05, 0.05, 0.05, 0.99)
  picker:SetFrameStrata("FULLSCREEN_DIALOG")
  picker:SetFrameLevel(100)
  picker:SetSize(240, 280)
  picker:Hide()
  picker:EnableMouse(true)
  picker:EnableKeyboard(true)
  picker:SetScript("OnKeyDown", function(_, key)
    if key == "ESCAPE" then
      closePicker()
    end
  end)
  if picker.SetPropagateKeyboardInput then
    picker:SetPropagateKeyboardInput(false)
  end

  picker.title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  picker.title:SetPoint("TOPLEFT", 10, -8)
  picker.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

  picker.searchWrap = CreateFrame("Frame", nil, picker, "BackdropTemplate")
  paint(picker.searchWrap, 0.98, 0.4, 1)
  picker.searchWrap:SetBackdropColor(0.08, 0.08, 0.08, 1)
  picker.searchWrap:SetHeight(24)
  picker.searchWrap:SetPoint("TOPLEFT", 8, -28)
  picker.searchWrap:SetPoint("TOPRIGHT", -8, -28)
  picker.search = CreateFrame("EditBox", nil, picker.searchWrap)
  picker.search:SetAutoFocus(false)
  picker.search:SetFontObject("GameFontHighlightSmall")
  picker.search:SetTextInsets(8, 8, 0, 0)
  picker.search:SetAllPoints()
  picker.search:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
  picker.search:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
    closePicker()
  end)
  picker.search:SetScript("OnTextChanged", function(self, user)
    if user and picker.rebuild then
      picker.page = 1
      picker.rebuild()
    end
  end)

  -- Plain frame list (no nested ScrollFrame) - clicks are reliable on Forever
  picker.child = CreateFrame("Frame", nil, picker)
  picker.child:SetPoint("TOPLEFT", 8, -58)
  picker.child:SetPoint("BOTTOMRIGHT", -8, 8)
  picker.buttons = {}
  picker:SetScript("OnHide", function()
    picker.onSelect = nil
    picker.options = nil
    if pickerCatcher then
      pickerCatcher:Hide()
    end
  end)
  return picker
end

closePicker = function()
  if picker then
    picker:Hide()
  end
  if pickerCatcher then
    pickerCatcher:Hide()
    pickerCatcher:EnableMouse(false)
  end
end

local function openPicker(anchor, title, options, onSelect)
  local p = ensurePicker()
  -- Keep picker on UIParent so it sits above the catcher reliably on Forever
  if p:GetParent() ~= UIParent then
    p:SetParent(UIParent)
  end
  p.title:SetText(title or "Pick")
  p.onSelect = onSelect
  p.options = options or {}
  p.search:SetText("")
  p.search:ClearFocus()
  p.page = 1

  function p.rebuild()
    local q = (p.search:GetText() or ""):lower()
    for _, b in ipairs(p.buttons) do
      b:Hide()
    end
    local yOff = -2
    local shown = 0
    local maxShow = 10
    local matched = {}
    for _, opt in ipairs(p.options) do
      local label = tostring(opt.label or "")
      -- strip color codes for search / button text stability
      local plain = label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if q == "" or plain:lower():find(q, 1, true) then
        table.insert(matched, { value = opt.value, label = label, plain = plain })
      end
    end
    p.page = math.max(1, tonumber(p.page) or 1)
    local pageCount = math.max(1, math.ceil(#matched / maxShow))
    if p.page > pageCount then
      p.page = pageCount
    end
    local startIdx = (p.page - 1) * maxShow + 1
    local endIdx = math.min(#matched, p.page * maxShow)
    for i = startIdx, endIdx do
      local opt = matched[i]
      shown = shown + 1
      local b = p.buttons[shown]
      if not b then
        b = makeBtn(p.child)
        b:SetSize(220, 22)
        p.buttons[shown] = b
      end
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", p.child, "TOPLEFT", 2, yOff)
      b:SetText(opt.plain:sub(1, 40))
      b:EnableMouse(true)
      if b.RegisterForClicks then
        b:RegisterForClicks("AnyUp")
      end
      local value = opt.value
      local lab = opt.label
      b:SetScript("OnClick", function()
        local cb = p.onSelect
        closePicker()
        if cb then
          cb(value, lab)
        end
      end)
      b:Show()
      yOff = yOff - 24
    end
    if pageCount > 1 then
      shown = shown + 1
      local prevB = p.buttons[shown]
      if not prevB then
        prevB = makeBtn(p.child)
        prevB:SetSize(100, 22)
        p.buttons[shown] = prevB
      end
      prevB:ClearAllPoints()
      prevB:SetPoint("TOPLEFT", p.child, "TOPLEFT", 2, yOff)
      prevB:SetWidth(100)
      prevB:SetText(p.page > 1 and "Prev page" or ("Pg " .. p.page))
      prevB:EnableMouse(true)
      prevB:SetScript("OnClick", function()
        if p.page > 1 then
          p.page = p.page - 1
          p.rebuild()
        end
      end)
      prevB:Show()

      shown = shown + 1
      local nextB = p.buttons[shown]
      if not nextB then
        nextB = makeBtn(p.child)
        nextB:SetSize(110, 22)
        p.buttons[shown] = nextB
      end
      nextB:ClearAllPoints()
      nextB:SetPoint("LEFT", prevB, "RIGHT", 6, 0)
      nextB:SetWidth(110)
      nextB:SetText(
        p.page < pageCount and ("Next " .. p.page .. "/" .. pageCount) or (p.page .. "/" .. pageCount)
      )
      nextB:EnableMouse(true)
      nextB:SetScript("OnClick", function()
        if p.page < pageCount then
          p.page = p.page + 1
          p.rebuild()
        end
      end)
      nextB:Show()
      yOff = yOff - 24
    end
    if shown == 0 then
      local b = p.buttons[1]
      if not b then
        b = makeBtn(p.child)
        b:SetSize(220, 22)
        p.buttons[1] = b
      end
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", p.child, "TOPLEFT", 2, -2)
      b:SetText("No matches")
      b:SetScript("OnClick", function() end)
      b:Show()
      yOff = -26
      shown = 1
    end
    p:SetHeight(math.min(380, 70 + shown * 24))
    p:SetWidth(240)
  end

  p.rebuild()
  p:ClearAllPoints()
  -- Flip upward when the anchor is near the bottom of the screen
  local flipUp = false
  if anchor and anchor.GetBottom then
    local bottom = anchor:GetBottom()
    if bottom and bottom < 220 then
      flipUp = true
    end
  end
  if flipUp then
    p:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4)
  else
    p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  end
  p:SetFrameStrata("FULLSCREEN_DIALOG")
  p:SetFrameLevel(100)
  if pickerCatcher then
    pickerCatcher:EnableMouse(true)
    pickerCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
    pickerCatcher:SetFrameLevel(90)
    pickerCatcher:Show()
    if pickerCatcher.Raise then
      pcall(function()
        pickerCatcher:Raise()
      end)
    end
  end
  p:Show()
  if p.Raise then
    pcall(function()
      p:Raise()
    end)
  end
  if #p.options > 8 then
    p.search:SetFocus()
  end
end

function TP.UI.OpenPicker(anchor, title, options, onSelect)
  openPicker(anchor or frame, title, options, onSelect)
end

local function getPick(key, width, placeholder)
  if not picks[key] then
    local b = makeBtn(scrollChild)
    b:SetHeight(26)
    b.value = nil
    b.label = placeholder or "Choose..."
    picks[key] = b
  end
  local b = picks[key]
  styleBtn(b)
  b:EnableMouse(true)
  b:SetWidth(width or 180)
  b:SetHeight(26)
  b:SetText(b.display or b.label or "Choose...")
  if scrollChild and scrollChild.GetFrameLevel then
    b:SetFrameLevel(scrollChild:GetFrameLevel() + 25)
  end
  return b
end

setPick = function(key, value, display)
  local b = picks[key]
  if not b then
    return
  end
  b.value = value
  b.display = display or value
  b:SetText(b.display)
end

local function hideEdits()
  for _, w in pairs(editBoxes) do
    hideWidget(w)
  end
end

local CHROME_META = {
  _y = true,
  _ti = true,
  _ri = true,
  _secRuleI = true,
  _secRules = true,
}

local function hideChrome()
  -- IMPORTANT: WoW frames are userdata, not tables - never gate on type()=="table"
  -- or leftover buttons/labels from other tabs bleed through (Lead text on Welcome).
  -- Skip layout counters / section-rule pools stored on chrome.
  for k, b in pairs(chrome) do
    if not CHROME_META[k] then
      hideWidget(b)
    end
  end
  for _, b in pairs(picks) do
    hideWidget(b)
  end
  closePicker()
end

local function btn(key, label, w, fixed)
  if not chrome[key] then
    chrome[key] = makeBtn(scrollChild)
  end
  styleBtn(chrome[key])
  chrome[key]:EnableMouse(true)
  local width = w or fitBtnWidth(label)
  if not fixed and w and label and w < fitBtnWidth(label) then
    width = fitBtnWidth(label)
  end
  if fixed and w then
    width = w
  end
  chrome[key]:SetSize(width, 24)
  chrome[key]:SetText(label)
  if scrollChild and scrollChild.GetFrameLevel then
    chrome[key]:SetFrameLevel(scrollChild:GetFrameLevel() + 25)
  end
  return chrome[key]
end

local function reset()
  hideAll(textPool)
  hideAll(rowPool)
  hideEdits()
  hideChrome()
  if chrome._secRules then
    for _, tex in pairs(chrome._secRules) do
      if tex and tex.Hide then
        tex:Hide()
      end
    end
  end
  chrome._y = -4
  chrome._ti = 0
  chrome._ri = 0
  chrome._secRuleI = 0
end

local function y()
  return chrome._y or -4
end

local function bump(dy)
  chrome._y = y() - dy
end

local function addText(text, template, color, width)
  chrome._ti = (chrome._ti or 0) + 1
  local fs = getText(chrome._ti, template)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  fs:SetWidth(width or 540)
  fs:SetText(text or "")
  color = color or CREAM
  fs:SetTextColor(color[1], color[2], color[3])
  fs:Show()
  bump(fs:GetStringHeight() + 6)
  return fs
end

local function addRule()
  chrome._ti = (chrome._ti or 0) + 1
  local key = "_rule" .. tostring(chrome._ti)
  if not chrome[key] then
    chrome[key] = scrollChild:CreateTexture(nil, "ARTWORK")
    chrome[key]:SetTexture("Interface\\Buttons\\WHITE8X8")
    chrome[key]:SetHeight(1)
  end
  local tex = chrome[key]
  tex:ClearAllPoints()
  tex:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  tex:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -12, y())
  tex:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.22)
  tex:Show()
  bump(10)
end

--- Page title + one-line purpose + rule (shared tab intro).
local function addPageHeader(title, subtitle)
  addText(title, "GameFontNormalLarge", GOLD)
  if subtitle and subtitle ~= "" then
    addText(subtitle, "GameFontHighlight", CREAM)
  end
  addRule()
end

--- Section title with consistent top spacing (cleaner hierarchy than bare addText).
local function addSection(title)
  bump(14)
  addText(title, "GameFontNormal", GOLD)
  chrome._secRules = chrome._secRules or {}
  local idx = (chrome._secRuleI or 0) + 1
  chrome._secRuleI = idx
  local tex = chrome._secRules[idx]
  if not tex then
    tex = scrollChild:CreateTexture(nil, "ARTWORK")
    chrome._secRules[idx] = tex
  end
  tex:ClearAllPoints()
  tex:SetTexture("Interface\\Buttons\\WHITE8X8")
  tex:SetHeight(1)
  tex:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y() + 2)
  tex:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -16, y() + 2)
  tex:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.42)
  tex:Show()
  bump(10)
end

--- Place a horizontal row of chrome buttons; returns the last button.
local function addButtonRow(specs)
  local rowY = y()
  local prev = nil
  local first = nil
  for i, spec in ipairs(specs) do
    local b = btn(spec.key, spec.label, spec.w or 100)
    b:ClearAllPoints()
    if prev then
      b:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    else
      b:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, rowY)
      first = b
    end
    b:SetScript("OnClick", spec.onClick)
    b:Show()
    prev = b
  end
  bump(30)
  return first, prev
end

--- Prev / page label / Next for long member lists.
local function addPager(keyPrefix, page, pageCount, onPage)
  if pageCount <= 1 then
    return
  end
  page = math.max(1, math.min(pageCount, tonumber(page) or 1))
  addButtonRow({
    {
      key = keyPrefix .. "Prev",
      label = "Prev",
      w = 64,
      onClick = function()
        if page > 1 and onPage then
          onPage(page - 1)
        end
      end,
    },
    {
      key = keyPrefix .. "Label",
      label = string.format("Page %d/%d", page, pageCount),
      w = 110,
      onClick = function() end,
    },
    {
      key = keyPrefix .. "Next",
      label = "Next",
      w = 64,
      onClick = function()
        if page < pageCount and onPage then
          onPage(page + 1)
        end
      end,
    },
  })
end

local function addCard(opts)
  chrome._ri = (chrome._ri or 0) + 1
  local row = getRow(chrome._ri)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X - 2, y())
  row:SetPoint("RIGHT", scrollChild, "RIGHT", -6, 0)
  row.title:SetText(opts.title or "")
  row.body:SetText(opts.body or "")
  row.meta:SetText(opts.meta or "")
  row.tipTitle = opts.tipTitle
  row.tipBody = opts.tipBody
  row.tipItem = opts.tipItem
  if opts.icon then
    row.icon:SetTexture(opts.icon)
    row.icon:Show()
    row.title:ClearAllPoints()
    row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 2)
    row.title:SetPoint("RIGHT", row.badgeBg, "LEFT", -8, 0)
    row.body:ClearAllPoints()
    row.body:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.body:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    row.meta:ClearAllPoints()
    row.meta:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
  else
    row.icon:Hide()
    row.title:ClearAllPoints()
    row.title:SetPoint("TOPLEFT", 12, -8)
    row.title:SetPoint("RIGHT", row.badgeBg, "LEFT", -8, 0)
    row.body:ClearAllPoints()
    row.body:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.body:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    row.meta:ClearAllPoints()
    row.meta:SetPoint("BOTTOMLEFT", 12, 8)
  end
  if opts.badge and opts.badge ~= "" then
    row.badge:SetText(" " .. opts.badge .. " ")
    local bc = opts.badgeColor or GOOD
    row.badge:SetTextColor(bc[1], bc[2], bc[3])
    row.badgeBg:SetBackdropColor(bc[1] * 0.22, bc[2] * 0.22, bc[3] * 0.18, 1)
    row.badgeBg:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.55)
    row.badgeBg:SetWidth(math.max(52, row.badge:GetStringWidth() + 14))
    row.badgeBg:Show()
    -- Accent follows status so urgency reads at a glance
    row.accent:SetVertexColor(bc[1], bc[2], bc[3], 0.95)
    row._accentColor = bc
  else
    row.badgeBg:Hide()
    row.accent:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.95)
    row._accentColor = GOLD
  end
  row:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.38)

  local barH = 0
  if opts.pct ~= nil then
    local pct = math.max(0, math.min(1, tonumber(opts.pct) or 0))
    row.barBg:Show()
    row.barFill:Show()
    row.barBg:ClearAllPoints()
    row.barBg:SetPoint("TOPLEFT", row.body, "BOTTOMLEFT", 0, -6)
    row.barBg:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    -- width set after layout
    row.barFill:ClearAllPoints()
    row.barFill:SetPoint("TOPLEFT", row.barBg, "TOPLEFT")
    row.barFill:SetPoint("BOTTOMLEFT", row.barBg, "BOTTOMLEFT")
    row._pct = pct
    barH = 10
  else
    row.barBg:Hide()
    row.barFill:Hide()
    row._pct = nil
  end

  local compact = TP.Settings and TP.Settings.Get("compactCards")
  local pad = compact and 16 or 22
  local hasBtn = (opts.btn and opts.onClick) and true or false
  local btnPad = hasBtn and 28 or 0
  local h = 18 + row.title:GetStringHeight() + 6 + math.max(row.body:GetStringHeight(), 8) + barH + pad + btnPad
  if opts.meta and opts.meta ~= "" then
    h = h + 14
  end
  row:SetHeight(h)
  if opts.pct ~= nil then
    row:SetScript("OnSizeChanged", function(self)
      if self._pct and self.barBg:IsShown() then
        local w = self.barBg:GetWidth()
        if w and w > 0 then
          self.barFill:SetWidth(math.max(1, w * self._pct))
        end
      end
    end)
  end

  armBtn(row.btn, opts.btn, opts.onClick)
  armBtn(row.btn2, opts.btn2, opts.onClick2)
  armBtn(row.btn3, opts.btn3, opts.onClick3)
  row:Show()
  bump(h + 7)
end

--- Consistent empty / quiet board card (must stay below addCard — Lua locals).
local function addEmpty(title, body, opts)
  opts = opts or {}
  addCard({
    title = title,
    body = body,
    badge = opts.badge or "EMPTY",
    badgeColor = opts.badgeColor or MUTED,
    btn = opts.btn,
    onClick = opts.onClick,
    btn2 = opts.btn2,
    onClick2 = opts.onClick2,
  })
end

-- Preserve scroll across roster/comm refreshes; only reset on tab change.
local savedScroll = 0
local pendingScrollReset = false

local function finish()
  scrollChild:SetHeight(math.max(500, -y() + 28))
  if not scroll then
    return
  end
  if pendingScrollReset then
    scroll:SetVerticalScroll(0)
    savedScroll = 0
    pendingScrollReset = false
    return
  end
  local viewH = scroll:GetHeight() or 0
  local contentH = scrollChild:GetHeight() or 0
  local maxScroll = math.max(0, contentH - viewH)
  local want = math.max(0, math.min(savedScroll or 0, maxScroll))
  scroll:SetVerticalScroll(want)
end

local function profile()
  return (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
end

local function craftOptions()
  local p = profile()
  local seen = {}
  local opts = {}
  local function add(label)
    if label and label ~= "" and not seen[label] then
      seen[label] = true
      table.insert(opts, { label = label, value = label })
    end
  end
  for _, c in ipairs(TP.Craft.List() or {}) do
    add(c.item)
  end
  for _, name in ipairs(p.commonCrafts or {}) do
    add(name)
  end
  if #opts == 0 then
    add("Crusader")
  end
  table.insert(opts, { label = "Other...", value = "__other__" })
  return opts
end

local function tradeItemOptions()
  local p = profile()
  local seen = {}
  local opts = {}
  local function add(label)
    if label and label ~= "" and not seen[label] then
      seen[label] = true
      table.insert(opts, { label = label, value = label })
    end
  end
  for _, t in ipairs(TP.Trade.List() or {}) do
    add(t.item)
  end
  for _, name in ipairs(p.commonTrades or {}) do
    add(name)
  end
  table.insert(opts, { label = "Other...", value = "__other__" })
  return opts
end

local function priceOptions()
  local p = profile()
  local opts = {}
  for _, price in ipairs(p.tradePrices or { "Free to guild", "Negotiate" }) do
    table.insert(opts, { label = price, value = price })
  end
  return opts
end

local function rosterOptions(excludeSelf)
  local opts = {}
  local meMain = TP.PersonKeyForPlayer(TP.PlayerKey())
  local verified = {}
  local mine = TP.Atlas.Get(meMain)
  if mine and mine.verified then
    for altKey, ok in pairs(mine.verified) do
      if ok then
        verified[altKey] = true
      end
    end
  end
  for _, m in ipairs(TP.Roster.Members({ excludeSelf = excludeSelf })) do
    local bits = {}
    if m.online then
      table.insert(bits, "on")
    end
    if verified[m.key] then
      table.insert(bits, "linked")
    end
    local name = m.short
    if TP.Util and m.class then
      name = TP.Util.ColoredName(m.key, m.class)
      -- strip color for plain suffix readability in button text still shows color codes in WoW
    end
    local suffix = #bits > 0 and (" (" .. table.concat(bits, ", ") .. ")") or ""
    table.insert(opts, { label = name .. suffix, value = m.key })
  end
  if #opts == 0 then
    table.insert(opts, { label = "(roster empty)", value = "" })
  end
  return opts
end

local function boardGlance()
  local openC, openT, staleN, pinnedN = 0, 0, 0, 0
  local myOpen, myClaimed, myTrades = 0, 0, 0
  local me = TP.PlayerKey()
  for _, c in ipairs((TP.Craft and TP.Craft.List and TP.Craft.List()) or {}) do
    if c.status == "open" then
      openC = openC + 1
      if c.requester == me then
        myOpen = myOpen + 1
      end
    end
    if c.status == "claimed" and (c.requester == me or c.crafter == me) then
      myClaimed = myClaimed + 1
    end
    if c.pinned then
      pinnedN = pinnedN + 1
    end
    if TP.Util and TP.Util.IsStale(c.created, c.status) then
      staleN = staleN + 1
    end
  end
  for _, t in ipairs((TP.Trade and TP.Trade.List and TP.Trade.List()) or {}) do
    if t.status == "open" then
      openT = openT + 1
      if t.seller == me then
        myTrades = myTrades + 1
      end
    end
    if t.status == "claimed" and (t.seller == me or t.buyer == me) then
      myClaimed = myClaimed + 1
    end
    if t.pinned then
      pinnedN = pinnedN + 1
    end
    if TP.Util and TP.Util.IsStale(t.created, t.status) then
      staleN = staleN + 1
    end
  end
  return {
    openC = openC,
    openT = openT,
    staleN = staleN,
    pinnedN = pinnedN,
    myOpen = myOpen,
    myClaimed = myClaimed,
    myTrades = myTrades,
  }
end

local function layoutTabs()
  if not tabButtons or not frame then
    return
  end
  local x = 6
  for _, id in ipairs(TAB_ORDER) do
    local b = tabButtons[id]
    if b and b:IsShown() then
      local label = b:GetText() or TAB_LABELS[id] or id
      local tw = fitTabWidth(label)
      b:SetWidth(tw)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -56)
      x = x + tw + 2
    end
  end
end

local function refreshTabs()
  if not tabButtons then
    return
  end
  local g = boardGlance()
  for id, b in pairs(tabButtons) do
    local on = id == activeTab
    if id == "lead" and not (TP.CanManagePact and TP.CanManagePact()) then
      b:Hide()
    else
      b:Show()
    end
    -- Compact counts (parens clipped on Forever tab strip)
    local label = TAB_LABELS[id] or id
    if id == "craft" and g.openC > 0 then
      label = string.format("Craft %d", g.openC)
    elseif id == "trade" and g.openT > 0 then
      label = string.format("Trade %d", g.openT)
    elseif id == "groups" then
      local gn = TP.Groups and TP.Groups.OpenCount and TP.Groups.OpenCount() or 0
      if gn > 0 then
        label = string.format("Group %d", gn)
      end
    elseif id == "layer" then
      local ln = TP.Layer and TP.Layer.OpenCount and TP.Layer.OpenCount() or 0
      local mine = TP.Layer and TP.Layer.MyOpen and TP.Layer.MyOpen()
      if mine then
        label = "Layer *"
      elseif ln > 0 then
        label = string.format("Layer %d", ln)
      end
    elseif id == "atlas" then
      local pending = #(TP.Atlas and TP.Atlas.PendingForMe and TP.Atlas.PendingForMe() or {})
      local invN = TP.AltInvite and TP.AltInvite.OpenCount and TP.AltInvite.OpenCount() or 0
      local n = pending + invN
      if n > 0 then
        label = string.format("Atlas %d", n)
      end
    end
    b:SetText(label)
    local fs = b.GetFontString and b:GetFontString()
    if on then
      if fs then
        fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
      end
      if b.underline then
        b.underline:SetHeight(3)
        b.underline:Show()
      end
    else
      if fs then
        fs:SetTextColor(0.62, 0.58, 0.50)
      end
      if b.underline then
        b.underline:Hide()
      end
    end
  end
  layoutTabs()
end

local function paintHeader()
  local p = profile()
  frame.brand:SetText("Pactboard")
  frame.guild:SetText(p.guildName or "Mercenary Pact")
  frame.tagline:SetText(p.tagline or "Earn your keep.")
  frame.role:SetText(TP.Officers and TP.Officers.RoleLabel() or "")
  if frame.discordBtn then
    frame.discordBtn:SetText(p.discordLabel or "Discord")
  end
  if tabButtons and tabButtons.lead then
    if not (TP.CanManagePact and TP.CanManagePact()) then
      tabButtons.lead:Hide()
      if activeTab == "lead" then
        activeTab = "welcome"
      end
    end
  end
  refreshTabs()
end


local function addFilterRow(key, labels)
  -- Filter chips on one row - active = [Label] so it pops on Forever buttons
  local x = CONTENT_X
  local rowY = y()
  for _, item in ipairs(labels) do
    local id, label = item[1], item[2]
    local active = filters[key] == id
    local shown = active and ("[" .. label .. "]") or label
    local bw = math.max((#labels > 4) and 64 or 74, fitBtnWidth(shown))
    local b = btn("filt_" .. key .. "_" .. id, shown, bw)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", x, rowY)
    b:SetScript("OnClick", function()
      filters[key] = id
      TP.UI.Refresh()
    end)
    local fs = b.GetFontString and b:GetFontString()
    if fs then
      if active then
        fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
      else
        fs:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
      end
    end
    b:Show()
    x = x + bw + 5
  end
  bump(30)

  -- Search + sort on one row
  addText("Search board", "GameFontDisableSmall", MUTED)
  local qKey = key .. "Query"
  local search = getEdit("search_" .. key, 220)
  search:ClearAllPoints()
  search:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  search:Show()
  search.edit:SetText(filters[qKey] or "")
  if not search._pactSearch then
    search._pactSearch = true
    search.edit:SetScript("OnEnterPressed", function(self)
      filters[qKey] = self:GetText() or ""
      self:ClearFocus()
      TP.UI.Refresh()
    end)
    search.edit:SetScript("OnTextChanged", function(self, user)
      if user then
        filters[qKey] = self:GetText() or ""
        scheduleSearchRefresh()
      end
    end)
  end
  local go = btn("searchgo_" .. key, "Go", 50)
  go:ClearAllPoints()
  go:SetPoint("LEFT", search, "RIGHT", 6, 0)
  go:SetScript("OnClick", function()
    filters[qKey] = search.edit:GetText() or ""
    TP.UI.Refresh()
  end)
  go:Show()

  local sortKey = key .. "Sort"
  local sortPick = getPick(sortKey, 120, "Newest")
  local sortLabels = {
    newest = "Newest",
    mine = "Mine first",
    name = "A-Z",
    pinned = "Pinned first",
    free = "Free first",
  }
  local curSort = filters[sortKey] or "newest"
  setPick(sortKey, curSort, sortLabels[curSort] or "Newest")
  sortPick:ClearAllPoints()
  sortPick:SetPoint("LEFT", go, "RIGHT", 8, 0)
  sortPick:SetScript("OnClick", function(self)
    local opts = {
      { label = "Newest", value = "newest" },
      { label = "Pinned first", value = "pinned" },
      { label = "Mine first", value = "mine" },
      { label = "A-Z", value = "name" },
    }
    if key == "trade" then
      table.insert(opts, 3, { label = "Free first", value = "free" })
    end
    openPicker(self, "Sort", opts, function(value, label)
      filters[sortKey] = value
      setPick(sortKey, value, label)
      TP.UI.Refresh()
    end)
  end)
  sortPick:Show()
  bump(30)
end

local function samePlayer(a, b)
  if not a or not b or a == "" or b == "" then
    return false
  end
  if a == b then
    return true
  end
  local sa = (TP.ShortName and TP.ShortName(a) or tostring(a)):lower()
  local sb = (TP.ShortName and TP.ShortName(b) or tostring(b)):lower()
  return sa ~= "?" and sa == sb
end

local function involvesMe(kind, entry, me)
  if not me or not entry then
    return false
  end
  if kind == "craft" then
    return samePlayer(entry.requester, me) or samePlayer(entry.crafter, me)
  end
  return samePlayer(entry.seller, me) or samePlayer(entry.buyer, me)
end

local function sortedBoard(kind, list, me)
  local rows = {}
  for _, e in ipairs(list or {}) do
    table.insert(rows, e)
  end
  local mode = filters[kind .. "Sort"] or "newest"
  table.sort(rows, function(a, b)
    -- Pinned always float unless sorting A-Z only
    if mode ~= "name" then
      local ap, bp = a.pinned and 1 or 0, b.pinned and 1 or 0
      if ap ~= bp then
        return ap > bp
      end
      -- Your claimed work stays near the top so Claim doesn't "lose" the card
      local ac = (a.status == "claimed" and involvesMe(kind, a, me)) and 0 or 1
      local bc = (b.status == "claimed" and involvesMe(kind, b, me)) and 0 or 1
      if ac ~= bc then
        return ac < bc
      end
    end
    if mode == "mine" then
      local am = involvesMe(kind, a, me) and 0 or 1
      local bm = involvesMe(kind, b, me) and 0 or 1
      if am ~= bm then
        return am < bm
      end
    elseif mode == "free" and kind == "trade" then
      local function freeScore(e)
        local p = tostring(e.price or ""):lower()
        return (p == "" or p:find("free", 1, true)) and 0 or 1
      end
      local af, bf = freeScore(a), freeScore(b)
      if af ~= bf then
        return af < bf
      end
    elseif mode == "name" then
      local an = (TP.Util and TP.Util.PlainItemName(a.item) or a.item or ""):lower()
      local bn = (TP.Util and TP.Util.PlainItemName(b.item) or b.item or ""):lower()
      if an ~= bn then
        return an < bn
      end
    end
    return (a.created or 0) > (b.created or 0)
  end)
  return rows
end

local function passesFilter(kind, entry, me)
  local f = filters[kind] or "open"
  local ok = true
  if f == "all" then
    ok = entry.status ~= "done" or (entry.doneAt and (TP.Now() - entry.doneAt) < 86400)
  elseif f == "open" then
    -- Open board + your claimed items (claiming must not hide the card)
    if entry.status == "open" then
      ok = true
    elseif entry.status == "claimed" then
      ok = involvesMe(kind, entry, me)
    else
      ok = false
    end
  elseif f == "claimed" then
    ok = entry.status == "claimed" and involvesMe(kind, entry, me)
  elseif f == "mine" then
    ok = involvesMe(kind, entry, me) and entry.status ~= "done"
  elseif f == "active" then
    ok = entry.status == "open" or entry.status == "claimed"
  elseif f == "stale" then
    ok = TP.Util and TP.Util.IsStale(entry.created, entry.status)
  elseif f == "pinned" then
    ok = entry.pinned and true or false
  elseif f == "free" then
    local p = tostring(entry.price or ""):lower()
    ok = entry.status == "open" and (p == "" or p:find("free", 1, true) ~= nil)
  end
  if not ok then
    return false
  end
  local q = (filters[kind .. "Query"] or ""):lower()
  if q ~= "" then
    local hay = (tostring(entry.item or "") .. " " .. tostring(entry.note or "")):lower()
    if not hay:find(q, 1, true) then
      return false
    end
  end
  return true
end

--- After Claim: stay on the board tab with your claimed card visible.
function TP.UI.FocusBoard(kind, filter)
  kind = kind or "craft"
  filters[kind] = filter or "open"
  filters[kind .. "Sort"] = "mine"
  if TP.UI.ShowTab then
    TP.UI.ShowTab(kind)
  elseif TP.UI.Refresh then
    TP.UI.Refresh()
  end
end

local function renderWelcome()
  reset()
  local p = profile()
  local guild = p.guildName or "Mercenary Pact"
  addPageHeader(guild, "Guild desk - boards, alts, ranks, and Discord in one place.")

  local attnSnap = TP.Attention and TP.Attention.Snapshot and TP.Attention.Snapshot()
  if attnSnap and attnSnap.total and attnSnap.total > 0 then
    addCard({
      title = "Needs you (" .. attnSnap.total .. ")",
      body = table.concat(attnSnap.lines or {}, "\n"),
      badge = "ACT",
      badgeColor = WARN,
      btn = "Open",
      onClick = function()
        TP.UI.ShowTab(attnSnap.tab or "welcome")
      end,
      tipTitle = "Attention",
      tipBody = "Minimap badge counts the same items. Left-click minimap jumps here too.",
    })
  end

  if not IsInGuild or not IsInGuild() then
    addCard({
      title = "Not in a guild",
      body = "Join "
        .. guild
        .. " to sync Atlas, crafts, and trades with other Pactboard users.\nAsk in Discord: !pact invite YourName",
      badge = "!",
      badgeColor = WARN,
    })
  end

  local g = boardGlance()
  local pendingAlts = #(TP.Atlas.PendingForMe() or {})
  local openAltInv = TP.AltInvite and TP.AltInvite.OpenCount and TP.AltInvite.OpenCount() or 0
  local onlineLine = ""
  local on, total = 0, 0
  if TP.Roster and TP.Roster.OnlineCount then
    on, total = TP.Roster.OnlineCount()
    if total > 0 then
      onlineLine = string.format(" - %d/%d online", on, total)
    end
  end
  local me = TP.PlayerKey and TP.PlayerKey()
  local person = me and TP.PersonKeyForPlayer and TP.PersonKeyForPlayer(me) or me
  local weekPts = (TP.db and TP.db.week and TP.db.week.scores and person and TP.db.week.scores[person]) or 0
  local life = (TP.DB and TP.DB.GetContribution and person and TP.DB.GetContribution(person)) or 0
  local rankLine = ""
  if TP.Ranks and TP.Ranks.Progress and person then
    local prog = TP.Ranks.Progress(person)
    if prog and prog.current then
      rankLine = "Rank: " .. (prog.current.name or "?")
      if prog.next then
        rankLine = rankLine
          .. string.format(
            " -> %s (%dd / %d life)",
            prog.next.name or "?",
            prog.next.minDays or 0,
            prog.next.minLifetime or 0
          )
      end
    end
  end
  local deskBadge = (g.myClaimed > 0 and "ACTION")
    or (pendingAlts > 0 and "ALT")
    or (openAltInv > 0 and "INVITE")
    or (g.myOpen + g.myTrades > 0 and "YOURS")
    or "OK"
  local deskColor = g.myClaimed > 0 and WARN
    or (pendingAlts > 0 and WARN)
    or (openAltInv > 0 and WARN)
    or (g.myOpen + g.myTrades > 0 and GOLD)
    or GOOD
  local extraBits = {}
  if pendingAlts > 0 then
    table.insert(extraBits, pendingAlts .. " alt confirm(s) waiting")
  end
  if openAltInv > 0 then
    table.insert(extraBits, openAltInv .. " alt guild invite(s) needed")
  end
  local layerN = TP.Layer and TP.Layer.OpenCount and TP.Layer.OpenCount() or 0
  if layerN > 0 and TP.Layer.IsHost and TP.Layer.IsHost() then
    table.insert(extraBits, layerN .. " layer swap ask(s)")
  end
  if g.staleN > 0 then
    table.insert(extraBits, g.staleN .. " stale")
  end
  addCard({
    title = "Board right now",
    body = string.format(
      "%d crafts - %d trades open%s\nYours: %d crafts - %d trades - %d claims\nWeek %d pts - lifetime %d%s%s",
      g.openC,
      g.openT,
      onlineLine,
      g.myOpen,
      g.myTrades,
      g.myClaimed,
      weekPts,
      life,
      rankLine ~= "" and ("\n" .. rankLine) or "",
      #extraBits > 0 and ("\n" .. table.concat(extraBits, " - ")) or ""
    ),
    badge = deskBadge,
    badgeColor = deskColor,
    btn = g.myClaimed > 0 and "My claims" or ((g.myOpen + g.myTrades > 0) and "My posts" or "Craft"),
    onClick = function()
      if g.myClaimed > 0 or g.myOpen + g.myTrades > 0 then
        filters.craft = "mine"
        filters.trade = "mine"
        TP.UI.ShowTab(g.myTrades > g.myOpen and "trade" or "craft")
      else
        TP.UI.ShowTab("craft")
      end
    end,
    btn2 = (pendingAlts > 0 or openAltInv > 0) and "Atlas"
      or (layerN > 0 and "Layer")
      or (g.staleN > 0 and "Stale" or "Ranks"),
    onClick2 = (pendingAlts > 0 or openAltInv > 0) and function()
      TP.UI.ShowTab("atlas")
    end or (layerN > 0 and function()
      TP.UI.ShowTab("layer")
    end or (g.staleN > 0 and function()
      filters.craft = "stale"
      TP.UI.ShowTab("craft")
    end or function()
      TP.UI.ShowTab("week")
    end)),
  })

  addSection("Getting started")
  local status = (TP.Welcome and TP.Welcome.StatusItems and TP.Welcome.StatusItems()) or {}
  local doneN, totalN = 0, #status
  local statusLines = {}
  local nextAction = nil
  for _, item in ipairs(status) do
    if item.done then
      doneN = doneN + 1
    elseif not nextAction then
      nextAction = item
    end
    table.insert(statusLines, (item.done and "OK - " or "- ") .. (item.label or "?"))
  end
  if #statusLines > 0 then
    addCard({
      title = string.format("Your checklist - %d/%d", doneN, totalN),
      body = table.concat(statusLines, "\n"),
      badge = doneN >= totalN and "DONE" or "GO",
      badgeColor = doneN >= totalN and GOOD or WARN,
      btn = nextAction and (nextAction.action == "discord" and "Discord" or (nextAction.action == "atlas" and "Atlas" or "Next"))
        or "Atlas",
      onClick = function()
        if nextAction and nextAction.action == "discord" and TP.OpenDiscord then
          TP.OpenDiscord()
        elseif nextAction and nextAction.id == "verify" and TP.Discord and TP.Discord.StartVerify then
          TP.Discord.StartVerify()
        elseif nextAction and nextAction.action == "atlas" then
          TP.UI.ShowTab("atlas")
        elseif nextAction and nextAction.id == "week" then
          TP.UI.ShowTab("week")
        else
          TP.UI.ShowTab("atlas")
        end
      end,
      btn2 = "Guide",
      onClick2 = function()
        TP.UI.ShowTab("manual")
      end,
    })
  end

  local pages = (TP.Welcome and TP.Welcome.Pages and TP.Welcome.Pages()) or {}
  for _, page in ipairs(pages) do
    addCard({
      title = page.title or "Tip",
      body = page.body or "",
      badge = "TIP",
      badgeColor = MUTED,
    })
  end

  if TP.Doctor and TP.Doctor.LiveSteps then
    local steps, complete, totalSteps = TP.Doctor.LiveSteps()
    if complete < totalSteps then
      local lines = {}
      local nextTab = nil
      for _, s in ipairs(steps) do
        table.insert(lines, (s.done and "OK - " or "- ") .. s.label)
        if not s.done and not nextTab then
          nextTab = s.tab
        end
      end
      addCard({
        title = string.format("Live guild pass - %d/%d", complete, totalSteps),
        body = table.concat(lines, "\n"),
        badge = "TRY",
        badgeColor = WARN,
        btn = "Next step",
        onClick = function()
          if nextTab then
            TP.UI.ShowTab(nextTab)
          end
          if TP.Doctor.LivePrint then
            TP.Doctor.LivePrint()
          end
        end,
        btn2 = "List",
        onClick2 = function()
          if TP.Doctor.LivePrint then
            TP.Doctor.LivePrint()
          end
        end,
      })
    end
  end

  addSection("Jump to")
  addButtonRow({
    {
      key = "welcomeJumpCraft",
      label = "Craft",
      w = 72,
      onClick = function()
        TP.UI.ShowTab("craft")
      end,
    },
    {
      key = "welcomeJumpTrade",
      label = "Trade",
      w = 72,
      onClick = function()
        TP.UI.ShowTab("trade")
      end,
    },
    {
      key = "welcomeJumpAtlas",
      label = "Atlas",
      w = 72,
      onClick = function()
        TP.UI.ShowTab("atlas")
      end,
    },
    {
      key = "welcomeJumpGroups",
      label = "Groups",
      w = 80,
      onClick = function()
        TP.UI.ShowTab("groups")
      end,
    },
    {
      key = "welcomeJumpLayer",
      label = "Layer",
      w = 72,
      onClick = function()
        TP.UI.ShowTab("layer")
      end,
    },
    {
      key = "welcomeJumpWeek",
      label = "Ranks",
      w = 72,
      onClick = function()
        TP.UI.ShowTab("week")
      end,
    },
  })

  local vStatus = TP.Discord and TP.Discord.VerifyStatus and select(1, TP.Discord.VerifyStatus()) or "none"
  local welcomeBtns = {
    {
      key = "discordCta",
      label = p.discordLabel or "Discord",
      w = 90,
      onClick = TP.OpenDiscord,
    },
    {
      key = "welcomeManual",
      label = "Guide",
      w = 90,
      onClick = function()
        TP.UI.ShowTab("manual")
      end,
    },
    {
      key = "welcomeVerify",
      label = vStatus == "verified" and "Verified" or "Verify",
      w = 90,
      onClick = function()
        if TP.Discord and TP.Discord.StartVerify then
          TP.Discord.StartVerify()
        end
      end,
    },
  }
  if vStatus == "pending" or vStatus == "none" then
    table.insert(welcomeBtns, {
      key = "welcomeGotRole",
      label = "Got role",
      w = 90,
      onClick = function()
        if TP.Discord and TP.Discord.ConfirmVerified then
          TP.Discord.ConfirmVerified()
        end
      end,
    })
  end
  addButtonRow(welcomeBtns)

  if TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact()) then
    local officerBtns = {
      {
        key = "welcomeLead",
        label = "Lead",
        w = 70,
        onClick = function()
          TP.UI.ShowTab("lead")
        end,
      },
      {
        key = "welcomeDigest",
        label = "Digest",
        w = 80,
        onClick = function()
          TP.Week.Digest()
        end,
      },
    }
    if g.staleN > 0 then
      table.insert(officerBtns, {
        key = "welcomePurgeHint",
        label = "Stale " .. g.staleN,
        w = 90,
        onClick = function()
          filters.craft = "stale"
          TP.UI.ShowTab("craft")
        end,
      })
    end
    addButtonRow(officerBtns)
  end

  addText("Need more detail? Open Guide (/pact manual).", "GameFontDisableSmall", MUTED)

  TP.Welcome.MarkSeen()
  finish()
end

local function renderSettings()
  reset()
  addPageHeader("Prefs", "Options first - Discord verify below - companion sync for officers.")

  local PREF_W = 200
  local function toggleSetting(key, chromeKey, onLabel, offLabel)
    local on = TP.Settings.Get(key)
    local b = btn(chromeKey, on and onLabel or offLabel, PREF_W, true)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
    b:SetScript("OnClick", function()
      TP.Settings.Toggle(key)
    end)
    b:Show()
    bump(26)
  end

  addSection("Preferences")
  toggleSetting("announceGuild", "set_announce", "Announce: ON", "Announce: OFF")
  toggleSetting("layerHost", "set_layerhost", "Layer host: ON", "Layer host: OFF")
  toggleSetting("layerAnnounce", "set_layerann", "Layer chat: ON", "Layer chat: OFF")
  toggleSetting("layerAutoLeave", "set_layerleave", "Layer leave: ON", "Layer leave: OFF")
  local leaveDelay = (TP.Layer and TP.Layer.LeaveDelay and TP.Layer.LeaveDelay()) or 15
  local delayPref = btn("set_layerdelay", "Leave delay: " .. leaveDelay .. "s", PREF_W, true)
  delayPref:ClearAllPoints()
  delayPref:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  delayPref:SetScript("OnClick", function()
    if TP.Layer and TP.Layer.CycleLeaveDelay then
      TP.Layer.CycleLeaveDelay()
    end
  end)
  delayPref:Show()
  bump(26)
  addText(
    "Layer host: Invite when asked. Chat: guild announce. Leave: auto Leave Party. Delay: 8/15/20s.",
    "GameFontDisableSmall",
    MUTED
  )
  toggleSetting("attentionNudge", "set_attnudge", "Nudges: ON", "Nudges: OFF")
  addText(
    "Nudges: toast when your claims or posts go stale (about every 45 min).",
    "GameFontDisableSmall",
    MUTED
  )
  toggleSetting("showMinimap", "set_mini", "Minimap: ON", "Minimap: OFF")
  toggleSetting("compactCards", "set_compact", "Compact: ON", "Compact: OFF")
  toggleSetting("rememberLastTab", "set_lasttab", "Remember tab: ON", "Remember tab: OFF")
  addText("Alerts", "GameFontDisableSmall", MUTED)
  toggleSetting("alertSound", "set_sound", "Sound: ON", "Sound: OFF")
  toggleSetting("alertToast", "set_toast", "Toast: ON", "Toast: OFF")
  toggleSetting("alertJump", "set_jump", "Jump on claim: ON", "Jump on claim: OFF")
  toggleSetting("discordJoined", "set_discordjoined", "Discord: YES", "Discord: NO")

  local staleDays = TP.Util and TP.Util.StaleDays() or 7
  local staleBtn = btn("set_stale", "Stale: " .. staleDays .. "d", 110)
  staleBtn:ClearAllPoints()
  staleBtn:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  staleBtn:SetScript("OnClick", function()
    local opts = {
      { label = "3 days", value = 3 },
      { label = "7 days", value = 7 },
      { label = "14 days", value = 14 },
      { label = "30 days", value = 30 },
    }
    openPicker(staleBtn, "Stale after", opts, function(value, label)
      TP.Settings.Set("staleDays", value)
      TP.Print("Stale threshold: " .. label)
    end)
  end)
  staleBtn:Show()
  bump(28)

  local defPick = getPick("defaultTab", 160, "Home")
  local tabNames = {
    welcome = "Home",
    atlas = "Atlas",
    craft = "Craft",
    trade = "Trade",
    groups = "Group",
    recruit = "Recruit",
    week = "Ranks",
    settings = "Prefs",
  }
  local def = TP.Settings.Get("defaultTab") or "welcome"
  setPick("defaultTab", def, tabNames[def] or "Home")
  addText("Open on /pact", "GameFontDisableSmall", MUTED)
  defPick:ClearAllPoints()
  defPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  defPick:SetScript("OnClick", function(self)
    local opts = {}
    for _, id in ipairs({ "welcome", "atlas", "craft", "trade", "groups", "recruit", "week", "settings" }) do
      table.insert(opts, { label = tabNames[id], value = id })
    end
    openPicker(self, "Default tab", opts, function(value, label)
      TP.Settings.Set("defaultTab", value)
      setPick("defaultTab", value, label)
    end)
  end)
  defPick:Show()
  bump(32)
  addSection("Discord verify")
  local vStatus, vDetail = "none", nil
  if TP.Discord and TP.Discord.VerifyStatus then
    vStatus, vDetail = TP.Discord.VerifyStatus()
  end
  local vBody =
    "Click Verify, then paste !pact Name CODE in Discord #get-verified.\nOne companion bot covers the whole guild."
  if vStatus == "verified" then
    vBody = "This character is marked verified in Pactboard."
  elseif vStatus == "pending" then
    local me = (TP.DiscordName and TP.DiscordName(TP.PlayerKey())) or TP.ShortName(TP.PlayerKey())
    vBody = "Paste in Discord #get-verified: |cffffff00!pact "
      .. me
      .. " "
      .. tostring(vDetail)
      .. "|r"
  end
  addCard({
    title = vStatus == "verified" and "Discord linked" or "Link this character",
    body = vBody,
    badge = vStatus == "verified" and "OK" or (vStatus == "pending" and "CODE" or "NEW"),
    badgeColor = vStatus == "verified" and GOOD or WARN,
    btn = vStatus == "verified" and "Re-verify" or "Verify",
    onClick = function()
      if TP.Discord and TP.Discord.StartVerify then
        TP.Discord.StartVerify()
      end
    end,
    btn2 = vStatus ~= "verified" and "Got role" or nil,
    onClick2 = function()
      if TP.Discord and TP.Discord.ConfirmVerified then
        TP.Discord.ConfirmVerified()
      end
    end,
  })
  addText(
    "After Discord grants Mercenary Pact: click I got the role (or /pact verified). Officers then promote to Sworn Blade.",
    "GameFontDisableSmall",
    MUTED
  )

  addSection("Sync")
  local lastSync = (TP.Comm and TP.Comm.LastSyncAt and TP.Comm.LastSyncAt()) or 0
  local syncLabel = lastSync > 0 and ("Last sync - " .. (TP.Util.RelativeTime(lastSync) or "?"))
    or "Last sync - never"
  addCard({
    title = "Guild sync",
    body = syncLabel .. "\nCrafts, trades, ranks, and Atlas from other Pactboard users.",
    badge = lastSync > 0 and "OK" or "IDLE",
    badgeColor = lastSync > 0 and GOOD or MUTED,
    btn = "Resync",
    onClick = function()
      if TP.Comm and TP.Comm.RequestSync then
        TP.Comm.RequestSync()
        TP.Print("Requested guild sync - waiting for peers...")
        TP.UI.Refresh()
      end
    end,
  })

  if TP.Discord then
    addSection("Discord companion")
    addText(
      "Queues guild chat, crafts, and trades for the companion. Heartbeat updates when the bridge can write SavedVariables.",
      "GameFontDisableSmall",
      MUTED
    )
    local cstat = TP.Discord.CompanionStatus and TP.Discord.CompanionStatus()
    if cstat then
      addCard({
        title = "Companion doctor",
        body = cstat.body,
        badge = cstat.badge,
        badgeColor = cstat.ok and GOOD or WARN,
        btn = "Test queue",
        onClick = function()
          TP.Discord.Test()
        end,
        btn2 = "How to fix",
        onClick2 = function()
          if cstat.needsRestart then
            TP.Print("|cffffd100Restart bridge:|r cd companion -> node pactboard-bridge.mjs -> leave running -> /reload")
            if cstat.badge == "SECRET" then
              TP.Print(
                "Lead verify secret must match companion/config.json verifySecret (fingerprint "
                  .. tostring(cstat.fingerprint)
                  .. ")."
              )
            end
          else
            TP.Print("Companion looks OK. Queue flush: /pact bridge test then /reload.")
          end
          if TP.Doctor and TP.Doctor.Print then
            TP.Doctor.Print()
          end
        end,
      })
    end
    addCard({
      title = TP.Discord.StatusLine(),
      body = "Enable mirrors below. Forever guild<->Discord chat still works without the companion.",
      badge = TP.Discord.Config().enabled and "ON" or "OFF",
      badgeColor = TP.Discord.Config().enabled and GOOD or MUTED,
      btn = TP.Discord.Config().enabled and "Disable" or "Enable",
      onClick = function()
        TP.Discord.Toggle("enabled")
      end,
    })
    local function discToggle(key, onLabel, offLabel)
      local on = TP.Discord.Config()[key]
      local b = btn("disc_" .. key, on and onLabel or offLabel)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
      b:SetScript("OnClick", function()
        TP.Discord.Toggle(key)
      end)
      b:Show()
      bump(28)
    end
    discToggle("mirrorGuild", "Guild chat: ON", "Guild chat: OFF")
    discToggle("mirrorCraft", "Crafts: ON", "Crafts: OFF")
    discToggle("mirrorTrade", "Trades: ON", "Trades: OFF")
    discToggle("mirrorGroups", "Groups: ON", "Groups: OFF")
    if TP.CanManagePact and TP.CanManagePact() then
      addText("Webhook URL - Discord -> Integrations -> Webhooks -> Copy URL", "GameFontDisableSmall", MUTED)
      addText("Looks like https://discord.com/api/webhooks/ID/TOKEN (not a channel link).", "GameFontDisableSmall", MUTED)
      local wh = getEdit("discordWebhook", 360)
      wh:ClearAllPoints()
      wh:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
      wh:Show()
      wh.edit:SetText(TP.Discord.Config().webhook or "")
      local saveWh = btn("saveWebhook", "Save", 64)
      saveWh:ClearAllPoints()
      saveWh:SetPoint("LEFT", wh, "RIGHT", 8, 0)
      saveWh:SetScript("OnClick", function()
        local url = (wh.edit:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if url:find("discord.com/channels/", 1, true) then
          TP.Print("|cffff6666That's a channel link, not a webhook.|r")
          TP.Print("Server Settings -> Integrations -> Webhooks -> Copy Webhook URL")
          return
        end
        if url ~= "" and not url:find("discord.com/api/webhooks/", 1, true) and not url:find("discordapp.com/api/webhooks/", 1, true) then
          TP.Print("Paste a Discord webhook URL (.../api/webhooks/ID/TOKEN).")
          return
        end
        TP.Discord.Set("webhook", url)
        TP.Print(url == "" and "Webhook cleared." or "Webhook saved for companion.")
      end)
      saveWh:Show()
      bump(32)
      addText("Or set webhookUrl in companion/config.json instead.", "GameFontDisableSmall", MUTED)
    end
  end

  addSection("About")
  addCard({
    title = "Pactboard v" .. tostring(TP.VERSION or "?"),
    body = "WoW Forever - Interface 16001\n/pact manual - keys 1-9 (6=Layer, 0=Lead) - minimap badge",
    badge = "LIVE",
    badgeColor = GOOD,
    btn = "Guide",
    onClick = function()
      TP.UI.ShowTab("manual")
    end,
  })
  finish()
end


local function renderAtlas()
  reset()
  -- Soft ingest only — never Pull→Refresh here (caused open-button freeze loops).
  if TP.AltInvite and TP.AltInvite.IngestDrop then
    pcall(TP.AltInvite.IngestDrop)
  end
  if TP.AltInvite and TP.AltInvite.IngestDiscord then
    pcall(TP.AltInvite.IngestDiscord)
  end
  if TP.Roster and TP.Roster.Request then
    TP.Roster.Request(false)
  end
  local onlineN, totalN = 0, 0
  if TP.Roster and TP.Roster.OnlineCount then
    onlineN, totalN = TP.Roster.OnlineCount()
  end
  addPageHeader(
    "Atlas",
    string.format("Guild roster - %d/%d online - link alts and set specialty", onlineN, totalN)
  )

  local mine = TP.Atlas.PendingForMe()
  if #mine > 0 then
    addSection("Confirm your alt")
    for _, p in ipairs(mine) do
      local pending = p
      addCard({
        title = "Main: " .. TP.ShortName(pending.main),
        body = "Code " .. tostring(pending.code),
        badge = "PENDING",
        badgeColor = WARN,
        btn = "Confirm",
        onClick = function()
          TP.Atlas.ConfirmPending(pending.id)
        end,
        btn2 = "Decline",
        onClick2 = function()
          TP.Atlas.CancelPending(pending.id)
        end,
      })
    end
  end

  addSection("Guild invite for alts")
  addCard({
    title = "Best from Discord (on your alt)",
    body = "While on the alt (or phone), paste in Discord:\n|cffffff00!pact invite YourAltName|r\nIt shows here for everyone with Pactboard. Click Invite (alt must be online).",
    badge = "DISCORD",
    badgeColor = GOOD,
    btn = "Copy",
    onClick = function()
      local sample = (TP.AltInvite and TP.AltInvite.DiscordCommand and TP.AltInvite.DiscordCommand("YourAltName"))
        or "!pact invite YourAltName"
      if TP.Util and TP.Util.PasteChat then
        TP.Util.PasteChat(sample)
      end
      TP.Print("Paste into Discord: |cffffff00" .. sample .. "|r (replace YourAltName)")
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast("Cmd ready - paste in Discord", 3)
      end
    end,
  })
  addText(
    "Already on your main? Optional in-game request (also posts to Discord):",
    "GameFontDisableSmall",
    MUTED
  )
  addText("Alt name - optional note", "GameFontDisableSmall", MUTED)
  local ginvName = getEdit("ginv_name", 160)
  ginvName:ClearAllPoints()
  ginvName:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  ginvName:Show()
  local ginvNote = getEdit("ginv_note", 160)
  ginvNote:ClearAllPoints()
  ginvNote:SetPoint("LEFT", ginvName, "RIGHT", 8, 0)
  ginvNote:Show()
  local ginvGo = btn("ginv_go", "Request", 90)
  ginvGo:ClearAllPoints()
  ginvGo:SetPoint("LEFT", ginvNote, "RIGHT", 8, 0)
  ginvGo:SetScript("OnClick", function()
    local name = ginvName.edit:GetText() or ""
    local note = ginvNote.edit:GetText() or ""
    if TP.AltInvite and TP.AltInvite.Request then
      if TP.AltInvite.Request(name, note) then
        ginvName.edit:SetText("")
        ginvNote.edit:SetText("")
      end
    end
  end)
  ginvGo:Show()
  bump(30)

  local openInvites = (TP.AltInvite and TP.AltInvite.List and TP.AltInvite.List({ openOnly = true })) or {}
  if #openInvites == 0 then
    addEmpty(
      "No alt invite requests",
      "Discord: !pact invite AltName · !pact invites · !pact help\nThen Invite here (Pactboard only).",
      { badge = "QUIET" }
    )
  else
    if #openInvites >= 2 then
      addCard({
        title = #openInvites .. " open invite requests",
        body = "Cancel clears a card for everyone. Clear all dismisses every open request (they will not come back from Discord drop).",
        badge = "QUEUE",
        badgeColor = WARN,
        btn = "Clear all",
        onClick = function()
          if TP.Util and TP.Util.Confirm then
            TP.Util.Confirm("Clear all open alt invite requests?", function()
              if TP.AltInvite and TP.AltInvite.ClearAll then
                TP.AltInvite.ClearAll()
              end
            end)
          elseif TP.AltInvite and TP.AltInvite.ClearAll then
            TP.AltInvite.ClearAll()
          end
        end,
      })
    end
    for _, inv in ipairs(openInvites) do
      local row = inv
      local ago = TP.Util and TP.Util.RelativeTime(row.created) or ""
      local body = "Requested by "
        .. TP.ShortName(row.requester)
        .. (ago ~= "" and (" - " .. ago) or "")
      if row.note and row.note ~= "" then
        body = body .. "\n" .. row.note
      end
      addCard({
        title = tostring(row.altName),
        body = body,
        badge = "INVITE",
        badgeColor = WARN,
        tipTitle = row.altName,
        tipBody = "Anyone can Invite or Cancel.\nAlt should be online to accept.",
        btn = "Invite",
        onClick = function()
          if TP.AltInvite and TP.AltInvite.Fulfill then
            TP.AltInvite.Fulfill(row.id)
          end
        end,
        btn2 = "Cancel",
        onClick2 = function()
          if TP.AltInvite and TP.AltInvite.Cancel then
            TP.AltInvite.Cancel(row.id)
          end
        end,
      })
    end
  end
  bump(4)

  addSection("Your card")
  local altPick = getPick("atlasAlt", 200, "Pick alt...")
  if not altPick.value then
    setPick("atlasAlt", nil, "Pick guild character...")
  end
  altPick:ClearAllPoints()
  altPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  altPick:SetScript("OnClick", function(self)
    openPicker(self, "Alt character", rosterOptions(true), function(value, label)
      if value and value ~= "" then
        setPick("atlasAlt", value, label)
      end
    end)
  end)
  altPick:Show()
  local go = btn("claimBtn", "Request", 90)
  go:ClearAllPoints()
  go:SetPoint("LEFT", altPick, "RIGHT", 8, 0)
  go:SetScript("OnClick", function()
    local v = picks.atlasAlt and picks.atlasAlt.value
    if not v or v == "" then
      TP.Print("Pick an alt from the list.")
      return
    end
    TP.Atlas.RequestAltLink(v)
    setPick("atlasAlt", nil, "Pick guild character...")
  end)
  go:Show()
  bump(34)

  local note = getEdit("atlasNote", 280)
  note:ClearAllPoints()
  note:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  note:Show()
  local me = TP.Atlas.Get(TP.PersonKeyForPlayer(TP.PlayerKey()))
  note.edit:SetText((me and me.publicNote) or "")
  local saveNote = btn("noteBtn", "Save", 70)
  saveNote:ClearAllPoints()
  saveNote:SetPoint("LEFT", note, "RIGHT", 8, 0)
  saveNote:SetScript("OnClick", function()
    TP.Atlas.SetPublicNote(note.edit:GetText())
  end)
  saveNote:Show()
  local clearNote = btn("noteClearBtn", "Clear", 64)
  clearNote:ClearAllPoints()
  clearNote:SetPoint("LEFT", saveNote, "RIGHT", 6, 0)
  clearNote:SetScript("OnClick", function()
    note.edit:SetText("")
    TP.Atlas.SetPublicNote("")
  end)
  clearNote:Show()
  bump(32)

  addText("Specialty", "GameFontDisableSmall", MUTED)
  local tagPick = getPick("atlasTag", 200, (me and me.tags ~= "" and me.tags) or "Pick specialty...")
  if me and me.tags and me.tags ~= "" then
    setPick("atlasTag", me.tags, me.tags)
  elseif not tagPick.value then
    setPick("atlasTag", nil, "Pick specialty...")
  end
  tagPick:ClearAllPoints()
  tagPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  tagPick:SetScript("OnClick", function(self)
    local opts = {}
    for _, s in ipairs((profile().specialties) or {}) do
      table.insert(opts, { label = s, value = s })
    end
    table.insert(opts, { label = "(clear)", value = "" })
    openPicker(self, "Specialty", opts, function(value, label)
      setPick("atlasTag", value ~= "" and value or nil, value ~= "" and label or "Pick specialty...")
      TP.Atlas.SetTags(value or "")
    end)
  end)
  tagPick:Show()
  bump(34)

  local outgoing = {}
  local myKey = TP.PlayerKey()
  for _, p in ipairs(TP.Atlas.PendingList()) do
    if p.main == myKey then
      table.insert(outgoing, p)
    end
  end
  if #outgoing > 0 then
    addSection("Waiting on alt")
    for _, p in ipairs(outgoing) do
      local pend = p
      addCard({
        title = TP.ShortName(pend.alt),
        body = "Log on as this alt -> Confirm. Code " .. tostring(pend.code),
        badge = "PENDING",
        badgeColor = WARN,
        btn = "Cancel",
        onClick = function()
          TP.Atlas.CancelPending(pend.id)
        end,
      })
    end
  end

  addSection("Roster")
  -- Default to Online so half-offline guilds aren't a wall of dead cards
  if filters.atlasOnline == nil then
    filters.atlasOnline = "online"
  end
  local tagFilter = getPick("atlasTagFilter", 130, "All specialties")
  local curTag = filters.atlasTag or "all"
  setPick(
    "atlasTagFilter",
    curTag,
    curTag == "all" and "All specialties" or curTag
  )
  tagFilter:ClearAllPoints()
  tagFilter:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  tagFilter:SetScript("OnClick", function(self)
    local opts = { { label = "All specs", value = "all" } }
    local seen = {}
    for _, s in ipairs((profile().specialties) or {}) do
      if not seen[s] then
        seen[s] = true
        table.insert(opts, { label = s, value = s })
      end
    end
    for _, row in ipairs(TP.Atlas.List() or {}) do
      if row.tags and row.tags ~= "" and not seen[row.tags] then
        seen[row.tags] = true
        table.insert(opts, { label = row.tags, value = row.tags })
      end
    end
    openPicker(self, "Specialty filter", opts, function(value, label)
      filters.atlasTag = value
      filters.atlasPage = 1
      setPick("atlasTagFilter", value, label)
      TP.UI.Refresh()
    end)
  end)
  tagFilter:Show()

  local onlineFilter = getPick("atlasOnlineFilter", 90, "All")
  local curOnline = filters.atlasOnline or "all"
  setPick(
    "atlasOnlineFilter",
    curOnline,
    curOnline == "online" and "Online" or (curOnline == "offline" and "Offline" or "All")
  )
  onlineFilter:ClearAllPoints()
  onlineFilter:SetPoint("LEFT", tagFilter, "RIGHT", 8, 0)
  onlineFilter:SetScript("OnClick", function(self)
    openPicker(self, "Presence", {
      { label = "All", value = "all" },
      { label = "Online", value = "online" },
      { label = "Offline", value = "offline" },
    }, function(value, label)
      filters.atlasOnline = value
      filters.atlasPage = 1
      setPick("atlasOnlineFilter", value, label)
      TP.UI.Refresh()
    end)
  end)
  onlineFilter:Show()

  local atlasRefresh = btn("atlasRefresh", "Refresh", 80)
  atlasRefresh:ClearAllPoints()
  atlasRefresh:SetPoint("LEFT", onlineFilter, "RIGHT", 8, 0)
  atlasRefresh:SetScript("OnClick", function()
    if TP.Atlas and TP.Atlas.InvalidateList then
      TP.Atlas.InvalidateList()
    end
    if TP.Roster and TP.Roster.Request then
      TP.Roster.Request(true)
    end
    TP.Print("Refreshing guild roster...")
    TP.After(0.8, function()
      if TP.UI and TP.UI.Refresh then
        TP.UI.Refresh()
      end
    end)
  end)
  atlasRefresh:Show()
  bump(30)

  local atlasSearch = getEdit("search_atlas", 220)
  atlasSearch:ClearAllPoints()
  atlasSearch:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  atlasSearch:Show()
  atlasSearch.edit:SetText(filters.atlasQuery or "")
  if not atlasSearch._pactSearch then
    atlasSearch._pactSearch = true
    atlasSearch.edit:SetScript("OnEnterPressed", function(self)
      filters.atlasQuery = self:GetText() or ""
      self:ClearFocus()
      TP.UI.Refresh()
    end)
    atlasSearch.edit:SetScript("OnTextChanged", function(self, user)
      if user then
        filters.atlasQuery = self:GetText() or ""
        scheduleSearchRefresh()
      end
    end)
  end
  local atlasGo = btn("searchgo_atlas", "Search", 70)
  atlasGo:ClearAllPoints()
  atlasGo:SetPoint("LEFT", atlasSearch, "RIGHT", 8, 0)
  atlasGo:SetScript("OnClick", function()
    filters.atlasQuery = atlasSearch.edit:GetText() or ""
    TP.UI.Refresh()
  end)
  atlasGo:Show()
  bump(32)

  local list = TP.Atlas.List()
  local q = (filters.atlasQuery or ""):lower()
  local tagWant = filters.atlasTag or "all"
  local onlineWant = filters.atlasOnline or "all"
  local onlineMap = (TP.Roster and TP.Roster.OnlineMap and TP.Roster.OnlineMap()) or {}
  local filtered = {}
  local myKey = TP.PlayerKey()
  local myPerson = myKey and TP.PersonKeyForPlayer and TP.PersonKeyForPlayer(myKey) or myKey
  local canManage = TP.CanManagePact and TP.CanManagePact()
  if #list == 0 then
    addCard({
      title = "Roster loading...",
      body = "Open the guild panel once (J), then click Refresh. Atlas lists every guild member.",
      btn = "Refresh",
      onClick = function()
        if TP.Roster and TP.Roster.Request then
          TP.Roster.Request(true)
        end
        if TP.Atlas and TP.Atlas.InvalidateList then
          TP.Atlas.InvalidateList()
        end
        TP.UI.Refresh()
      end,
    })
  else
    for _, row in ipairs(list) do
      if tagWant == "all" or (row.tags or "") == tagWant then
        local isOnline = false
        if TP.Roster and TP.Roster.MapOnline then
          isOnline = TP.Roster.MapOnline(onlineMap, row.main)
        elseif TP.Roster and TP.Roster.IsOnline then
          isOnline = TP.Roster.IsOnline(row.main)
        end
        local okPresence = true
        if onlineWant == "online" and not isOnline then
          okPresence = false
        elseif onlineWant == "offline" and isOnline then
          okPresence = false
        end
        if okPresence then
          local hay = (
            TP.ShortName(row.main)
            .. " "
            .. tostring(row.tags or "")
            .. " "
            .. tostring(row.publicNote or "")
          ):lower()
          for _, a in ipairs(row.alts) do
            hay = hay .. " " .. TP.ShortName(a.key):lower()
          end
          if q == "" or hay:find(q, 1, true) then
            table.insert(filtered, { row = row, isOnline = isOnline })
          end
        end
      end
    end
    local pageSize = 20
    local pageCount = math.max(1, math.ceil(#filtered / pageSize))
    local page = math.max(1, math.min(pageCount, tonumber(filters.atlasPage) or 1))
    filters.atlasPage = page
    local from = (page - 1) * pageSize + 1
    local to = math.min(#filtered, page * pageSize)
    addPager("atlas", page, pageCount, function(p)
      filters.atlasPage = p
      TP.UI.Refresh()
    end)
    if #filtered == 0 then
      addCard({
        title = onlineWant == "online" and "Nobody online on Atlas" or "No matches",
        body = onlineWant == "online" and "Switch filter to All to browse the full roster."
          or "Try clearing search, specialty, or online filter.",
        btn = "Show all",
        onClick = function()
          filters.atlasOnline = "all"
          filters.atlasQuery = ""
          filters.atlasTag = "all"
          filters.atlasPage = 1
          TP.UI.Refresh()
        end,
      })
    else
      for i = from, to do
        local item = filtered[i]
        local row = item.row
        local isOnline = item.isOnline
        local isYou = (myPerson and myPerson == row.main)
          or (myKey and myKey == row.main)
          or (myKey and TP.ShortName(myKey):lower() == TP.ShortName(row.main):lower())
        local altBits = {}
        local allVerified = true
        for _, a in ipairs(row.alts) do
          table.insert(altBits, TP.ShortName(a.key) .. (a.verified and "" or "?"))
          if not a.verified then
            allVerified = false
          end
        end
        local rosterRow = TP.Roster and TP.Roster.Lookup and TP.Roster.Lookup(row.main)
        local zone = rosterRow and rosterRow.zone
        if zone and tostring(zone):lower():find("offline", 1, true) then
          zone = nil
        end
        local bodyLines = {}
        if row.tags and row.tags ~= "" then
          table.insert(bodyLines, row.tags)
        end
        if row.publicNote and row.publicNote ~= "" then
          table.insert(bodyLines, row.publicNote)
        end
        if #altBits > 0 then
          table.insert(bodyLines, "Alts: " .. table.concat(altBits, ", "))
        end
        if zone and isOnline then
          table.insert(bodyLines, zone)
        end
        if canManage and row.officerNote ~= "" then
          table.insert(bodyLines, "Officer: " .. row.officerNote)
        end
        local body = #bodyLines > 0 and table.concat(bodyLines, "\n") or "No specialty or note yet"
        local badge = isYou and "YOU"
          or (isOnline and "ON")
          or ((#row.alts > 0 and not allVerified) and "ALT?" or "OFF")
        local badgeColor = isYou and GOLD or (isOnline and GOOD or MUTED)
        local mainName = (TP.Roster and TP.Roster.Colored and TP.Roster.Colored(row.main))
          or TP.ShortName(row.main)
        local guildRank = rosterRow and rosterRow.rankName
          or (TP.Roster and TP.Roster.GuildRank and select(1, TP.Roster.GuildRank(row.main)))
        local titleRank = guildRank or "?"
        -- Light meta only - full Ranks.Progress on every card caused open lag
        local life = (TP.DB and TP.DB.GetContribution and TP.DB.GetContribution(row.main)) or 0
        local tenure = TP.Members and TP.Members.FormatTenure and TP.Members.FormatTenure(row.main)
        local metaBits = { life .. " life" }
        if tenure then
          table.insert(metaBits, tenure)
        end
        local cardOpts = {
          title = mainName .. " - " .. titleRank,
          body = body,
          meta = table.concat(metaBits, " - "),
          badge = badge,
          badgeColor = badgeColor,
          tipTitle = TP.ShortName(row.main),
          tipBody = body
            .. (guildRank and ("\nGuild: " .. guildRank) or "")
            .. (isOnline and "\nOnline now" or "\nOffline"),
          btn = "Whisper",
          onClick = function()
            TP.Roster.Whisper(row.main)
          end,
        }
        if (canManage or isYou) and #row.alts > 0 then
          local mainForUnlink = row.main
          local altsForUnlink = row.alts
          cardOpts.btn2 = "Unlink..."
          cardOpts.onClick2 = function(self)
            local opts = {}
            for _, a in ipairs(altsForUnlink) do
              table.insert(opts, {
                label = "Unlink " .. TP.ShortName(a.key) .. (a.verified and "" or " (?)"),
                value = a.key,
              })
            end
            openPicker(self or frame, "Unlink alt", opts, function(value)
              if not value then
                return
              end
              TP.Util.Confirm(
                "Unlink " .. TP.ShortName(value) .. " from " .. TP.ShortName(mainForUnlink) .. "?",
                function()
                  TP.Atlas.RemoveAlt(mainForUnlink, value)
                end
              )
            end)
          end
        end
        if canManage then
          local tenMain = row.main
          if not cardOpts.btn2 then
            cardOpts.btn2 = "Tenure"
            cardOpts.onClick2 = function(self)
              if TP.Members and TP.Members.PromptTenure then
                TP.Members.PromptTenure(tenMain, self or frame)
              end
            end
            local noteMain = row.main
            local hasNote = row.officerNote and row.officerNote ~= ""
            cardOpts.btn3 = hasNote and "Clear" or "Note"
            cardOpts.onClick3 = function()
              if hasNote then
                TP.Util.Confirm("Clear officer note for " .. TP.ShortName(noteMain) .. "?", function()
                  TP.Atlas.ClearOfficerNote(noteMain)
                end)
              else
                TP.UI.ShowTab("lead")
                TP.Print("Pick the member under Lead -> Officer note to write one.")
              end
            end
          else
            cardOpts.btn3 = "Tenure"
            cardOpts.onClick3 = function(self)
              if TP.Members and TP.Members.PromptTenure then
                TP.Members.PromptTenure(tenMain, self or frame)
              end
            end
          end
        end
        addCard(cardOpts)
      end
      addText(
        string.format(
          "Showing %d-%d of %d - filter: %s",
          from,
          to,
          #filtered,
          onlineWant == "online" and "Online" or (onlineWant == "offline" and "Offline" or "All")
        ),
        "GameFontDisableSmall",
        MUTED
      )
      if pageCount > 1 then
        addPager("atlasBottom", page, pageCount, function(p)
          filters.atlasPage = p
          TP.UI.Refresh()
        end)
      end
    end
  end
  finish()
end

local function renderCraft()
  reset()
  local p = profile()
  addPageHeader("Craft", "Request enchants and crafts - claim to take a job.")
  if p.craftPolicy and p.craftPolicy ~= "" then
    addText(p.craftPolicy, "GameFontDisableSmall", MUTED)
  end

  addSection("Request")
  local craftPick = getPick("craftItem", 220, "Pick craft...")
  if not craftPick.value then
    setPick("craftItem", nil, "Pick craft...")
  end
  craftPick:ClearAllPoints()
  craftPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  craftPick:SetScript("OnClick", function(self)
    openPicker(self, "Craft", craftOptions(), function(value, label)
      if value == "__other__" then
        setPick("craftItem", "__other__", "Other...")
        local other = getEdit("craftOther", 220)
        other:ClearAllPoints()
        other:SetPoint("TOPLEFT", craftPick, "BOTTOMLEFT", 0, -6)
        other:Show()
        other.edit:SetText("")
        other.edit:SetFocus()
      else
        setPick("craftItem", value, label)
        if editBoxes.craftOther then
          editBoxes.craftOther:Hide()
        end
      end
      TP.UI.Refresh()
    end)
  end)
  craftPick:Show()
  if picks.craftItem and picks.craftItem.value == "__other__" then
    local other = getEdit("craftOther", 220)
    other:ClearAllPoints()
    other:SetPoint("TOPLEFT", craftPick, "BOTTOMLEFT", 0, -6)
    other:Show()
  end

  local matsPick = getPick("craftMats", 120, "Mats ready")
  if matsPick.value == nil then
    setPick("craftMats", true, "Mats ready")
  end
  matsPick:ClearAllPoints()
  matsPick:SetPoint("LEFT", craftPick, "RIGHT", 8, 0)
  matsPick:SetScript("OnClick", function()
    local cur = picks.craftMats and picks.craftMats.value
    if cur then
      setPick("craftMats", false, "Mats TBD")
    else
      setPick("craftMats", true, "Mats ready")
    end
  end)
  matsPick:Show()

  local req = btn("craftReq", "Request", 80)
  req:ClearAllPoints()
  req:SetPoint("LEFT", matsPick, "RIGHT", 8, 0)
  req:SetScript("OnClick", function()
    local item = picks.craftItem and picks.craftItem.value
    if item == "__other__" then
      item = editBoxes.craftOther and editBoxes.craftOther.edit:GetText() or ""
    end
    if not item or item == "" then
      TP.Print("Pick a craft from the list (or Other... / shift-click an item).")
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast("Pick a craft first", 2.5)
      end
      return
    end
    local mats = picks.craftMats and picks.craftMats.value
    if mats == nil then
      mats = true
    end
    local note = editBoxes.craftNote and editBoxes.craftNote.edit:GetText() or ""
    TP.Craft.Post(item, mats, note)
    setPick("craftItem", nil, "Pick craft...")
    if editBoxes.craftOther then
      editBoxes.craftOther:Hide()
    end
    if editBoxes.craftNote then
      editBoxes.craftNote.edit:SetText("")
    end
  end)
  req:Show()
  bump(34)

  addText("Note (optional)", "GameFontDisableSmall", MUTED)
  local craftNote = getEdit("craftNote", 360)
  craftNote:ClearAllPoints()
  craftNote:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  craftNote:Show()
  bump(30)

  local hintItem = picks.craftItem and picks.craftItem.value
  if hintItem and hintItem ~= "__other__" and TP.Atlas and TP.Atlas.CraftersForItem then
    local names, tag = TP.Atlas.CraftersForItem(hintItem, 4)
    if tag and #names > 0 then
      addText("Likely " .. tag .. ": " .. table.concat(names, ", "), "GameFontHighlightSmall", GOOD)
    elseif tag then
      addText("Specialty " .. tag .. " - no Atlas tags yet.", "GameFontDisableSmall", MUTED)
    end
  end
  addText("Tip: shift-click an item into Other...", "GameFontDisableSmall", MUTED)

  addSection("Board")
  addText(
    "Open shows open posts plus crafts you claimed. Claimed = only yours in progress.",
    "GameFontDisableSmall",
    MUTED
  )
  addFilterRow("craft", {
    { "open", "Open" },
    { "claimed", "Claimed" },
    { "mine", "Mine" },
    { "stale", "Stale" },
    { "all", "All" },
  })

  local me = TP.PlayerKey()
  local onlineMap = (TP.Roster and TP.Roster.OnlineMap and TP.Roster.OnlineMap()) or {}
  local any = false
  local myClaimedN = 0
  for _, c in ipairs((TP.Craft and TP.Craft.List and TP.Craft.List()) or {}) do
    if c.status == "claimed" and involvesMe("craft", c, me) then
      myClaimedN = myClaimedN + 1
    end
  end
  if myClaimedN > 0 and (filters.craft or "open") == "open" then
    addText(
      myClaimedN .. " claimed by you - Done when finished, Release to reopen.",
      "GameFontHighlightSmall",
      WARN
    )
  end
  for _, c in ipairs(sortedBoard("craft", TP.Craft.List(), me)) do
    if passesFilter("craft", c, me) then
      any = true
      local slots = {}
      local mine = involvesMe("craft", c, me)
      if c.status == "open" then
        if not samePlayer(c.requester, me) then
          assignAction(slots, "Claim", function()
            TP.Craft.Claim(c.id)
          end)
        end
        if samePlayer(c.requester, me) or TP.IsOfficer() then
          assignAction(slots, "Cancel", function()
            TP.Util.Confirm("Cancel this craft request?", function()
              TP.Craft.Cancel(c.id)
            end)
          end)
        end
        if samePlayer(c.requester, me) then
          assignAction(slots, "Say", function()
            local shown = (TP.Util and TP.Util.PlainItemName(c.item)) or c.item
            TP.Roster.Announce(string.format("[Pactboard] Still need craft: %s - /pact craft", shown))
          end)
        end
      elseif c.status == "claimed" then
        assignAction(slots, "Done", function()
          local shown = (TP.Util and TP.Util.PlainItemName(c.item)) or c.item
          TP.Util.Confirm("Mark craft done? Awards Week life points for " .. tostring(shown) .. ".", function()
            TP.Craft.Complete(c.id)
          end)
        end)
        if samePlayer(c.crafter, me) or TP.IsOfficer() then
          assignAction(slots, "Release", function()
            TP.Util.Confirm("Release this claim back to Open?", function()
              TP.Craft.Release(c.id)
            end)
          end)
        end
      end
      if TP.Craft.CanPin and TP.Craft.CanPin(c) then
        assignAction(slots, c.pinned and "Unpin" or "Pin", function()
          TP.Craft.TogglePin(c.id)
        end)
      end
      local whisperTarget = c.status == "claimed" and c.requester or (c.crafter or c.requester)
      if samePlayer(whisperTarget, me) then
        whisperTarget = not samePlayer(c.requester, me) and c.requester or c.crafter
      end
      if whisperTarget then
        assignAction(slots, "Whisper", function()
          TP.Roster.Whisper(whisperTarget)
        end)
      end
      local shown = (TP.Util and TP.Util.PlainItemName(c.item)) or c.item
      local reqOn = TP.Roster and TP.Roster.MapOnline and TP.Roster.MapOnline(onlineMap, c.requester)
      local who = ((TP.Roster and TP.Roster.Colored and TP.Roster.Colored(c.requester)) or TP.ShortName(c.requester))
        .. (reqOn and " (on)" or "")
      if c.crafter then
        local cOn = TP.Roster and TP.Roster.MapOnline and TP.Roster.MapOnline(onlineMap, c.crafter)
        who = who
          .. " > "
          .. ((TP.Roster and TP.Roster.Colored and TP.Roster.Colored(c.crafter)) or TP.ShortName(c.crafter))
          .. (cOn and " (on)" or "")
      end
      if c.note and c.note ~= "" then
        who = who .. "\n" .. c.note
      end
      local ago = TP.Util and TP.Util.RelativeTime(c.created) or ""
      local stale = TP.Util and TP.Util.IsStale(c.created, c.status)
      local meta = (c.matsReady and "Mats ready" or "Mats TBD")
        .. (c.pinned and " - pinned" or "")
        .. (ago ~= "" and (" - " .. ago) or "")
      local badge = c.pinned and "PIN"
        or (stale and "STALE")
        or (c.status == "claimed" and mine and (samePlayer(c.crafter, me) and "YOURS" or "CLAIMED"))
        or (c.status == "open" and mine and "YOURS")
        or string.upper(c.status or "?")
      local badgeColor = c.pinned and GOLD
        or (stale and WARN or (c.status == "open" and GOOD or (c.status == "claimed" and WARN or MUTED)))
      addCard({
        title = (c.pinned and "|cffffd100*|r " or "") .. shown,
        body = who,
        meta = meta,
        badge = badge,
        badgeColor = badgeColor,
        icon = TP.Util and TP.Util.ItemIcon(c.item),
        tipTitle = shown,
        tipItem = c.item,
        tipBody = (c.note and c.note ~= "" and c.note .. "\n" or "")
          .. "Requester: "
          .. TP.ShortName(c.requester)
          .. (c.crafter and ("\nCrafter: " .. TP.ShortName(c.crafter)) or "")
          .. (ago ~= "" and ("\nPosted " .. ago) or "")
          .. (c.pinned and "\nPinned to top" or "")
          .. (stale and "\nStale - consider canceling or Say" or ""),
        btn = slots.label,
        onClick = slots.handler,
        btn2 = slots.label2,
        onClick2 = slots.handler2,
        btn3 = slots.label3,
        onClick3 = slots.handler3,
      })
    end
  end
  if not any then
    local openN = 0
    for _, c in ipairs((TP.Craft and TP.Craft.List and TP.Craft.List()) or {}) do
      if c.status == "open" or (c.status == "claimed" and involvesMe("craft", c, me)) then
        openN = openN + 1
      end
    end
    addCard({
      title = openN == 0 and "No crafts on your board" or "No matches",
      body = openN == 0 and "Request a craft above - guild crafters will see it here."
        or "Nothing matches this filter. Try Open or Claimed.",
      btn = "Open",
      onClick = function()
        filters.craft = "open"
        filters.craftQuery = ""
        TP.UI.Refresh()
      end,
      btn2 = "Claimed",
      onClick2 = function()
        filters.craft = "claimed"
        filters.craftQuery = ""
        TP.UI.Refresh()
      end,
    })
  end
  finish()
end


local function renderTrade()
  reset()
  local p = profile()
  addPageHeader("Trade", "List BoEs and mats - claim when you want to buy.")
  if p.tradePolicy and p.tradePolicy ~= "" then
    addText(p.tradePolicy, "GameFontDisableSmall", MUTED)
  end

  addSection("List")
  local itemPick = getPick("tradeItem", 180, "Pick item...")
  if not itemPick.value then
    setPick("tradeItem", nil, "Pick item...")
  end
  itemPick:ClearAllPoints()
  itemPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  itemPick:SetScript("OnClick", function(self)
    openPicker(self, "Item", tradeItemOptions(), function(value, label)
      if value == "__other__" then
        setPick("tradeItem", "__other__", "Other...")
        local other = getEdit("tradeOther", 180)
        other:ClearAllPoints()
        other:SetPoint("TOPLEFT", itemPick, "BOTTOMLEFT", 0, -6)
        other:Show()
        other.edit:SetText("")
        other.edit:SetFocus()
      else
        setPick("tradeItem", value, label)
        if editBoxes.tradeOther then
          editBoxes.tradeOther:Hide()
        end
      end
    end)
  end)
  itemPick:Show()
  if picks.tradeItem and picks.tradeItem.value == "__other__" then
    local other = getEdit("tradeOther", 180)
    other:ClearAllPoints()
    other:SetPoint("TOPLEFT", itemPick, "BOTTOMLEFT", 0, -6)
    other:Show()
  end

  local pricePick = getPick("tradePrice", 120, "Free to guild")
  if not pricePick.value then
    setPick("tradePrice", "Free to guild", "Free to guild")
  end
  pricePick:ClearAllPoints()
  pricePick:SetPoint("LEFT", itemPick, "RIGHT", 8, 0)
  pricePick:SetScript("OnClick", function(self)
    openPicker(self, "Price", priceOptions(), function(value, label)
      setPick("tradePrice", value, label)
    end)
  end)
  pricePick:Show()

  local delPick = getPick("tradeDelivery", 80, "Meet")
  if not delPick.value then
    setPick("tradeDelivery", "Meet", "Meet")
  end
  delPick:ClearAllPoints()
  delPick:SetPoint("LEFT", pricePick, "RIGHT", 8, 0)
  delPick:SetScript("OnClick", function(self)
    openPicker(self, "Delivery", {
      { label = "Meet", value = "Meet" },
      { label = "Mail", value = "Mail" },
      { label = "COD", value = "COD" },
    }, function(value, label)
      setPick("tradeDelivery", value, label)
    end)
  end)
  delPick:Show()

  local listBtn = btn("tradeList", "List", 64)
  listBtn:ClearAllPoints()
  listBtn:SetPoint("LEFT", delPick, "RIGHT", 8, 0)
  listBtn:SetScript("OnClick", function()
    local item = picks.tradeItem and picks.tradeItem.value
    if item == "__other__" then
      item = editBoxes.tradeOther and editBoxes.tradeOther.edit:GetText() or ""
    end
    local price = (picks.tradePrice and picks.tradePrice.value) or "Free to guild"
    local delivery = (picks.tradeDelivery and picks.tradeDelivery.value) or "Meet"
    local note = editBoxes.tradeNote and editBoxes.tradeNote.edit:GetText() or ""
    if not item or item == "" then
      TP.Print("Pick an item from the list (or Other... / shift-click a link).")
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast("Pick an item first", 2.5)
      end
      return
    end
    TP.Trade.Post(item, price, note, delivery)
    setPick("tradeItem", nil, "Pick item...")
    setPick("tradePrice", "Free to guild", "Free to guild")
    setPick("tradeDelivery", "Meet", "Meet")
    if editBoxes.tradeOther then
      editBoxes.tradeOther:Hide()
    end
    if editBoxes.tradeNote then
      editBoxes.tradeNote.edit:SetText("")
    end
  end)
  listBtn:Show()
  bump(34)

  addText("Note (optional)", "GameFontDisableSmall", MUTED)
  local tradeNote = getEdit("tradeNote", 360)
  tradeNote:ClearAllPoints()
  tradeNote:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  tradeNote:Show()
  bump(30)
  addText("Delivery: Meet in world - Mail - COD", "GameFontDisableSmall", MUTED)

  addSection("Board")
  addText(
    "Open shows open listings plus trades you claimed. Claimed = only yours in progress.",
    "GameFontDisableSmall",
    MUTED
  )
  addFilterRow("trade", {
    { "open", "Open" },
    { "claimed", "Claimed" },
    { "free", "Free" },
    { "mine", "Mine" },
    { "stale", "Stale" },
    { "all", "All" },
  })

  local me = TP.PlayerKey()
  local onlineMap = (TP.Roster and TP.Roster.OnlineMap and TP.Roster.OnlineMap()) or {}
  local any = false
  local myClaimedN = 0
  for _, t in ipairs((TP.Trade and TP.Trade.List and TP.Trade.List()) or {}) do
    if t.status == "claimed" and involvesMe("trade", t, me) then
      myClaimedN = myClaimedN + 1
    end
  end
  if myClaimedN > 0 and (filters.trade or "open") == "open" then
    addText(
      myClaimedN .. " claimed by you - Done when finished, Release to reopen.",
      "GameFontHighlightSmall",
      WARN
    )
  end
  for _, t in ipairs(sortedBoard("trade", TP.Trade.List(), me)) do
    if passesFilter("trade", t, me) then
      any = true
      local slots = {}
      local mine = involvesMe("trade", t, me)
      if t.status == "open" then
        if not samePlayer(t.seller, me) then
          assignAction(slots, "Claim", function()
            TP.Trade.Claim(t.id)
          end)
        end
        if samePlayer(t.seller, me) or TP.IsOfficer() then
          assignAction(slots, "Cancel", function()
            TP.Util.Confirm("Remove this trade listing?", function()
              TP.Trade.Cancel(t.id)
            end)
          end)
        end
        if samePlayer(t.seller, me) then
          assignAction(slots, "Say", function()
            local shown = (TP.Util and TP.Util.PlainItemName(t.item)) or t.item
            local delivery = (TP.Trade and TP.Trade.NormalizeDelivery and TP.Trade.NormalizeDelivery(t.delivery))
              or t.delivery
              or "Meet"
            TP.Roster.Announce(
              string.format(
                "[Pactboard] Trade: %s (%s - %s) - /pact trade",
                shown,
                tostring(t.price or ""),
                delivery
              )
            )
          end)
        end
      elseif t.status == "claimed" then
        assignAction(slots, "Done", function()
          local shown = (TP.Util and TP.Util.PlainItemName(t.item)) or t.item
          TP.Util.Confirm("Mark trade done? Awards Week life points for " .. tostring(shown) .. ".", function()
            TP.Trade.Complete(t.id)
          end)
        end)
        if samePlayer(t.buyer, me) or TP.IsOfficer() then
          assignAction(slots, "Release", function()
            TP.Util.Confirm("Release this claim back to Open?", function()
              TP.Trade.Release(t.id)
            end)
          end)
        end
      end
      if TP.Trade.CanPin and TP.Trade.CanPin(t) then
        assignAction(slots, t.pinned and "Unpin" or "Pin", function()
          TP.Trade.TogglePin(t.id)
        end)
      end
      local whisperTarget = not samePlayer(t.seller, me) and t.seller or t.buyer
      if whisperTarget then
        assignAction(slots, "Whisper", function()
          TP.Roster.Whisper(whisperTarget)
        end)
      end
      local shown = (TP.Util and TP.Util.PlainItemName(t.item)) or t.item
      local sellOn = TP.Roster and TP.Roster.MapOnline and TP.Roster.MapOnline(onlineMap, t.seller)
      local who = ((TP.Roster and TP.Roster.Colored and TP.Roster.Colored(t.seller)) or TP.ShortName(t.seller))
        .. (sellOn and " (on)" or "")
      if t.buyer then
        local bOn = TP.Roster and TP.Roster.MapOnline and TP.Roster.MapOnline(onlineMap, t.buyer)
        who = who
          .. " > "
          .. ((TP.Roster and TP.Roster.Colored and TP.Roster.Colored(t.buyer)) or TP.ShortName(t.buyer))
          .. (bOn and " (on)" or "")
      end
      local delivery = (TP.Trade and TP.Trade.NormalizeDelivery and TP.Trade.NormalizeDelivery(t.delivery))
        or t.delivery
        or "Meet"
      who = who .. " - " .. delivery
      if t.note and t.note ~= "" then
        who = who .. "\n" .. t.note
      end
      local ago = TP.Util and TP.Util.RelativeTime(t.created) or ""
      local stale = TP.Util and TP.Util.IsStale(t.created, t.status)
      local priceLower = tostring(t.price or ""):lower()
      local isFree = priceLower == "" or priceLower:find("free", 1, true) ~= nil
      local meta = tostring(t.price or "")
        .. (t.pinned and " - pinned" or "")
        .. (ago ~= "" and (" - " .. ago) or "")
      local badge = t.pinned and "PIN"
        or (stale and "STALE")
        or (t.status == "claimed" and mine and (samePlayer(t.buyer, me) and "YOURS" or "CLAIMED"))
        or (isFree and t.status == "open" and "FREE")
        or (t.status == "open" and mine and "YOURS")
        or string.upper(t.status or "?")
      local badgeColor = t.pinned and GOLD
        or (isFree and t.status == "open" and GOOD)
        or (stale and WARN or (t.status == "open" and GOOD or WARN))
      addCard({
        title = (t.pinned and "|cffffd100*|r " or "")
          .. (isFree and t.status == "open" and "|cff55d46a" or "")
          .. shown
          .. (isFree and t.status == "open" and "|r" or ""),
        body = who,
        meta = meta,
        badge = badge,
        badgeColor = badgeColor,
        icon = TP.Util and TP.Util.ItemIcon(t.item),
        tipTitle = shown,
        tipItem = t.item,
        tipBody = "Seller: "
          .. TP.ShortName(t.seller)
          .. "\nPrice: "
          .. tostring(t.price)
          .. "\nDelivery: "
          .. delivery
          .. (t.note and t.note ~= "" and ("\n" .. t.note) or "")
          .. (ago ~= "" and ("\nListed " .. ago) or "")
          .. (t.pinned and "\nPinned to top" or "")
          .. (stale and "\nStale - cancel or Say" or ""),
        btn = slots.label,
        onClick = slots.handler,
        btn2 = slots.label2,
        onClick2 = slots.handler2,
        btn3 = slots.label3,
        onClick3 = slots.handler3,
      })
    end
  end
  if not any then
    local openN = 0
    for _, t in ipairs((TP.Trade and TP.Trade.List and TP.Trade.List()) or {}) do
      if t.status == "open" or (t.status == "claimed" and involvesMe("trade", t, me)) then
        openN = openN + 1
      end
    end
    addCard({
      title = openN == 0 and "No trades on your board" or "No matches",
      body = openN == 0 and "List a BoE or mats above - Free to guild is always welcome."
        or "Nothing matches this filter. Try Open or Claimed.",
      btn = "Open",
      onClick = function()
        filters.trade = "open"
        filters.tradeQuery = ""
        TP.UI.Refresh()
      end,
      btn2 = "Claimed",
      onClick2 = function()
        filters.trade = "claimed"
        filters.tradeQuery = ""
        TP.UI.Refresh()
      end,
    })
  end
  finish()
end


local function renderLayer()
  reset()
  addPageHeader("Layer", "Forever hides layer IDs. Swap by party invite from a guildmate on another layer.")

  local hostOn = not TP.Layer or not TP.Layer.IsHost or TP.Layer.IsHost()
  local autoLeave = not TP.Layer or not TP.Layer.AutoLeaveOn or TP.Layer.AutoLeaveOn()
  local leaveDelay = (TP.Layer and TP.Layer.LeaveDelay and TP.Layer.LeaveDelay()) or 15
  local leavePending = TP.Layer and TP.Layer.LeavePending and TP.Layer.LeavePending()
  local myLayer = TP.Layer and TP.Layer.MyOpen and TP.Layer.MyOpen()

  if leavePending then
    addCard({
      title = "Leaving party soon",
      body = "Auto-leave is counting down (~"
        .. leaveDelay
        .. "s). Leave now if the swap stuck, or Stay to keep the group.",
      badge = "LEAVE",
      badgeColor = WARN,
      btn = "Leave now",
      onClick = function()
        if TP.Layer and TP.Layer.LeaveNow then
          TP.Layer.LeaveNow()
        end
      end,
      btn2 = "Stay",
      onClick2 = function()
        if TP.Layer and TP.Layer.CancelLeave then
          TP.Layer.CancelLeave()
        end
      end,
    })
  end

  addSection("Your ask")
  if myLayer then
    local waitBody = "Zone: "
      .. (myLayer.zone or "?")
      .. "\nAccept the party invite when a host sends it."
    if myLayer.status == "invited" then
      waitBody = waitBody
        .. "\nInvite marked - "
        .. (autoLeave and ("leaving party ~" .. leaveDelay .. "s after you join.") or "leave the party when ready.")
    elseif autoLeave then
      waitBody = waitBody .. "\nAuto-leave is ON (~" .. leaveDelay .. "s after you accept)."
    else
      waitBody = waitBody .. "\nAuto-leave is OFF - leave the party yourself after the swap."
    end
    addCard({
      title = myLayer.status == "invited" and "Invite coming - waiting" or "You asked - waiting",
      body = waitBody,
      badge = myLayer.status == "invited" and "JOIN" or "ASK",
      badgeColor = WARN,
      btn = leavePending and "Leave now" or "Cancel",
      onClick = function()
        if leavePending and TP.Layer and TP.Layer.LeaveNow then
          TP.Layer.LeaveNow()
        elseif TP.Layer and TP.Layer.Cancel then
          TP.Layer.Cancel(myLayer.id)
        end
      end,
      btn2 = leavePending and "Stay" or nil,
      onClick2 = leavePending and function()
        if TP.Layer and TP.Layer.CancelLeave then
          TP.Layer.CancelLeave()
        end
      end or nil,
    })
  else
    addCard({
      title = "Need a different layer?",
      body = "Ask the guild. A host Invites you to their party (their layer)."
        .. (
          autoLeave and ("\nAfter you accept, Pactboard leaves the party in ~" .. leaveDelay .. "s.")
          or "\nTurn on Layer leave in Prefs to auto-leave after."
        ),
      badge = "SWAP",
      badgeColor = GOLD,
      btn = "Ask guild",
      onClick = function()
        if TP.Layer and TP.Layer.Ask then
          TP.Layer.Ask()
        end
      end,
      btn2 = "Cancel ask",
      onClick2 = function()
        if TP.Layer and TP.Layer.Cancel then
          TP.Layer.Cancel()
        end
      end,
    })
  end

  addSection("Host invites")
  addText(
    hostOn and "You are hosting - Invite guildmates who ask."
      or "Hosting is OFF - turn it on below to see Invite buttons.",
    "GameFontDisableSmall",
    MUTED
  )
  local layerReqs = (TP.Layer and TP.Layer.ListOpen and TP.Layer.ListOpen()) or {}
  local meKey = TP.PlayerKey and TP.PlayerKey()
  local meFold = meKey and TP.FoldName and TP.FoldName(meKey) or ""
  local shownHost = 0
  for _, req in ipairs(layerReqs) do
    local reqFold = req.requester and TP.FoldName and TP.FoldName(req.requester) or ""
    if reqFold == "" or reqFold ~= meFold then
      shownHost = shownHost + 1
      local who = req.requester
      local rid = req.id
      addCard({
        title = TP.ShortName(who) .. " needs a layer",
        body = "From "
          .. (req.zone or "?")
          .. ((req.note and req.note ~= "") and (" - " .. req.note) or "")
          .. "\nInvite them to your party (your layer).",
        badge = "HOST",
        badgeColor = GOOD,
        btn = hostOn and "Invite" or "Host off",
        onClick = function()
          if not hostOn then
            if TP.Settings then
              TP.Settings.Set("layerHost", true)
            end
            return
          end
          if TP.Layer and TP.Layer.Invite then
            TP.Layer.Invite(rid)
          end
        end,
        btn2 = "Whisper",
        onClick2 = function()
          if TP.Roster and TP.Roster.Whisper then
            TP.Roster.Whisper(who, "I can layer-invite you - accept the party invite.")
          end
        end,
      })
    end
  end
  if shownHost == 0 then
    addEmpty(
      "No open asks",
      "When a guildmate needs a layer, their request shows here with Invite.",
      { badge = "QUIET" }
    )
  end

  addSection("Quick prefs")
  local hostBtn = btn(
    "layerTabHost",
    hostOn and "Host: ON" or "Host: OFF",
    110
  )
  hostBtn:ClearAllPoints()
  hostBtn:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  hostBtn:SetScript("OnClick", function()
    if TP.Settings then
      TP.Settings.Toggle("layerHost")
    end
  end)
  hostBtn:Show()
  local leaveBtn = btn(
    "layerTabLeave",
    autoLeave and "Leave: ON" or "Leave: OFF",
    110
  )
  leaveBtn:ClearAllPoints()
  leaveBtn:SetPoint("LEFT", hostBtn, "RIGHT", 8, 0)
  leaveBtn:SetScript("OnClick", function()
    if TP.Settings then
      TP.Settings.Toggle("layerAutoLeave")
    end
  end)
  leaveBtn:Show()
  local delayBtn = btn("layerTabDelay", "Delay: " .. leaveDelay .. "s", 110)
  delayBtn:ClearAllPoints()
  delayBtn:SetPoint("LEFT", leaveBtn, "RIGHT", 8, 0)
  delayBtn:SetScript("OnClick", function()
    if TP.Layer and TP.Layer.CycleLeaveDelay then
      TP.Layer.CycleLeaveDelay()
    end
  end)
  delayBtn:Show()
  local chatOn = not TP.Settings or TP.Settings.Get("layerAnnounce") ~= false
  local chatBtn = btn(
    "layerTabChat",
    chatOn and "Chat: ON" or "Chat: OFF",
    110
  )
  chatBtn:ClearAllPoints()
  chatBtn:SetPoint("LEFT", delayBtn, "RIGHT", 8, 0)
  chatBtn:SetScript("OnClick", function()
    if TP.Settings then
      TP.Settings.Toggle("layerAnnounce")
    end
  end)
  chatBtn:Show()
  bump(28)
  addText(
    "Host = Invites. Leave = auto Leave Party after accept. Delay = 8/15/20s. Chat = guild announce.",
    "GameFontDisableSmall",
    MUTED
  )
  addText("/pact layer  -  /pact layer cancel  -  key 6", "GameFontDisableSmall", MUTED)
  finish()
end

local function renderGroups()
  reset()
  addPageHeader("Group", "LFM need players - LFG need a group. Dungeons, quests, open world.")

  addSection("Post")
  local curKind = picks.grpKind and picks.grpKind.value or "dungeon"
  local curMode = picks.grpMode and picks.grpMode.value or "lfm"
  local curRole = picks.grpRole and picks.grpRole.value or "Any"

  -- Row: Kind + Mode
  addText("Kind / mode", "GameFontDisableSmall", MUTED)
  local kindPick = getPick("grpKind", 110, "Dungeon")
  setPick(
    "grpKind",
    curKind,
    curKind == "quest" and "Quest" or (curKind == "open" and "Open" or "Dungeon")
  )
  kindPick:ClearAllPoints()
  kindPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  kindPick:SetScript("OnClick", function(self)
    openPicker(self, "Kind", {
      { label = "Dungeon", value = "dungeon" },
      { label = "Quest", value = "quest" },
      { label = "Open world", value = "open" },
    }, function(value, label)
      setPick("grpKind", value, label)
      setPick("grpActivity", nil, "Pick activity...")
      TP.UI.Refresh()
    end)
  end)
  kindPick:Show()

  local modePick = getPick("grpMode", 90, "LFM")
  setPick("grpMode", curMode, curMode == "lfg" and "LFG" or "LFM")
  modePick:ClearAllPoints()
  modePick:SetPoint("LEFT", kindPick, "RIGHT", 10, 0)
  modePick:SetScript("OnClick", function(self)
    openPicker(self, "Mode", {
      { label = "LFM - need players", value = "lfm" },
      { label = "LFG - need a group", value = "lfg" },
    }, function(value, label)
      setPick("grpMode", value, value == "lfg" and "LFG" or "LFM")
      TP.UI.Refresh()
    end)
  end)
  modePick:Show()
  bump(32)

  -- Row: Activity
  addText("Activity", "GameFontDisableSmall", MUTED)
  local actPick = getPick("grpActivity", 260, "Pick activity...")
  if not actPick.value then
    setPick("grpActivity", nil, "Pick activity...")
  end
  actPick:ClearAllPoints()
  actPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  actPick:SetScript("OnClick", function(self)
    local opts = {}
    for _, name in ipairs(TP.Groups.ActivityOptions(curKind) or {}) do
      table.insert(opts, { label = name, value = name })
    end
    table.insert(opts, { label = "Other...", value = "__other__" })
    openPicker(self, "Activity", opts, function(value, label)
      if value == "__other__" then
        setPick("grpActivity", "__other__", "Other...")
      else
        setPick("grpActivity", value, label)
        if editBoxes.grpOther then
          editBoxes.grpOther:Hide()
        end
      end
      TP.UI.Refresh()
    end)
  end)
  actPick:Show()
  bump(30)
  if picks.grpActivity and picks.grpActivity.value == "__other__" then
    addText("Custom activity", "GameFontDisableSmall", MUTED)
    local other = getEdit("grpOther", 260)
    other:ClearAllPoints()
    other:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
    other:Show()
    bump(32)
  elseif editBoxes.grpOther then
    editBoxes.grpOther:Hide()
  end

  -- Row: Role (own line)
  addText(curMode == "lfg" and "Your role" or "Role focus", "GameFontDisableSmall", MUTED)
  local rolePick = getPick("grpRole", 100, "Any")
  setPick("grpRole", curRole, curRole)
  rolePick:ClearAllPoints()
  rolePick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  rolePick:SetScript("OnClick", function(self)
    openPicker(self, curMode == "lfg" and "I am" or "Need mostly", {
      { label = "Tank", value = "Tank" },
      { label = "Heal", value = "Heal" },
      { label = "DPS", value = "DPS" },
      { label = "Any", value = "Any" },
    }, function(value, label)
      setPick("grpRole", value, label)
    end)
  end)
  rolePick:Show()
  bump(32)

  -- Row: Role caps (LFM) - Tank / Heal / DPS counts
  if editBoxes.grpNeed then
    editBoxes.grpNeed:Hide()
  end
  local defT, defH, defD = TP.Groups.DefaultNeeds(curKind, curMode)
  local curNeedT = picks.grpNeedT and picks.grpNeedT.value
  local curNeedH = picks.grpNeedH and picks.grpNeedH.value
  local curNeedD = picks.grpNeedD and picks.grpNeedD.value
  if curNeedT == nil then
    curNeedT = defT
  end
  if curNeedH == nil then
    curNeedH = defH
  end
  if curNeedD == nil then
    curNeedD = defD
  end
  if curMode == "lfm" then
    addText("Need slots (Tank / Heal / DPS)", "GameFontDisableSmall", MUTED)
    local function needPick(key, label, cur, maxN, xOff)
      local p = getPick(key, 72, label .. " " .. tostring(cur))
      setPick(key, cur, label .. " " .. tostring(cur))
      p:ClearAllPoints()
      p:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X + (xOff or 0), y())
      p:SetScript("OnClick", function(self)
        local opts = {}
        for n = 0, maxN do
          table.insert(opts, { label = label .. " " .. n, value = n })
        end
        openPicker(self, label, opts, function(value, lab)
          setPick(key, value, lab)
        end)
      end)
      p:Show()
      return p
    end
    needPick("grpNeedT", "Tank", curNeedT, 2, 0)
    needPick("grpNeedH", "Heal", curNeedH, 2, 82)
    needPick("grpNeedD", "DPS", curNeedD, 5, 164)
    bump(32)
  else
    if picks.grpNeedT then
      picks.grpNeedT:Hide()
    end
    if picks.grpNeedH then
      picks.grpNeedH:Hide()
    end
    if picks.grpNeedD then
      picks.grpNeedD:Hide()
    end
  end

  -- Row: Note
  addText("Note (optional)", "GameFontDisableSmall", MUTED)
  local grpNote = getEdit("grpNote", 360)
  grpNote:ClearAllPoints()
  grpNote:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  grpNote:Show()
  bump(32)

  -- Row: Post
  local post = btn("grpPost", "Post", 70)
  post:ClearAllPoints()
  post:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  post:SetScript("OnClick", function()
    local activity = picks.grpActivity and picks.grpActivity.value
    if activity == "__other__" then
      activity = editBoxes.grpOther and editBoxes.grpOther.edit:GetText() or ""
    end
    local note = editBoxes.grpNote and editBoxes.grpNote.edit:GetText() or ""
    local nt = (picks.grpNeedT and picks.grpNeedT.value) or defT
    local nh = (picks.grpNeedH and picks.grpNeedH.value) or defH
    local nd = (picks.grpNeedD and picks.grpNeedD.value) or defD
    TP.Groups.Post({
      kind = curKind,
      mode = curMode,
      activity = activity,
      role = curRole,
      needTank = nt,
      needHeal = nh,
      needDps = nd,
      note = note,
    })
    setPick("grpActivity", nil, "Pick activity...")
    if editBoxes.grpOther then
      editBoxes.grpOther:Hide()
    end
    if editBoxes.grpNote then
      editBoxes.grpNote.edit:SetText("")
    end
  end)
  post:Show()
  bump(30)
  addText(
    "Auto-closes after 2h, or ~10m after you go offline - Join fills Tank/Heal/DPS slots",
    "GameFontDisableSmall",
    MUTED
  )

  addSection("Board")
  -- Kind filters
  local kx = CONTENT_X
  local ky = y()
  for _, item in ipairs({
    { "all", "All" },
    { "dungeon", "Dungeon" },
    { "quest", "Quest" },
    { "open", "Open" },
  }) do
    local id, label = item[1], item[2]
    local active = (filters.groupsKind or "all") == id
    local shown = active and ("[" .. label .. "]") or label
    local bw = math.max(78, fitBtnWidth(shown))
    local b = btn("gfilt_k_" .. id, shown, bw)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", kx, ky)
    b:SetScript("OnClick", function()
      filters.groupsKind = id
      TP.UI.Refresh()
    end)
    local fs = b.GetFontString and b:GetFontString()
    if fs then
      fs:SetTextColor(active and GOLD[1] or CREAM[1], active and GOLD[2] or CREAM[2], active and GOLD[3] or CREAM[3])
    end
    b:Show()
    kx = kx + bw + 6
  end
  bump(30)
  kx = CONTENT_X
  ky = y()
  for _, item in ipairs({
    { "all", "All modes" },
    { "lfm", "LFM" },
    { "lfg", "LFG" },
  }) do
    local id, label = item[1], item[2]
    local active = (filters.groupsMode or "all") == id
    local shown = active and ("[" .. label .. "]") or label
    local bw = math.max(90, fitBtnWidth(shown))
    local b = btn("gfilt_m_" .. id, shown, bw)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", kx, ky)
    b:SetScript("OnClick", function()
      filters.groupsMode = id
      TP.UI.Refresh()
    end)
    local fs = b.GetFontString and b:GetFontString()
    if fs then
      fs:SetTextColor(active and GOLD[1] or CREAM[1], active and GOLD[2] or CREAM[2], active and GOLD[3] or CREAM[3])
    end
    b:Show()
    kx = kx + bw + 6
  end
  bump(32)

  local me = TP.PlayerKey()
  local list = TP.Groups.List({
    openOnly = true,
    kind = filters.groupsKind or "all",
    mode = filters.groupsMode or "all",
  })
  local onlineMap = (TP.Roster and TP.Roster.OnlineMap and TP.Roster.OnlineMap()) or {}
  if #list == 0 then
    addCard({
      title = "No open groups",
      body = "Fill the form above and hit Post - dungeon, quest, or open world.",
      badge = "QUIET",
      badgeColor = MUTED,
      btn = "Tip",
      onClick = function()
        TP.Print("Group tab: pick LFM or LFG, set activity, then Post.")
      end,
    })
  else
    for _, g in ipairs(list) do
      local isMine = me and g.poster == me
      local isOn = TP.Roster and TP.Roster.MapOnline and TP.Roster.MapOnline(onlineMap, g.poster)
      local who = (TP.Roster and TP.Roster.Colored and TP.Roster.Colored(g.poster)) or TP.ShortName(g.poster)
      local ago = TP.Util and TP.Util.RelativeTime(g.created) or ""
      local body = who .. (isOn and " (on)" or "")
      if g.mode == "lfg" then
        body = body .. "\nAs " .. (g.role or "Any")
      else
        local slots = TP.Groups.SlotsLine and TP.Groups.SlotsLine(g) or ""
        body = body .. "\n" .. (slots ~= "" and slots or (g.need ~= "" and ("Need " .. g.need) or ""))
        local joined = TP.Groups.JoinedLine and TP.Groups.JoinedLine(g) or ""
        if joined ~= "" then
          body = body .. "\nJoined: " .. joined
        end
      end
      if g.note and g.note ~= "" then
        body = body .. "\n" .. g.note
      end
      local cardOpts = {
        title = string.format(
          "%s - %s - %s",
          TP.Groups.ModeLabel(g.mode),
          TP.Groups.KindLabel(g.kind),
          g.activity or "?"
        ),
        body = body,
        meta = ago ~= "" and ago or nil,
        badge = isMine and "YOU" or (isOn and "ON" or "OFF"),
        badgeColor = isMine and GOLD or (isOn and GOOD or MUTED),
        tipTitle = g.activity,
        tipBody = TP.Groups.Summary(g) .. (g.note ~= "" and ("\n" .. g.note) or ""),
      }
      local iJoined = TP.Groups.FindJoin and TP.Groups.FindJoin(g, me)
      if isMine then
        cardOpts.btn = "Close"
        cardOpts.onClick = function()
          TP.Groups.Close(g.id, "closed")
        end
        if g.mode == "lfm" and TP.Groups.Filled and TP.Groups.Filled(g) > 0 then
          cardOpts.btn2 = "Invite+"
          cardOpts.onClick2 = function()
            TP.Groups.InviteJoined(g.id)
          end
        end
      elseif g.mode == "lfm" then
        if iJoined then
          cardOpts.btn = "Leave"
          cardOpts.onClick = function()
            TP.Groups.Leave(g.id)
          end
        else
          cardOpts.btn = "Join"
          cardOpts.onClick = function(self)
            local opts = {}
            for _, role in ipairs({ "Tank", "Heal", "DPS" }) do
              local open = TP.Groups.SlotsOpen and TP.Groups.SlotsOpen(g, role) or 0
              if open > 0 then
                table.insert(opts, { label = role .. " (" .. open .. " open)", value = role })
              end
            end
            if #opts == 0 then
              TP.Print("No open slots on this listing.")
              return
            end
            openPicker(self, "Join as", opts, function(value)
              TP.Groups.Join(g.id, value)
            end)
          end
        end
        cardOpts.btn2 = "Whisper"
        cardOpts.onClick2 = function()
          TP.Groups.Whisper(g.id)
        end
      else
        cardOpts.btn = "Whisper"
        cardOpts.onClick = function()
          TP.Groups.Whisper(g.id)
        end
        cardOpts.btn2 = "Invite"
        cardOpts.onClick2 = function()
          TP.Groups.Invite(g.id)
        end
      end
      addCard(cardOpts)
    end
  end
  finish()
end

local function renderRecruit()
  reset()
  addPageHeader("Recruit", "Paste a zone-themed guild invite into chat, then press Enter.")

  local cur = TP.Recruit and TP.Recruit.CurrentZoneName and TP.Recruit.CurrentZoneName()
  addCard({
    title = cur and ("Here: " .. cur) or "Current zone",
    body = cur and "Paste a line themed to where you're standing."
      or "Zone unknown - pick a button below.",
    badge = cur and "NOW" or "?",
    badgeColor = cur and GOOD or MUTED,
    btn = "Paste here",
    onClick = function()
      if TP.Recruit and TP.Recruit.PasteCurrent then
        TP.Recruit.PasteCurrent()
      end
    end,
    btn2 = "Generic",
    onClick2 = function()
      if TP.Recruit and TP.Recruit.PasteGeneric then
        TP.Recruit.PasteGeneric()
      end
    end,
  })

  local search = getEdit("recruit_search", 240)
  search:ClearAllPoints()
  search:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  search:Show()
  search.edit:SetText(filters.recruitQuery or "")
  if not search._pactRecruitSearch then
    search._pactRecruitSearch = true
    search.edit:SetScript("OnTextChanged", function(self, user)
      if user then
        filters.recruitQuery = self:GetText() or ""
        scheduleSearchRefresh()
      end
    end)
  end
  bump(30)

  local q = (filters.recruitQuery or ""):lower()
  local sections = (TP.Recruit and TP.Recruit.Sections and TP.Recruit.Sections()) or {}
  local any = false
  for _, sec in ipairs(sections) do
    local rows = {}
    for _, row in ipairs(sec.rows or {}) do
      local zone, hook = row[1], row[2]
      if q == "" or zone:lower():find(q, 1, true) or tostring(hook):lower():find(q, 1, true) then
        table.insert(rows, row)
      end
    end
    if #rows > 0 then
      any = true
      addSection(sec.region or "Zones")
      for _, row in ipairs(rows) do
        local zone = row[1]
        local tip = row[2]
        local here = cur and zone:lower() == cur:lower()
        addCard({
          title = zone,
          body = tostring(tip or ""):gsub("<guild>", (profile().guildName or "Mercenary Pact")),
          badge = here and "HERE" or "SAY",
          badgeColor = here and GOOD or GOLD,
          btn = "Paste",
          onClick = function()
            if TP.Recruit and TP.Recruit.Paste then
              TP.Recruit.Paste(zone)
            end
          end,
        })
      end
    end
  end
  if not any then
    addCard({
      title = "No zones match",
      body = q ~= "" and ("Nothing for \"" .. q .. "\". Clear search to see all zones.")
        or "Recruit pitches are missing from the profile.",
      badge = "?",
      badgeColor = MUTED,
      btn = q ~= "" and "Clear" or nil,
      onClick = q ~= "" and function()
        filters.recruitQuery = ""
        TP.UI.Refresh()
      end or nil,
    })
  end
  finish()
end

local function renderWeek()
  reset()
  if TP.Roster and TP.Roster.Request then
    TP.Roster.Request(false)
  end
  local selfProg = TP.Ranks.Progress(TP.PlayerKey())
  local selfKey = TP.PersonKeyForPlayer(TP.PlayerKey())
  local weekPts = TP.db.week.scores[selfKey] or 0
  addPageHeader("Ranks - week " .. TP.Week.Id(), "Help guildmates -> earn life points -> climb the ladder.")

  local explain = (TP.Ranks.ExplainNext and TP.Ranks.ExplainNext(selfProg))
    or (selfProg.next and ("Next: " .. selfProg.next.name) or "Top of the ladder")
  local guildRankName = TP.Roster and TP.Roster.GuildRank and select(1, TP.Roster.GuildRank(TP.PlayerKey()))
  local tenure = (TP.Members and TP.Members.FormatTenure and TP.Members.FormatTenure(selfKey)) or nil
  local youBody = string.format(
    "This week: %d points - Life total: %d%s\n%s",
    weekPts,
    selfProg.score or 0,
    tenure and (" - " .. tenure) or "",
    explain
  )
  if guildRankName then
    youBody = youBody .. "\nIn-game guild rank: " .. guildRankName
  end
  addCard({
    title = "You - " .. (selfProg.current and selfProg.current.name or "?"),
    body = youBody,
    badge = "YOU",
    badgeColor = GOLD,
    pct = selfProg.next and selfProg.pct or 1,
    tipTitle = "Your progress",
    tipBody = explain .. (guildRankName and ("\nGuild: " .. guildRankName) or ""),
  })

  addText(
    "Life points = crafts and trades finished for the guild. Days = how long you've been tracked here.",
    "GameFontDisableSmall",
    MUTED
  )

  local ladderLines = {}
  for _, r in ipairs(TP.Ranks.List()) do
    if TP.Ranks.ExplainRank then
      table.insert(ladderLines, TP.Ranks.ExplainRank(r, selfProg.current and selfProg.current.id))
    else
      table.insert(ladderLines, r.name)
    end
  end
  addCard({
    title = "Rank path",
    body = table.concat(ladderLines, "\n"),
  })

  if TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact()) then
    local candidates = TP.Ranks.PromotionCandidates()
    addSection("Officer: in-game promotes")
    if #candidates == 0 then
      addText("Nobody waiting with gates met and guild rank still behind.", "GameFontDisableSmall", MUTED)
    else
      local shown = 0
      for _, cand in ipairs(candidates) do
        shown = shown + 1
        if shown > 5 then
          addText("+" .. (#candidates - 5) .. " more - Lead -> Needs attention", "GameFontDisableSmall", MUTED)
          break
        end
        local person = cand.personKey
        addCard({
          title = TP.ShortName(person) .. " -> " .. cand.current.name,
          body = (cand.score or 0) .. " life - guild rank still behind",
          badge = "READY",
          btn = "Promote",
          onClick = function()
            TP.Ranks.PromoteToEarned(person)
          end,
        })
      end
    end
  end

  addSection("This week's standings")
  local scores = TP.Week.Scores()
  local onlineMap = (TP.Roster and TP.Roster.OnlineMap and TP.Roster.OnlineMap()) or {}
  if #scores == 0 then
    addCard({
      title = "No points yet",
      body = "Finish a craft or trade for a guildmate to appear on the standings.",
      badge = "GO",
      badgeColor = WARN,
      btn = "Craft",
      onClick = function()
        TP.UI.ShowTab("craft")
      end,
      btn2 = "Trade",
      onClick2 = function()
        TP.UI.ShowTab("trade")
      end,
    })
  else
    local pageSize = 8
    local pageCount = math.max(1, math.ceil(#scores / pageSize))
    local page = math.max(1, math.min(pageCount, tonumber(filters.weekPage) or 1))
    filters.weekPage = page
    addPager("weekStand", page, pageCount, function(newPage)
      filters.weekPage = newPage
      TP.UI.Refresh()
    end)
    local startIdx = (page - 1) * pageSize + 1
    local endIdx = math.min(#scores, page * pageSize)
    for i = startIdx, endIdx do
      local row = scores[i]
      local rank = i
      local isOn = false
      if TP.Roster and TP.Roster.MapOnline then
        isOn = TP.Roster.MapOnline(onlineMap, row.person)
      elseif TP.Roster and TP.Roster.IsOnline then
        isOn = TP.Roster.IsOnline(row.person)
      end
      local name = (TP.Roster and TP.Roster.Colored and TP.Roster.Colored(row.person)) or TP.ShortName(row.person)
      addCard({
        title = string.format("#%d  %s - %s", rank, name, row.rankName or "?"),
        body = string.format(
          "Week %d - Life %d - %s - %s",
          row.week,
          row.life,
          (TP.Members and TP.Members.FormatTenure and TP.Members.FormatTenure(row.person)) or "?",
          isOn and "online" or ((TP.Members and TP.Members.FormatOffline and TP.Members.FormatOffline(row.person)) or "offline")
        ),
        pct = row.pct,
        badge = isOn and "ON" or nil,
        badgeColor = isOn and GOOD or nil,
        btn = "Whisper",
        onClick = function()
          TP.Roster.Whisper(row.person)
        end,
      })
    end
  end

  addSection("Recent")
  local events = TP.Week.Events()
  if #events == 0 then
    addText("Activity shows here as crafts and trades complete.", "GameFontDisableSmall", MUTED)
  else
    for i, ev in ipairs(events) do
      if i > 6 then
        break
      end
      addText(
        string.format(
          "  %+d  %s - %s",
          ev.points or 0,
          TP.ShortName(ev.person),
          tostring(ev.reason or "activity")
        ),
        "GameFontHighlightSmall",
        CREAM
      )
    end
  end

  addSection("Share")
  local weekBtns = {
    {
      key = "exportWeek",
      label = "Standings",
      w = 120,
      onClick = function()
        TP.Week.ExportStandings(10)
      end,
    },
    {
      key = "copyWeek",
      label = "Copy",
      w = 70,
      onClick = function()
        TP.Week.CopyStandings(10)
      end,
    },
  }
  if TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact()) then
    table.insert(weekBtns, {
      key = "weekDigest",
      label = "Digest",
      w = 80,
      onClick = function()
        TP.Week.Digest()
      end,
    })
    table.insert(weekBtns, {
      key = "weekBump",
      label = "Bump",
      w = 100,
      onClick = function()
        TP.Week.BumpStale(5)
      end,
    })
  end
  addButtonRow(weekBtns)
  finish()
end

local function renderLead()
  reset()
  if not (TP.CanManagePact and TP.CanManagePact()) then
    addPageHeader("Lead", "Officers and guild leader only.")
    finish()
    return
  end

  local p = profile()
  addPageHeader(
    "Lead - " .. TP.Officers.RoleLabel(),
    "Officer HQ: newcomers, ranks, tenure, purge. Changes sync live."
  )

  -- Needs attention: only real joins + people still behind in-game rank
  local attn = (TP.Officers and TP.Officers.NeedsAttention and TP.Officers.NeedsAttention())
    or {
      newcomers = {},
      sworn = {},
      promo = {},
      total = 0,
      newcomersTotal = 0,
      swornTotal = 0,
      promoTotal = 0,
    }
  addSection("Needs attention")
  if (attn.total or 0) == 0 then
    addCard({
      title = "All clear",
      body = "No new joins, Discord-to-Sworn promotes, or contribution promotes waiting.",
      badge = "OK",
      badgeColor = GOOD,
      btn = "Refresh",
      onClick = function()
        if TP.Roster and TP.Roster.Request then
          TP.Roster.Request(true)
        end
        TP.UI.Refresh()
      end,
    })
  else
    addCard({
      title = string.format(
        "%d waiting - %d new - %d Discord-to-Sworn - %d promote",
        attn.total or 0,
        attn.newcomersTotal or #attn.newcomers,
        attn.swornTotal or #attn.sworn,
        attn.promoTotal or #attn.promo
      ),
      body = "Only people who still need an in-game promote. Dismiss sticks across /reload - Undo brings the last one back.",
      badge = "ACT",
      badgeColor = WARN,
      btn = "Ready",
      onClick = function()
        SlashCmdList.PACTBOARD("ready")
      end,
      btn2 = (TP.Members and TP.Members.DismissedCount and TP.Members.DismissedCount() > 0) and "Undo" or "Clear",
      onClick2 = function()
        if TP.Members and TP.Members.DismissedCount and TP.Members.DismissedCount() > 0 and TP.Members.UndoLastDismiss then
          TP.Members.UndoLastDismiss()
        elseif TP.Members and TP.Members.ClearNewcomerAlerts then
          TP.Members.ClearNewcomerAlerts()
        end
      end,
    })
    for _, row in ipairs(attn.newcomers) do
      local pk = row.personKey
      local ago = TP.Util and TP.Util.RelativeTime(row.firstSeen) or ""
      addCard({
        title = "New - " .. TP.ShortName(pk),
        body = "Joined the tracked roster"
          .. (ago ~= "" and (" - " .. ago) or "")
          .. "\nPoint them at /pact verify.",
        badge = "NEW",
        badgeColor = WARN,
        btn = "Whisper",
        onClick = function()
          if TP.Roster and TP.Roster.Whisper then
            TP.Roster.Whisper(pk, "Welcome - /pact verify then paste !pact Name CODE in Discord #get-verified")
          end
        end,
        btn2 = "Dismiss",
        onClick2 = function()
          if TP.Members and TP.Members.DismissAttention then
            TP.Members.DismissAttention(pk, "new")
          end
        end,
      })
    end
    if (attn.newcomersMore or 0) > 0 then
      addText("+" .. attn.newcomersMore .. " more new - /pact ready", "GameFontDisableSmall", MUTED)
    end
    for _, cand in ipairs(attn.sworn) do
      local pk = cand.personKey
      addCard({
        title = TP.ShortName(pk) .. " -> Sworn Blade",
        body = "Guild now: " .. (cand.guildRank or "unknown") .. " - Discord linked",
        badge = "DISCORD",
        badgeColor = GOOD,
        btn = "Promote",
        onClick = function()
          TP.Ranks.PromoteToSwornBlade(pk)
        end,
        btn2 = "Dismiss",
        onClick2 = function()
          if TP.Members and TP.Members.DismissAttention then
            TP.Members.DismissAttention(pk, "sworn")
          end
        end,
      })
    end
    if (attn.swornMore or 0) > 0 then
      addText("+" .. attn.swornMore .. " more Discord-to-Sworn - /pact ready", "GameFontDisableSmall", MUTED)
    end
    for _, cand in ipairs(attn.promo) do
      local pk = cand.personKey
      addCard({
        title = TP.ShortName(pk) .. " -> " .. (cand.current and cand.current.name or "?"),
        body = string.format("%d life - in-game rank still behind", cand.score or 0),
        badge = "PROMOTE",
        badgeColor = GOLD,
        btn = "Promote",
        onClick = function()
          TP.Ranks.PromoteToEarned(pk)
        end,
        btn2 = "Dismiss",
        onClick2 = function()
          if TP.Members and TP.Members.DismissAttention then
            TP.Members.DismissAttention(pk, "promo")
          end
        end,
      })
    end
    if (attn.promoMore or 0) > 0 then
      addText("+" .. attn.promoMore .. " more promotes - /pact ready", "GameFontDisableSmall", MUTED)
    end
  end

  addSection("Board maintenance")
  addButtonRow({
    {
      key = "leadPurge",
      label = "Purge stale",
      w = 150,
      onClick = function()
        TP.Util.Confirm("Remove done and stale crafts/trades for the guild?", function()
          local n = (TP.Craft.Purge({ done = true, stale = true }) or 0)
            + (TP.Trade.Purge({ done = true, stale = true }) or 0)
          TP.Print("Purged " .. n .. " board row(s).")
        end)
      end,
    },
    {
      key = "leadDigest",
      label = "Digest",
      w = 110,
      onClick = function()
        TP.Week.Digest()
      end,
    },
    {
      key = "leadSync",
      label = "Resync",
      w = 80,
      onClick = function()
        if TP.Comm and TP.Comm.RequestSync then
          TP.Comm.RequestSync()
          TP.Print("Requested guild sync - waiting for peers...")
        end
      end,
    },
  })
  addText(
    "Stale = open/claimed older than " .. ((TP.Util and TP.Util.StaleDays()) or 7) .. " days (Settings).",
    "GameFontDisableSmall",
    MUTED
  )

  local function field(label, key, width)
    addText(label, "GameFontNormalSmall", GOLD)
    local e = getEdit("lead_" .. key, width or 400)
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
    e:Show()
    e.edit:SetText(tostring(p[key] or ""))
    local save = btn("save_" .. key, "Save", 64)
    save:ClearAllPoints()
    save:SetPoint("LEFT", e, "RIGHT", 8, 0)
    save:SetScript("OnClick", function()
      TP.Profile.SetField(key, e.edit:GetText())
    end)
    save:Show()
    bump(32)
  end

  field("Guild name", "guildName", 380)
  field("Tagline", "tagline", 380)
  field("Discord invite URL", "discordInvite", 380)
  field("Discord verify secret", "verifySecret", 380)
  addText(
    "Must match companion config.json verifySecret. Same for all members.",
    "GameFontDisableSmall",
    MUTED
  )
  field("Lead access (names)", "leadAccess", 380)
  addText(
    "Comma-separated short names for the Lead tab (Guild Leader always). Empty = all game officers.",
    "GameFontDisableSmall",
    MUTED
  )
  addText("Example: Bald Templar,Nist", "GameFontDisableSmall", MUTED)
  field("Craft policy", "craftPolicy", 380)
  field("Trade policy", "tradePolicy", 380)

  addSection("Discord bridge")
  addText("Webhook and mirror toggles are on the Settings tab.", "GameFontDisableSmall", MUTED)
  addButtonRow({
    {
      key = "leadOpenSettings",
      label = "Prefs",
      w = 120,
      onClick = function()
        TP.UI.ShowTab("settings")
      end,
    },
  })

  addSection("Weights")
  local weights = p.weekWeights or {}
  for _, key in ipairs({ "craftFulfilled", "tradeFreeCompleted", "tradePricedCompleted" }) do
    local e = getEdit("w_" .. key, 60)
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
    e:Show()
    e.edit:SetText(tostring(weights[key] or 0))
    local save = btn("sw_" .. key, WEIGHT_LABELS[key] or key, 130)
    save:ClearAllPoints()
    save:SetPoint("LEFT", e, "RIGHT", 8, 0)
    save:SetScript("OnClick", function()
      TP.Officers.SetWeight(key, e.edit:GetText())
    end)
    save:Show()
    bump(30)
  end

  addText(
    "Discord-to-Sworn and promote queues live under Needs attention above.",
    "GameFontDisableSmall",
    MUTED
  )

  addSection("Rank ladder")
  addCard({
    title = "How ranks work",
    body = "Life = lifetime contribution from crafts/trades (and officer bonuses).\n"
      .. "Days = how long someone has been tracked in the guild.\n"
      .. "Guild map = which in-game roster rank /pact promote sets.\n"
      .. "Typical path: Recruit -> Sworn Blade (Discord) -> Sellsword (~30d) -> Mercenary (~60d). Higher = officer pick.",
  })

  addText("Setup tools", "GameFontDisableSmall", MUTED)
  addButtonRow({
    {
      key = "rankImport",
      label = "Import ranks",
      w = 140,
      onClick = function()
        TP.Util.Confirm(
          "Replace the Pactboard ladder with your current in-game guild rank names?",
          function()
            TP.Ranks.ImportFromGuild()
          end
        )
      end,
    },
    {
      key = "rankLadder",
      label = "Reset ladder",
      w = 140,
      onClick = function()
        TP.Util.Confirm(
          "Reset to Hireling -> Sworn Blade -> Sellsword -> Mercenary (Mercenary Pact defaults)?",
          function()
            TP.Ranks.ApplyLeadershipLadder()
          end
        )
      end,
    },
    {
      key = "rankTenure",
      label = "Day gates",
      w = 120,
      onClick = function()
        TP.Util.Confirm(
          "Set tenure day gates on matching rank names (e.g. Sellsword 30d, Mercenary 60d)?",
          function()
            TP.Ranks.ApplyTenureByName()
          end
        )
      end,
    },
  })
  addText(
    "Copy guild ranks = import names from the J roster. Reset Merc ladder = default Pact path. Fill day gates = write suggested days onto matching names.",
    "GameFontDisableSmall",
    MUTED
  )

  local guildRanks = TP.Ranks.GuildRanks() or {}
  if #guildRanks > 0 then
    local bits = {}
    for i, g in ipairs(guildRanks) do
      if i <= 8 then
        table.insert(bits, string.format("%s [%d]", g.name, g.index))
      end
    end
    addText("In-game guild ranks: " .. table.concat(bits, " - "), "GameFontDisableSmall", MUTED)
  else
    addText("Open the guild panel (J) once so Pactboard can read guild ranks.", "GameFontDisableSmall", WARN)
  end

  addText("Edit each step", "GameFontDisableSmall", MUTED)
  for _, r in ipairs(TP.Ranks.List()) do
    local rankId = r.id
    local gname = TP.Ranks.GuildRankName(r.blizzardIndex)
    local reqBits = {}
    table.insert(reqBits, (r.minLifetime or 0) .. " life pts")
    if (r.minDays or 0) > 0 then
      table.insert(reqBits, (r.minDays or 0) .. " days in guild")
    else
      table.insert(reqBits, "no day gate")
    end
    if r.requireDiscord then
      table.insert(reqBits, "Discord verify")
    end
    if r.officerOnly then
      table.insert(reqBits, "officer only")
    end
    addCard({
      title = r.name or rankId,
      body = "Needs: "
        .. table.concat(reqBits, " - ")
        .. "\nPromotes to guild rank: "
        .. (gname or "not mapped yet"),
      badge = r.officerOnly and "OFFICER" or ((r.minDays or 0) > 0 and "TENURE" or "LIFE"),
      badgeColor = r.officerOnly and WARN or GOLD,
    })

    addText("Name", "GameFontDisableSmall", MUTED)
    local nameEdit = getEdit("rankname_" .. rankId, 180)
    nameEdit:ClearAllPoints()
    nameEdit:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
    nameEdit:Show()
    nameEdit.edit:SetText(r.name or "")
    bump(30)

    addText("Life points to unlock   |   Days in guild to unlock", "GameFontDisableSmall", MUTED)
    local minEdit = getEdit("rank_" .. rankId, 70)
    minEdit:ClearAllPoints()
    minEdit:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
    minEdit:Show()
    minEdit.edit:SetText(tostring(r.minLifetime or 0))
    local daysEdit = getEdit("rankdays_" .. rankId, 70)
    daysEdit:ClearAllPoints()
    daysEdit:SetPoint("LEFT", minEdit, "RIGHT", 12, 0)
    daysEdit:Show()
    daysEdit.edit:SetText(tostring(r.minDays or 0))
    bump(30)

    addButtonRow({
      {
        key = "sr_" .. rankId,
        label = "Save",
        w = 70,
        onClick = function()
          local newName = nameEdit.edit:GetText() or ""
          if newName ~= "" and newName ~= r.name then
            TP.Ranks.Rename(rankId, newName)
          end
          TP.Officers.SetRankMin(rankId, minEdit.edit:GetText())
          if TP.Ranks.SetMinDays then
            TP.Ranks.SetMinDays(rankId, daysEdit.edit:GetText())
          end
          TP.Print("Saved " .. (newName ~= "" and newName or r.name))
        end,
      },
      {
        key = "rmap_" .. rankId,
        label = "Map rank",
        w = 130,
        onClick = function(self)
          local opts = { { label = "(unmapped)", value = "" } }
          for _, g in ipairs(guildRanks) do
            table.insert(opts, { label = g.name .. " [" .. tostring(g.index) .. "]", value = g.index })
          end
          openPicker(self or frame, "Guild rank for " .. (r.name or ""), opts, function(value)
            TP.Ranks.SetGuildIndex(rankId, value)
          end)
        end,
      },
      {
        key = "rdel_" .. rankId,
        label = "Delete",
        w = 70,
        onClick = function()
          TP.Util.Confirm("Delete rank " .. (r.name or rankId) .. "?", function()
            TP.Ranks.Delete(rankId)
          end)
        end,
      },
    })
  end

  addSection("Add a new rank")
  addText(
    "Adds another rung on the guild rank ladder (name + life points needed). Example: Veteran at 200 life.",
    "GameFontDisableSmall",
    MUTED
  )
  addText("Rank name", "GameFontDisableSmall", MUTED)
  local addName = getEdit("rank_add_name", 180)
  addName:ClearAllPoints()
  addName:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  addName:Show()
  bump(30)
  addText("Life points required", "GameFontDisableSmall", MUTED)
  local addMin = getEdit("rank_add_min", 70)
  addMin:ClearAllPoints()
  addMin:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  addMin:Show()
  addMin.edit:SetText("0")
  local addBtn = btn("rank_add_go", "Add rank", 90)
  addBtn:ClearAllPoints()
  addBtn:SetPoint("LEFT", addMin, "RIGHT", 10, 0)
  addBtn:SetScript("OnClick", function()
    local name = addName.edit:GetText() or ""
    local minv = addMin.edit:GetText() or "0"
    local rank = TP.Ranks.Add(name, minv, nil)
    if rank then
      addName.edit:SetText("")
      addMin.edit:SetText("0")
    end
  end)
  addBtn:Show()
  bump(34)

  addSection("Give contribution points")
  addText("Manual life/week points for raids, events, or corrections.", "GameFontDisableSmall", MUTED)
  local bonusWho = getPick("bonus_who", 160, "Pick member...")
  if not bonusWho.value then
    setPick("bonus_who", nil, "Pick member...")
  end
  bonusWho:ClearAllPoints()
  bonusWho:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  bonusWho:SetScript("OnClick", function(self)
    openPicker(self, "Member", rosterOptions(false), function(value, label)
      if value ~= "" then
        setPick("bonus_who", value, label)
      end
    end)
  end)
  bonusWho:Show()
  local bonusPts = getPick("bonus_pts", 80, "+5 pts")
  if not bonusPts.value then
    setPick("bonus_pts", 5, "+5 pts")
  end
  bonusPts:ClearAllPoints()
  bonusPts:SetPoint("LEFT", bonusWho, "RIGHT", 10, 0)
  bonusPts:SetScript("OnClick", function(self)
    openPicker(self, "Points", {
      { label = "+1 pts", value = 1 },
      { label = "+3 pts", value = 3 },
      { label = "+5 pts", value = 5 },
      { label = "+10 pts", value = 10 },
      { label = "+25 pts", value = 25 },
      { label = "-5 pts", value = -5 },
    }, function(value, label)
      setPick("bonus_pts", value, label)
    end)
  end)
  bonusPts:Show()
  local bonusGo = btn("bonus_go", "Grant", 70)
  bonusGo:ClearAllPoints()
  bonusGo:SetPoint("LEFT", bonusPts, "RIGHT", 10, 0)
  bonusGo:SetScript("OnClick", function()
    local who = picks.bonus_who and picks.bonus_who.value
    local pts = picks.bonus_pts and picks.bonus_pts.value
    if not who or not pts then
      TP.Print("Pick a member and points.")
      return
    end
    TP.Week.OfficerBonus(who, pts, "officerBonus")
  end)
  bonusGo:Show()
  bump(34)

  addSection("Pending alt links")
  local pending = TP.Atlas.PendingList()
  if #pending == 0 then
    addText("No pending alt confirms.", "GameFontDisableSmall", MUTED)
  else
    for _, pend in ipairs(pending) do
      local item = pend
      addCard({
        title = TP.ShortName(item.main) .. " > " .. TP.ShortName(item.alt),
        body = "Waiting on alt confirm - code " .. tostring(item.code),
        badge = "PENDING",
        badgeColor = WARN,
        btn = "Verify",
        onClick = function()
          TP.Atlas.OfficerVerify(item.main, item.alt)
        end,
        btn2 = "Reject",
        onClick2 = function()
          TP.Atlas.OfficerRejectPending(item.id)
        end,
      })
    end
  end

  addSection("Tenure (days in guild)")
  addText(
    "Current guild roster only. Auto-tracks from first sighting - Set / 30d / 60d to fix days.",
    "GameFontDisableSmall",
    MUTED
  )
  local tenSearch = getEdit("tenure_search", 220)
  tenSearch:ClearAllPoints()
  tenSearch:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  tenSearch:Show()
  tenSearch.edit:SetText(filters.tenureQuery or "")
  if not tenSearch._pactTenSearch then
    tenSearch._pactTenSearch = true
    tenSearch.edit:SetScript("OnTextChanged", function(self, user)
      if user then
        filters.tenureQuery = self:GetText() or ""
        filters.tenurePage = 1
        scheduleSearchRefresh()
      end
    end)
  end
  bump(30)
  do
    local q = (filters.tenureQuery or ""):lower()
    local people = {}
    local seen = {}
    local function consider(key)
      key = TP.NormalizeKey(key) or key
      if not key then
        return
      end
      local fold = (TP.FoldName and TP.FoldName(key)) or ((TP.ShortName(key) or ""):lower())
      if fold == "" or fold == "?" or seen[fold] then
        return
      end
      seen[fold] = true
      local short = (TP.ShortName(key) or ""):lower()
      if q ~= "" and not short:find(q, 1, true) and not fold:find(q, 1, true) then
        return
      end
      table.insert(people, key)
    end
    -- Roster only - never list unguilded alts / Discord invite names / ghost keys
    if TP.Roster and TP.Roster.Members then
      for _, row in ipairs(TP.Roster.Members() or {}) do
        consider(row.key or row.name)
      end
    elseif TP.Roster and TP.Roster.List then
      for _, row in ipairs(TP.Roster.List() or {}) do
        consider(row.key or row.name)
      end
    end
    table.sort(people, function(a, b)
      return (TP.Members.TenureDays(a) or 0) > (TP.Members.TenureDays(b) or 0)
    end)
    local pageSize = 8
    local pageCount = math.max(1, math.ceil(#people / pageSize))
    local page = math.max(1, math.min(pageCount, tonumber(filters.tenurePage) or 1))
    filters.tenurePage = page
    local startIdx = (page - 1) * pageSize + 1
    local endIdx = math.min(#people, page * pageSize)
    addText(
      string.format("%d members%s", #people, q ~= "" and (" matching \"" .. q .. "\"") or ""),
      "GameFontDisableSmall",
      MUTED
    )
    addPager("tenure", page, pageCount, function(newPage)
      filters.tenurePage = newPage
      TP.UI.Refresh()
    end)
    local shown = 0
    for i = startIdx, endIdx do
      local key = people[i]
      shown = shown + 1
      local days = TP.Members.TenureDays(key) or 0
      local rosterOn = TP.Roster and TP.Roster.IsOnline and TP.Roster.IsOnline(key)
      local offline = rosterOn and "online"
        or (TP.Members.FormatOffline and TP.Members.FormatOffline(key) or "offline")
      local who = key
      local rankName = ""
      if TP.Roster and TP.Roster.GuildRank then
        rankName = TP.Roster.GuildRank(key) or ""
      end
      addCard({
        title = TP.ShortName(key),
        body = (TP.Members.FormatTenure(key) or (days .. "d"))
          .. (offline ~= "" and (" - " .. offline) or "")
          .. (rankName ~= "" and (" - " .. rankName) or ""),
        badge = days .. "d",
        badgeColor = days >= 60 and GOOD or (days >= 30 and GOLD or MUTED),
        btn = "Set",
        onClick = function(self)
          if TP.Members and TP.Members.PromptTenure then
            TP.Members.PromptTenure(who, self or frame)
          end
        end,
        btn2 = "30d",
        onClick2 = function()
          TP.Members.SetJoinedDaysAgo(who, 30)
        end,
        btn3 = "60d",
        onClick3 = function()
          TP.Members.SetJoinedDaysAgo(who, 60)
        end,
      })
    end
    if shown == 0 then
      addText("No guild members match. Try clearing search.", "GameFontDisableSmall", MUTED)
    elseif pageCount > 1 then
      addPager("tenureBot", page, pageCount, function(newPage)
        filters.tenurePage = newPage
        TP.UI.Refresh()
      end)
    end
  end
  bump(8)

  addText("Verify pair", "GameFontNormal", GOLD)
  local mainPick = getPick("ov_main", 150, "Main...")
  local altPick = getPick("ov_alt", 150, "Alt...")
  if not mainPick.value then
    setPick("ov_main", nil, "Main...")
  end
  if not altPick.value then
    setPick("ov_alt", nil, "Alt...")
  end
  mainPick:ClearAllPoints()
  altPick:ClearAllPoints()
  mainPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  altPick:SetPoint("LEFT", mainPick, "RIGHT", 8, 0)
  mainPick:SetScript("OnClick", function(self)
    openPicker(self, "Main", rosterOptions(false), function(value, label)
      if value ~= "" then
        setPick("ov_main", value, label)
      end
    end)
  end)
  altPick:SetScript("OnClick", function(self)
    openPicker(self, "Alt", rosterOptions(false), function(value, label)
      if value ~= "" then
        setPick("ov_alt", value, label)
      end
    end)
  end)
  mainPick:Show()
  altPick:Show()
  local ov = btn("ov_btn", "Verify", 80)
  ov:ClearAllPoints()
  ov:SetPoint("LEFT", altPick, "RIGHT", 8, 0)
  ov:SetScript("OnClick", function()
    local main = picks.ov_main and picks.ov_main.value
    local alt = picks.ov_alt and picks.ov_alt.value
    if not main or not alt then
      TP.Print("Pick main and alt from the lists.")
      return
    end
    TP.Atlas.OfficerVerify(main, alt)
  end)
  ov:Show()
  bump(34)

  addText("Unlink alt", "GameFontNormal", GOLD)
  addText("Remove a mistaken main<->alt link (syncs to the guild).", "GameFontDisableSmall", MUTED)
  local ulMain = getPick("ul_main", 150, "Main...")
  local ulAlt = getPick("ul_alt", 150, "Alt...")
  if not ulMain.value then
    setPick("ul_main", nil, "Main...")
  end
  if not ulAlt.value then
    setPick("ul_alt", nil, "Alt...")
  end
  ulMain:ClearAllPoints()
  ulAlt:ClearAllPoints()
  ulMain:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  ulAlt:SetPoint("LEFT", ulMain, "RIGHT", 8, 0)
  ulMain:SetScript("OnClick", function(self)
    openPicker(self, "Main", rosterOptions(false), function(value, label)
      if value ~= "" then
        setPick("ul_main", value, label)
        setPick("ul_alt", nil, "Alt...")
      end
    end)
  end)
  ulAlt:SetScript("OnClick", function(self)
    local main = picks.ul_main and picks.ul_main.value
    local opts = {}
    if main then
      local card = TP.Atlas.Get(TP.PersonKeyForPlayer(main)) or TP.Atlas.Get(main)
      if card and card.alts then
        for _, a in ipairs(card.alts) do
          table.insert(opts, { label = TP.ShortName(a), value = a })
        end
      end
      -- List may store {key, verified} via Atlas.List - also check that shape via persons
      if #opts == 0 and TP.db and TP.db.persons then
        local data = TP.db.persons[TP.PersonKeyForPlayer(main)] or TP.db.persons[main]
        if data and data.alts then
          for _, a in ipairs(data.alts) do
            table.insert(opts, { label = TP.ShortName(a), value = a })
          end
        end
      end
    end
    if #opts == 0 then
      table.insert(opts, { label = "(pick main first)", value = "" })
    end
    openPicker(self, "Alt to unlink", opts, function(value, label)
      if value and value ~= "" then
        setPick("ul_alt", value, label)
      end
    end)
  end)
  ulMain:Show()
  ulAlt:Show()
  local ulGo = btn("ul_btn", "Unlink", 80)
  ulGo:ClearAllPoints()
  ulGo:SetPoint("LEFT", ulAlt, "RIGHT", 8, 0)
  ulGo:SetScript("OnClick", function()
    local main = picks.ul_main and picks.ul_main.value
    local alt = picks.ul_alt and picks.ul_alt.value
    if not main or not alt then
      TP.Print("Pick main and alt to unlink.")
      return
    end
    TP.Util.Confirm("Unlink " .. TP.ShortName(alt) .. " from " .. TP.ShortName(main) .. "?", function()
      if TP.Atlas.RemoveAlt(main, alt) then
        setPick("ul_alt", nil, "Alt...")
      end
    end)
  end)
  ulGo:Show()
  bump(34)

  addText("Officer note", "GameFontNormal", GOLD)
  local whoPick = getPick("on_who", 150, "Member...")
  if not whoPick.value then
    setPick("on_who", nil, "Member...")
  end
  whoPick:ClearAllPoints()
  whoPick:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  local noteE = getEdit("on_note", 220)
  noteE:ClearAllPoints()
  noteE:SetPoint("LEFT", whoPick, "RIGHT", 8, 0)
  noteE:Show()
  local function loadOfficerNote(who)
    if not who then
      noteE.edit:SetText("")
      return
    end
    local person = TP.PersonKeyForPlayer(who)
    local card = TP.Atlas.Get(person) or TP.Atlas.Get(who)
    noteE.edit:SetText((card and card.officerNote) or "")
  end
  if whoPick.value then
    loadOfficerNote(whoPick.value)
  else
    noteE.edit:SetText("")
  end
  whoPick:SetScript("OnClick", function(self)
    openPicker(self, "Member", rosterOptions(false), function(value, label)
      if value ~= "" then
        setPick("on_who", value, label)
        loadOfficerNote(value)
      end
    end)
  end)
  whoPick:Show()
  local onSave = btn("on_save", "Save", 64)
  onSave:ClearAllPoints()
  onSave:SetPoint("LEFT", noteE, "RIGHT", 8, 0)
  onSave:SetScript("OnClick", function()
    local who = picks.on_who and picks.on_who.value
    if not who then
      TP.Print("Pick a member.")
      return
    end
    TP.Atlas.SetOfficerNote(who, noteE.edit:GetText())
  end)
  onSave:Show()
  local onClear = btn("on_clear", "Clear", 64)
  onClear:ClearAllPoints()
  onClear:SetPoint("LEFT", onSave, "RIGHT", 6, 0)
  onClear:SetScript("OnClick", function()
    local who = picks.on_who and picks.on_who.value
    if not who then
      TP.Print("Pick a member.")
      return
    end
    TP.Util.Confirm("Clear officer note for " .. TP.ShortName(who) .. "?", function()
      noteE.edit:SetText("")
      TP.Atlas.ClearOfficerNote(who)
    end)
  end)
  onClear:Show()
  bump(34)

  bump(6)
  local resetBtn = btn("resetWeek", "Reset week", 120)
  resetBtn:ClearAllPoints()
  resetBtn:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  resetBtn:SetScript("OnClick", function()
    TP.Util.Confirm("Reset the weekly scoreboard? Lifetime scores stay.", function()
      TP.Week.Reset()
      TP.Print("Week cleared.")
    end)
  end)
  resetBtn:Show()
  bump(32)
  finish()
end


local function renderManual()
  reset()
  addPageHeader("Manual", "How to use Pactboard - also /pact help for the command list.")
  local pages = (TP.Manual and TP.Manual.Pages and TP.Manual.Pages()) or {}
  if #pages == 0 then
    addCard({
      title = "Manual unavailable",
      body = "Update Pactboard or open Pactboard/MANUAL.md from the zip.",
    })
  else
    for _, page in ipairs(pages) do
      addCard({ title = page.title, body = page.body })
    end
  end
  bump(6)
  local back = btn("manualWelcome", "Home", 70)
  back:ClearAllPoints()
  back:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", CONTENT_X, y())
  back:SetScript("OnClick", function()
    TP.UI.ShowTab("welcome")
  end)
  back:Show()
  local help = btn("manualHelp", "Help", 70)
  help:ClearAllPoints()
  help:SetPoint("LEFT", back, "RIGHT", 8, 0)
  help:SetScript("OnClick", function()
    if SlashCmdList and SlashCmdList.PACTBOARD then
      SlashCmdList.PACTBOARD("help")
    end
  end)
  help:Show()
  bump(32)
  finish()
end

local renderers = {
  welcome = renderWelcome,
  atlas = renderAtlas,
  craft = renderCraft,
  trade = renderTrade,
  groups = renderGroups,
  layer = renderLayer,
  recruit = renderRecruit,
  week = renderWeek,
  settings = renderSettings,
  lead = renderLead,
  manual = renderManual,
}

local function setTab(tab)
  if tab == "lead" and not (TP.CanManagePact and TP.CanManagePact()) then
    tab = "welcome"
  end
  activeTab = tab
  pendingScrollReset = true
  savedScroll = 0
  if TP.EnsureDB then
    TP.EnsureDB()
    if TP.db and TP.db.settings then
      -- Don't remember ephemeral views (manual) as the reopen tab
      if tab ~= "manual" then
        TP.db.settings.lastTab = tab
      end
    end
  end
  paintHeader()
  if renderers[tab] then
    safe(renderers[tab])
  end
  if TP.UI.UpdateAttentionBadge then
    TP.UI.UpdateAttentionBadge()
  end
end

function TP.UI.Refresh()
  if not frame or not frame:IsShown() then
    if TP.UI.UpdateAttentionBadge then
      TP.UI.UpdateAttentionBadge()
    end
    return
  end
  if scroll and scroll.GetVerticalScroll then
    savedScroll = scroll:GetVerticalScroll() or 0
  end
  paintHeader()
  if activeTab and renderers[activeTab] then
    safe(renderers[activeTab])
  end
  if TP.UI.UpdateAttentionBadge then
    TP.UI.UpdateAttentionBadge()
  end
end

--- Called after coalesced roster rebuilds (login/logout).
--- presenceOnly=true means only online flags flipped - do almost nothing.
function TP.UI.OnRosterUpdated(now, presenceOnly)
  now = now or (TP.Now and TP.Now()) or time()
  -- Always cheap: badge only, throttled
  if TP.UI.UpdateAttentionBadge then
    TP.UI.UpdateAttentionBadge(true)
  end
  if not frame or not frame:IsShown() then
    return
  end
  if presenceOnly then
    -- Login/logout storms: never rebuild Atlas cards / boardGlance.
    -- Tab strip counts can wait; dots update on next manual Refresh / tab change.
    if not TP._rosterTabAt or (now - TP._rosterTabAt) >= 20 then
      TP._rosterTabAt = now
      refreshTabs()
    end
    return
  end
  -- Real membership change: light header + tab counts; full redraw rarely
  if TP.Atlas and TP.Atlas.InvalidateList then
    TP.Atlas.InvalidateList()
  end
  paintHeader()
  refreshTabs()
  if TP._rosterUiFullAt and (now - TP._rosterUiFullAt) < 20 then
    return
  end
  TP._rosterUiFullAt = now
  -- Only redraw tabs that show presence-sensitive lists
  if
    activeTab == "atlas"
    or activeTab == "week"
    or activeTab == "lead"
    or activeTab == "welcome"
  then
    TP.UI.Refresh()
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
  -- Soft request - never force GuildRoster on every tab click (login lag loop)
  if TP.Roster and TP.Roster.Request then
    TP.Roster.Request(false)
  end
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
    closePicker()
    frame:Hide()
  else
    frame:Show()
    if TP.Roster and TP.Roster.Request then
      TP.Roster.Request(false)
    end
    local def = (TP.Settings and TP.Settings.Get("defaultTab")) or "welcome"
    local remember = not TP.Settings or TP.Settings.Get("rememberLastTab") ~= false
    local last = remember and TP.Settings and TP.Settings.Get("lastTab")
    local tab = activeTab or last or def
    setTab(tab)
  end
end

function TP.UI.Toast(msg, hold)
  if TP.Settings and TP.Settings.Get("alertToast") == false then
    return
  end
  if not toastFrame then
    toastFrame = CreateFrame("Frame", "PactboardToast", UIParent, "BackdropTemplate")
    paint(toastFrame, 0.96, 0.9, 1)
    toastFrame:SetBackdropColor(0.05, 0.04, 0.02, 0.96)
    toastFrame:SetSize(420, 52)
    toastFrame:SetPoint("TOP", UIParent, "TOP", 0, -72)
    toastFrame:SetFrameStrata("TOOLTIP")
    toastFrame:Hide()
    toastFrame.text = toastFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    toastFrame.text:SetPoint("LEFT", 16, 0)
    toastFrame.text:SetPoint("RIGHT", -16, 0)
    toastFrame.text:SetJustifyH("CENTER")
    toastFrame.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    toastFrame.accent = toastFrame:CreateTexture(nil, "ARTWORK")
    toastFrame.accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    toastFrame.accent:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.95)
    toastFrame.accent:SetHeight(3)
    toastFrame.accent:SetPoint("BOTTOMLEFT", 1, 1)
    toastFrame.accent:SetPoint("BOTTOMRIGHT", -1, 1)
    toastFrame.rail = toastFrame:CreateTexture(nil, "ARTWORK")
    toastFrame.rail:SetTexture("Interface\\Buttons\\WHITE8X8")
    toastFrame.rail:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.9)
    toastFrame.rail:SetWidth(3)
    toastFrame.rail:SetPoint("TOPLEFT", 1, -1)
    toastFrame.rail:SetPoint("BOTTOMLEFT", 1, 1)
  end
  toastFrame.text:SetText(msg or "")
  toastFrame:Show()
  toastFrame:SetAlpha(1)
  local untilHide = (hold or 4)
  if toastFrame._ticker then
    toastFrame._ticker = nil
  end
  local elapsed = 0
  toastFrame:SetScript("OnUpdate", function(self, e)
    elapsed = elapsed + e
    if elapsed > untilHide - 0.6 then
      self:SetAlpha(math.max(0, 1 - (elapsed - (untilHide - 0.6)) / 0.6))
    end
    if elapsed >= untilHide then
      self:SetScript("OnUpdate", nil)
      self:Hide()
    end
  end)
  if frame and frame:IsShown() then
    frame:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
    TP.After(0.35, function()
      if frame then
        frame:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.65)
      end
    end)
  end
end

function TP.UI.Ding(msg)
  if TP.Settings and TP.Settings.Get("alertSound") ~= false then
    local played = false
    if PlaySound then
      -- Try a few common kit IDs; Forever/Classic builds vary
      for _, id in ipairs({ 5274, 888, 845, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN }) do
        if id and pcall(PlaySound, id) then
          played = true
          break
        end
      end
    end
    if not played and PlaySoundFile then
      pcall(PlaySoundFile, "Sound\\Interface\\iTellMessage.wav")
    end
  end
  if msg then
    TP.UI.Toast(msg, 4.5)
  end
end

function TP.UI.UpdateAttentionBadge(throttled)
  local mini = _G.PactboardMinimapButton
  if not mini then
    return
  end
  local now = (TP.Now and TP.Now()) or time()
  if throttled and TP._attnBadgeAt and (now - TP._attnBadgeAt) < 5 then
    return
  end
  TP._attnBadgeAt = now
  if not mini.attnBadge then
    mini.attnBadge = mini:CreateTexture(nil, "OVERLAY")
    mini.attnBadge:SetTexture("Interface\\AddOns\\Pactboard\\Media\\Badge")
    mini.attnBadge:SetSize(14, 14)
    mini.attnBadge:SetPoint("TOPRIGHT", 4, 2)
    mini.attnCount = mini:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mini.attnCount:SetPoint("CENTER", mini.attnBadge, "CENTER", 0, 0)
    mini.attnCount:SetTextColor(1, 0.97, 0.9)
    if mini.attnBadge.SetDrawLayer then
      mini.attnBadge:SetDrawLayer("OVERLAY", 7)
    end
    if mini.attnCount.SetDrawLayer then
      mini.attnCount:SetDrawLayer("OVERLAY", 7)
    end
  end
  local snap = TP.Attention and TP.Attention.Snapshot and TP.Attention.Snapshot()
  local n = snap and snap.total or 0
  if n > 0 and (not TP.Settings or TP.Settings.Get("showMinimap") ~= false) then
    mini.attnBadge:Show()
    mini.attnCount:SetText(n > 9 and "9+" or tostring(n))
    mini.attnCount:Show()
  else
    mini.attnBadge:Hide()
    if mini.attnCount then
      mini.attnCount:Hide()
    end
  end
end

function TP.UI.ApplyMinimap()
  local mini = _G.PactboardMinimapButton
  if not mini then
    return
  end
  if TP.Settings and TP.Settings.Get("showMinimap") == false then
    mini:Hide()
  else
    mini:Show()
  end
  TP.UI.UpdateAttentionBadge()
end

function TP.UI.Init()
  if frame then
    return
  end
  local ok, err = pcall(function()
    frame = CreateFrame("Frame", "PactboardFrame", UIParent, "BackdropTemplate")
    frame:SetSize(860, 660)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:EnableKeyboard(true)
    if frame.SetPropagateKeyboardInput then
      frame:SetPropagateKeyboardInput(true)
    end
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetScript("OnKeyDown", function(self, key)
      if picker and picker:IsShown() then
        if key == "ESCAPE" then
          if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(false)
          end
          closePicker()
          TP.After(0.05, function()
            if self.SetPropagateKeyboardInput then
              self:SetPropagateKeyboardInput(true)
            end
          end)
        end
        return
      end
      local map = {
        ["1"] = "welcome",
        ["2"] = "atlas",
        ["3"] = "craft",
        ["4"] = "trade",
        ["5"] = "groups",
        ["6"] = "layer",
        ["7"] = "recruit",
        ["8"] = "week",
        ["9"] = "settings",
        ["0"] = "lead",
      }
      local tab = map[key]
      if tab == "lead" and not (TP.CanManagePact and TP.CanManagePact()) then
        tab = nil
      end
      if tab then
        if self.SetPropagateKeyboardInput then
          self:SetPropagateKeyboardInput(false)
        end
        setTab(tab)
        TP.After(0.05, function()
          if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(true)
          end
        end)
      end
    end)
    frame:SetFrameStrata("DIALOG")
    frame:Hide()
    paint(frame, 0.98, 0.65, 1)
    frame:HookScript("OnHide", function()
      closePicker()
      if pickerCatcher then
        pickerCatcher:Hide()
        pickerCatcher:EnableMouse(false)
      end
    end)
    tinsert(UISpecialFrames, "PactboardFrame")

    local topBar = frame:CreateTexture(nil, "ARTWORK")
    topBar:SetTexture("Interface\\Buttons\\WHITE8X8")
    topBar:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.12)
    topBar:SetPoint("TOPLEFT", 1, -1)
    topBar:SetPoint("TOPRIGHT", -1, -1)
    topBar:SetHeight(50)
    local topBarEdge = frame:CreateTexture(nil, "ARTWORK")
    topBarEdge:SetTexture("Interface\\Buttons\\WHITE8X8")
    topBarEdge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.35)
    topBarEdge:SetPoint("TOPLEFT", 1, -50)
    topBarEdge:SetPoint("TOPRIGHT", -1, -50)
    topBarEdge:SetHeight(1)

    local leftRail = frame:CreateTexture(nil, "ARTWORK")
    leftRail:SetTexture("Interface\\Buttons\\WHITE8X8")
    leftRail:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.85)
    leftRail:SetWidth(3)
    leftRail:SetPoint("TOPLEFT", 1, -1)
    leftRail:SetPoint("BOTTOMLEFT", 1, 1)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:HookScript("OnClick", closePicker)

    frame.logo = frame:CreateTexture(nil, "ARTWORK")
    frame.logo:SetTexture("Interface\\AddOns\\Pactboard\\Media\\Spade128")
    frame.logo:SetSize(34, 34)
    frame.logo:SetPoint("TOPLEFT", 14, -9)

    frame.brand = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.brand:SetPoint("LEFT", frame.logo, "RIGHT", 8, 4)
    frame.brand:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    frame.guild = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.guild:SetPoint("LEFT", frame.brand, "RIGHT", 10, 0)
    frame.guild:SetTextColor(CREAM[1], CREAM[2], CREAM[3])

    frame.tagline = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.tagline:SetPoint("TOPLEFT", frame.brand, "BOTTOMLEFT", 0, -1)
    frame.tagline:SetTextColor(MUTED[1], MUTED[2], MUTED[3])

    frame.role = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.role:SetPoint("TOPRIGHT", -36, -14)
    frame.role:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    local rule = frame:CreateTexture(nil, "ARTWORK")
    rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    rule:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.4)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 12, -50)
    rule:SetPoint("TOPRIGHT", -12, -50)

    tabButtons = {}
    for _, id in ipairs(TAB_ORDER) do
      local b = makeBtn(frame)
      local label = TAB_LABELS[id]
      b:SetSize(fitTabWidth(label), 24)
      b:SetText(label)
      -- underline marker for active tab (drawn under Blizzard button)
      b.underline = b:CreateTexture(nil, "OVERLAY")
      b.underline:SetTexture("Interface\\Buttons\\WHITE8X8")
      b.underline:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
      b.underline:SetHeight(2)
      b.underline:SetPoint("BOTTOMLEFT", 4, 2)
      b.underline:SetPoint("BOTTOMRIGHT", -4, 2)
      b.underline:Hide()
      b:SetScript("OnClick", function()
        closePicker()
        setTab(id)
      end)
      b:SetScript("OnEnter", function(self)
        if GameTooltip then
          GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
          GameTooltip:SetText(TAB_LABELS[id] or id, 1, 0.9, 0.4)
          local hint = TAB_HINTS[id]
          if hint then
            GameTooltip:AddLine(hint, 0.9, 0.88, 0.8, true)
          end
          GameTooltip:Show()
        end
      end)
      b:SetScript("OnLeave", function()
        if GameTooltip then
          GameTooltip:Hide()
        end
      end)
      tabButtons[id] = b
    end
    layoutTabs()

    local discordBtn = makeBtn(frame)
    discordBtn:SetSize(fitBtnWidth("Discord"), 24)
    discordBtn:SetPoint("TOPRIGHT", -34, -56)
    discordBtn:SetText("Discord")
    discordBtn:SetScript("OnClick", TP.OpenDiscord)
    frame.discordBtn = discordBtn

    local panel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", 10, -88)
    panel:SetPoint("BOTTOMRIGHT", -10, 10)
    paint(panel, 0.96, 0.3, 1)
    panel:SetBackdropColor(0.04, 0.04, 0.04, 0.98)

    scroll = CreateFrame("ScrollFrame", "PactboardScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    if scroll.HookScript then
      scroll:HookScript("OnVerticalScroll", function(_, offset)
        savedScroll = offset or 0
      end)
    end

    scrollChild = CreateFrame("Frame", nil, scroll)
    scrollChild:SetSize(680, 2000)
    scroll:SetScrollChild(scrollChild)

    paintHeader()
    activeTab = "welcome"

    -- Circular minimap button (matches other Forever minimap icons)
    local mini = CreateFrame("Button", "PactboardMinimapButton", Minimap or UIParent)
    mini:SetSize(31, 31)
    mini:SetFrameStrata("MEDIUM")
    mini:SetMovable(true)
    mini:EnableMouse(true)
    mini:RegisterForDrag("LeftButton")
    local angle = (TP.db and TP.db.settings and TP.db.settings.minimapAngle) or 220
    local function placeMini(deg)
      if not Minimap then
        mini:SetPoint("CENTER", UIParent, "CENTER", 220, 0)
        return
      end
      local rad = math.rad(deg or 220)
      local r = (Minimap:GetWidth() / 2) + 8
      mini:ClearAllPoints()
      mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
    end
    placeMini(angle)
    local miniDragged = false
    mini:SetScript("OnDragStart", function(self)
      miniDragged = false
      self:SetScript("OnUpdate", function()
        miniDragged = true
        if not Minimap then
          return
        end
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        cx, cy = cx / scale, cy / scale
        local deg = math.deg(math.atan2(cy - my, cx - mx))
        TP.EnsureDB()
        TP.db.settings.minimapAngle = deg
        placeMini(deg)
      end)
    end)
    mini:SetScript("OnDragStop", function(self)
      self:SetScript("OnUpdate", nil)
    end)
    -- LibDBIcon layout. SpadeMini is the spade ONLY (no baked gold ring) —
    -- MiniMap-TrackingBorder supplies the single Forever ring (no double rim).
    local bg = mini:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = mini:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\Pactboard\\Media\\SpadeMini")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    mini.icon = icon
    local border = mini:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    mini.border = border
    pcall(function()
      mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
      local ht = mini:GetHighlightTexture()
      if ht then
        ht:SetAllPoints(mini)
        ht:SetBlendMode("ADD")
      end
    end)
    mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mini:SetScript("OnClick", function(_, button)
      if miniDragged then
        miniDragged = false
        return
      end
      if button == "RightButton" then
        TP.UI.ShowTab("welcome")
        return
      end
      local snap = TP.Attention and TP.Attention.Snapshot and TP.Attention.Snapshot()
      if snap and snap.total and snap.total > 0 and snap.tab then
        TP.UI.ShowTab(snap.tab)
      else
        TP.UI.Toggle()
      end
    end)
    mini:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine("Pactboard", 1, 0.82, 0.22)
      local glance = boardGlance()
      GameTooltip:AddLine(
        string.format(
          "%d crafts - %d trades open - %d pinned",
          glance.openC,
          glance.openT,
          glance.pinnedN
        ),
        0.93,
        0.90,
        0.84
      )
      if glance.myClaimed > 0 then
        GameTooltip:AddLine(string.format("%d claims involving you", glance.myClaimed), 0.95, 0.70, 0.25)
      end
      local snap = TP.Attention and TP.Attention.Snapshot and TP.Attention.Snapshot()
      if snap and snap.total and snap.total > 0 then
        GameTooltip:AddLine("Needs you:", 0.98, 0.74, 0.28)
        for i, line in ipairs(snap.lines or {}) do
          if i <= 5 then
            GameTooltip:AddLine("  " .. line, 0.93, 0.90, 0.84)
          end
        end
        GameTooltip:AddLine("Left-click opens that tab", 0.70, 0.66, 0.58)
      else
        GameTooltip:AddLine("Drag to move - Left toggle - Right Home", 0.70, 0.66, 0.58)
      end
      GameTooltip:Show()
    end)
    mini:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)
    if TP.Util then
      TP.Util.HookItemLinks()
    end
    TP.UI.ApplyMinimap()
  end)

  if not ok then
    TP.Print("|cffff6666Failed to build UI:|r " .. tostring(err))
    frame = nil
  end
end
