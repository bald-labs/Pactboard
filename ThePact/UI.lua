--[[
  The Pact UI — Forever-safe black/gold guild desk.
  Custom chrome (no red UIPanel buttons). Lead tab for officers.
]]

ThePact = ThePact or {}
local TP = ThePact
TP.UI = {}

local TAB_ORDER = { "welcome", "atlas", "craft", "trade", "week", "lead" }
local TAB_LABELS = {
  welcome = "Welcome",
  atlas = "Atlas",
  craft = "Craft",
  trade = "Trade",
  week = "This Week",
  lead = "Lead",
}

local GOLD = { 0.95, 0.78, 0.20 }
local CREAM = { 0.93, 0.90, 0.84 }
local MUTED = { 0.58, 0.54, 0.46 }
local GOOD = { 0.45, 0.82, 0.55 }
local WARN = { 0.95, 0.70, 0.25 }
local BAD = { 0.90, 0.40, 0.35 }
local INK = { 0.03, 0.03, 0.03 }

local frame, scroll, scrollChild, tabButtons, activeTab
local textPool, rowPool, editBoxes, chrome = {}, {}, {}, {}

local WEIGHT_LABELS = {
  craftFulfilled = "Craft done",
  tradeFreeCompleted = "Free trade",
  tradePricedCompleted = "Priced trade",
}

local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    TP.Print("|cffff6666UI error:|r " .. tostring(err))
  end
  return ok
end

local function paint(f, a, ba, edge)
  if not f.SetBackdrop then
    Mixin(f, BackdropTemplateMixin)
  end
  f:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = edge or 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
  })
  f:SetBackdropColor(INK[1], INK[2], INK[3], a or 0.97)
  f:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], ba or 0.55)
end

local function paintSoft(f, a)
  paint(f, a or 0.94, 0.28, 1)
  f:SetBackdropColor(0.07, 0.07, 0.07, a or 0.94)
end

local function hideAll(pool)
  for _, w in ipairs(pool) do
    w:Hide()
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

local function styleActionButton(b)
  if b._pactStyled then
    return
  end
  b._pactStyled = true
  if not b.SetBackdrop then
    Mixin(b, BackdropTemplateMixin)
  end
  b:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
  })
  b:SetBackdropColor(0.14, 0.10, 0.05, 1)
  b:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.75)
  local fs = b:GetFontString()
  if not fs then
    fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b:SetFontString(fs)
    fs:SetPoint("CENTER")
  end
  fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  b:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.22, 0.16, 0.06, 1)
    self:SetBackdropBorderColor(1, 0.88, 0.35, 1)
  end)
  b:SetScript("OnLeave", function(self)
    if self:IsEnabled() then
      self:SetBackdropColor(0.14, 0.10, 0.05, 1)
      self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.75)
    end
  end)
  b:SetScript("OnDisable", function(self)
    self:SetBackdropColor(0.08, 0.08, 0.08, 1)
    self:SetBackdropBorderColor(0.35, 0.32, 0.25, 0.6)
    local s = self:GetFontString()
    if s then
      s:SetTextColor(0.5, 0.46, 0.38)
    end
  end)
  b:SetScript("OnEnable", function(self)
    self:SetBackdropColor(0.14, 0.10, 0.05, 1)
    self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.75)
    local s = self:GetFontString()
    if s then
      s:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    end
  end)
  b:SetNormalTexture("")
  b:SetPushedTexture("")
  b:SetHighlightTexture("")
  b:SetDisabledTexture("")
end

local function makeButton(parent, name)
  local b = CreateFrame("Button", name, parent, "BackdropTemplate")
  styleActionButton(b)
  return b
end

local function getRow(i)
  if not rowPool[i] then
    local row = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    paintSoft(row, 0.96)
    row.accent = row:CreateTexture(nil, "ARTWORK")
    row.accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.accent:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.9)
    row.accent:SetWidth(3)
    row.accent:SetPoint("TOPLEFT", 1, -1)
    row.accent:SetPoint("BOTTOMLEFT", 1, 1)

    row.badgeBg = CreateFrame("Frame", nil, row, "BackdropTemplate")
    paint(row.badgeBg, 1, 0.5, 1)
    row.badgeBg:SetBackdropColor(0.12, 0.12, 0.10, 1)
    row.badgeBg:SetHeight(18)
    row.badgeBg:SetPoint("TOPRIGHT", -8, -8)
    row.badge = row.badgeBg:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.badge:SetPoint("CENTER")
    row.badge:SetTextColor(GOOD[1], GOOD[2], GOOD[3])

    row.title = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.title:SetPoint("TOPLEFT", 14, -9)
    row.title:SetPoint("RIGHT", row.badgeBg, "LEFT", -10, 0)
    row.title:SetJustifyH("LEFT")
    row.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    row.body = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.body:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -5)
    row.body:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    row.body:SetJustifyH("LEFT")
    row.body:SetWordWrap(true)
    row.body:SetTextColor(CREAM[1], CREAM[2], CREAM[3])

    row.meta = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    row.meta:SetPoint("BOTTOMLEFT", 14, 10)
    row.meta:SetTextColor(MUTED[1], MUTED[2], MUTED[3])

    row.btn = makeButton(row)
    row.btn:SetSize(78, 22)
    row.btn:SetPoint("BOTTOMRIGHT", -10, 8)

    row.btn2 = makeButton(row)
    row.btn2:SetSize(78, 22)
    row.btn2:SetPoint("RIGHT", row.btn, "LEFT", -6, 0)
    row.btn2:Hide()

    rowPool[i] = row
  end
  return rowPool[i]
end

local function getEdit(name, width)
  if not editBoxes[name] then
    local wrap = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    paint(wrap, 0.98, 0.4, 1)
    wrap:SetBackdropColor(0.05, 0.05, 0.05, 1)
    wrap:SetHeight(28)
    wrap:SetWidth(width or 200)
    local eb = CreateFrame("EditBox", "ThePactEdit_" .. name, wrap)
    eb:SetAutoFocus(false)
    eb:SetFontObject("GameFontHighlight")
    eb:SetTextInsets(8, 8, 0, 0)
    eb:SetPoint("TOPLEFT", 2, -3)
    eb:SetPoint("BOTTOMRIGHT", -2, 3)
    eb:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
    eb:SetScript("OnEscapePressed", function(self)
      self:ClearFocus()
    end)
    wrap.edit = eb
    editBoxes[name] = wrap
  end
  editBoxes[name]:SetWidth(width or 200)
  return editBoxes[name]
end

local function hideEdits()
  for _, w in pairs(editBoxes) do
    w:Hide()
  end
end

local function hideChrome()
  for _, b in pairs(chrome) do
    if type(b) == "table" and b.Hide then
      b:Hide()
    end
  end
end

local function btn(key, label, w)
  if not chrome[key] then
    chrome[key] = makeButton(scrollChild)
  end
  chrome[key]:SetSize(w or 110, 26)
  chrome[key]:SetText(label)
  local fs = chrome[key]:GetFontString()
  if fs then
    fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  end
  return chrome[key]
end

local function reset()
  hideAll(textPool)
  hideAll(rowPool)
  hideEdits()
  hideChrome()
  chrome._y = -6
  chrome._ti = 0
  chrome._ri = 0
end

local function y()
  return chrome._y or -6
end

local function bump(dy)
  chrome._y = y() - dy
end

local function addText(text, template, color, width)
  chrome._ti = (chrome._ti or 0) + 1
  local fs = getText(chrome._ti, template)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  fs:SetWidth(width or 560)
  fs:SetText(text or "")
  color = color or CREAM
  fs:SetTextColor(color[1], color[2], color[3])
  fs:Show()
  bump(fs:GetStringHeight() + 7)
  return fs
end

local function addRule()
  chrome._ti = (chrome._ti or 0) + 1
  -- reuse text pool index for spacing; draw a thin gold line via a chrome frame
  local key = "_rule" .. tostring(chrome._ti)
  if not chrome[key] then
    chrome[key] = scrollChild:CreateTexture(nil, "ARTWORK")
    chrome[key]:SetTexture("Interface\\Buttons\\WHITE8X8")
    chrome[key]:SetHeight(1)
  end
  local tex = chrome[key]
  tex:ClearAllPoints()
  tex:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  tex:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -14, y())
  tex:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.28)
  tex:Show()
  bump(10)
end

local function addCard(opts)
  chrome._ri = (chrome._ri or 0) + 1
  local row = getRow(chrome._ri)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 12, y())
  row:SetPoint("RIGHT", scrollChild, "RIGHT", -8, 0)
  row.title:SetText(opts.title or "")
  row.body:SetText(opts.body or "")
  row.meta:SetText(opts.meta or "")

  if opts.badge and opts.badge ~= "" then
    row.badge:SetText("  " .. opts.badge .. "  ")
    local bc = opts.badgeColor or GOOD
    row.badge:SetTextColor(bc[1], bc[2], bc[3])
    row.badgeBg:SetWidth(math.max(56, row.badge:GetStringWidth() + 12))
    row.badgeBg:Show()
    row.badge:Show()
  else
    row.badgeBg:Hide()
    row.badge:Hide()
  end

  local h = 18 + row.title:GetStringHeight() + 6 + math.max(row.body:GetStringHeight(), 10) + 28
  if opts.meta and opts.meta ~= "" then
    h = h + 4
  end
  row:SetHeight(h)

  if opts.btn and opts.onClick then
    row.btn:Show()
    row.btn:SetText(opts.btn)
    row.btn:SetScript("OnClick", opts.onClick)
  else
    row.btn:Hide()
  end
  if opts.btn2 and opts.onClick2 then
    row.btn2:Show()
    row.btn2:SetText(opts.btn2)
    row.btn2:SetScript("OnClick", opts.onClick2)
  else
    row.btn2:Hide()
  end
  row:Show()
  bump(h + 7)
end

local function finish()
  scrollChild:SetHeight(math.max(520, -y() + 28))
  if scroll then
    scroll:SetVerticalScroll(0)
  end
end

local function profile()
  return (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or ThePactProfile or {}
end

local function refreshTabs()
  if not tabButtons then
    return
  end
  for id, b in pairs(tabButtons) do
    local on = id == activeTab
    if id == "lead" and not (TP.CanManagePact and TP.CanManagePact()) then
      b:Hide()
    else
      b:Show()
    end
    if on then
      b:SetBackdropColor(0.18, 0.14, 0.06, 1)
      b:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.95)
      b.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
      b.underline:Show()
    else
      b:SetBackdropColor(0.06, 0.06, 0.06, 1)
      b:SetBackdropBorderColor(0.35, 0.30, 0.18, 0.55)
      b.label:SetTextColor(CREAM[1] * 0.85, CREAM[2] * 0.85, CREAM[3] * 0.85)
      b.underline:Hide()
    end
  end
end

local function paintHeader()
  local p = profile()
  frame.brand:SetText("The Pact")
  frame.guild:SetText(p.guildName or "Mercenary Pact")
  frame.tagline:SetText(p.tagline or "Earn your keep.")
  frame.role:SetText(TP.Officers and TP.Officers.RoleLabel() or "")
  if frame.discordBtn then
    frame.discordBtn:SetText(p.discordLabel or "Discord")
  end
  if tabButtons and tabButtons.lead then
    if TP.CanManagePact and TP.CanManagePact() then
      tabButtons.lead:Show()
    else
      tabButtons.lead:Hide()
      if activeTab == "lead" then
        activeTab = "welcome"
      end
    end
  end
  refreshTabs()
end

local function renderWelcome()
  reset()
  local p = profile()
  addText("Welcome", "GameFontNormalLarge", GOLD)
  addText(
    "Guild desk for " .. (p.guildName or "Mercenary Pact") .. ". Discord for voice — this window for crafts, trades, alts, and ranks.",
    "GameFontHighlight",
    CREAM,
    560
  )
  addRule()
  for _, page in ipairs(TP.Welcome.Pages()) do
    addCard({ title = page.title, body = page.body })
  end
  addText("First steps", "GameFontNormal", GOLD)
  for _, item in ipairs(TP.Welcome.Checklist()) do
    addText("  ·  " .. item, "GameFontHighlight", CREAM)
  end
  bump(8)
  local d = btn("discordCta", p.discordLabel or "Join Discord", 150)
  d:ClearAllPoints()
  d:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  d:SetScript("OnClick", TP.OpenDiscord)
  d:Show()
  bump(34)
  addText("/thepact   /pact   /tp", "GameFontDisableSmall", MUTED)
  TP.Welcome.MarkSeen()
  finish()
end

local function renderAtlas()
  reset()
  addText("Atlas", "GameFontNormalLarge", GOLD)
  addText(
    "Verify alts: request on your main, log onto the alt, Confirm. Officers can force-verify on Lead.",
    "GameFontHighlight",
    CREAM
  )
  addRule()

  local mine = TP.Atlas.PendingForMe()
  if #mine > 0 then
    addText("Confirm these (you are the alt)", "GameFontNormal", WARN)
    for _, p in ipairs(mine) do
      local pending = p
      addCard({
        title = "Link to main: " .. TP.ShortName(pending.main),
        body = "Code " .. tostring(pending.code) .. " — confirming proves you control this character.",
        badge = "PENDING",
        badgeColor = WARN,
        btn = "Confirm",
        onClick = function()
          TP.Atlas.ConfirmPending(pending.id)
        end,
      })
    end
  end

  addText("Request an alt link", "GameFontNormal", GOLD)
  local claim = getEdit("atlasAlt", 240)
  claim:ClearAllPoints()
  claim:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  claim:Show()
  claim.edit:SetText("")
  local go = btn("claimBtn", "Request link", 120)
  go:ClearAllPoints()
  go:SetPoint("LEFT", claim, "RIGHT", 8, 0)
  go:SetScript("OnClick", function()
    TP.Atlas.RequestAltLink(claim.edit:GetText())
    claim.edit:SetText("")
  end)
  go:Show()
  bump(34)
  addText("Alt character name", "GameFontDisableSmall", MUTED)

  local note = getEdit("atlasNote", 380)
  note:ClearAllPoints()
  note:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  note:Show()
  local me = TP.Atlas.Get(TP.PersonKeyForPlayer(TP.PlayerKey()))
  note.edit:SetText((me and me.publicNote) or "")
  local saveNote = btn("noteBtn", "Save note", 100)
  saveNote:ClearAllPoints()
  saveNote:SetPoint("LEFT", note, "RIGHT", 8, 0)
  saveNote:SetScript("OnClick", function()
    TP.Atlas.SetPublicNote(note.edit:GetText())
  end)
  saveNote:Show()
  bump(36)

  local outgoing = {}
  local myKey = TP.PlayerKey()
  for _, p in ipairs(TP.Atlas.PendingList()) do
    if p.main == myKey then
      table.insert(outgoing, p)
    end
  end
  if #outgoing > 0 then
    addText("Waiting on alt login", "GameFontNormal", WARN)
    for _, p in ipairs(outgoing) do
      local pend = p
      addCard({
        title = TP.ShortName(pend.alt),
        body = "Log onto this alt and hit Confirm. Code " .. tostring(pend.code),
        badge = "PENDING",
        badgeColor = WARN,
        btn = "Cancel",
        onClick = function()
          TP.Atlas.CancelPending(pend.id)
        end,
      })
    end
  end

  addText("Guild roster", "GameFontNormal", GOLD)
  local list = TP.Atlas.List()
  if #list == 0 then
    addCard({ title = "No cards yet", body = "Open The Pact on your main and request an alt link." })
  else
    for _, row in ipairs(list) do
      local prog = TP.Ranks.Progress(row.main)
      local bits = {}
      for _, a in ipairs(row.alts) do
        table.insert(bits, TP.ShortName(a.key) .. (a.verified and " (ok)" or " (unverified)"))
      end
      local altLine = #bits > 0 and table.concat(bits, "  ·  ") or "No alts linked"
      local body = (row.publicNote ~= "" and row.publicNote .. "\n" or "") .. altLine
      if TP.CanManagePact and TP.CanManagePact() and row.officerNote ~= "" then
        body = body .. "\nOfficer: " .. row.officerNote
      end
      local allVerified = true
      for _, a in ipairs(row.alts) do
        if not a.verified then
          allVerified = false
          break
        end
      end
      local badge, badgeColor = "", GOOD
      if #row.alts == 0 then
        badge = "MAIN"
        badgeColor = MUTED
      elseif allVerified then
        badge = "VERIFIED"
        badgeColor = GOOD
      else
        badge = "CHECK"
        badgeColor = WARN
      end
      addCard({
        title = string.format("%s  ·  %s", TP.ShortName(row.main), prog.current and prog.current.name or "?"),
        body = body,
        meta = string.format("%d lifetime", prog.score),
        badge = badge,
        badgeColor = badgeColor,
      })
    end
  end
  finish()
end

local function renderCraft()
  reset()
  local p = profile()
  addText("Craft", "GameFontNormalLarge", GOLD)
  addText("Post what you need. Claiming and completing earns contribution.", "GameFontHighlight", CREAM)
  if p.craftPolicy and p.craftPolicy ~= "" then
    addText(p.craftPolicy, "GameFontDisableSmall", MUTED)
  end
  addRule()

  local item = getEdit("craftItem", 250)
  local note = getEdit("craftNote", 180)
  item:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  note:SetPoint("LEFT", item, "RIGHT", 8, 0)
  item:Show()
  note:Show()
  local req = btn("craftReq", "Request", 90)
  req:ClearAllPoints()
  req:SetPoint("LEFT", note, "RIGHT", 8, 0)
  req:SetScript("OnClick", function()
    TP.Craft.Post(item.edit:GetText(), true, note.edit:GetText())
    item.edit:SetText("")
    note.edit:SetText("")
  end)
  req:Show()
  bump(34)
  addText("Item / enchant               optional note", "GameFontDisableSmall", MUTED)
  bump(4)

  local any = false
  local me = TP.PlayerKey()
  for _, c in ipairs(TP.Craft.List()) do
    if c.status ~= "done" or (c.doneAt and (TP.Now() - c.doneAt) < 86400) then
      any = true
      local label, handler, label2, handler2
      if c.status == "open" then
        label, handler = "Claim", function()
          TP.Craft.Claim(c.id)
        end
        if c.requester == me or (TP.IsOfficer and TP.IsOfficer()) then
          label2, handler2 = "Cancel", function()
            TP.Craft.Cancel(c.id)
          end
        end
      elseif c.status == "claimed" then
        label, handler = "Done", function()
          TP.Craft.Complete(c.id)
        end
      end
      local bc = c.status == "open" and GOOD or (c.status == "claimed" and WARN or MUTED)
      local noteBit = (c.note and c.note ~= "") and ("\n" .. c.note) or ""
      addCard({
        title = c.item,
        body = string.format(
          "%s%s%s",
          TP.ShortName(c.requester),
          c.crafter and ("  >  " .. TP.ShortName(c.crafter)) or "",
          noteBit
        ),
        meta = c.matsReady and "Mats ready" or "Mats TBD",
        badge = string.upper(c.status),
        badgeColor = bc,
        btn = label,
        onClick = handler,
        btn2 = label2,
        onClick2 = handler2,
      })
    end
  end
  if not any then
    addCard({ title = "Queue empty", body = "No open requests. Post the first one above." })
  end
  finish()
end

local function renderTrade()
  reset()
  local p = profile()
  addText("Trade", "GameFontNormalLarge", GOLD)
  addText("Guild BoEs and mats. Free to guild pays more contribution.", "GameFontHighlight", CREAM)
  if p.tradePolicy and p.tradePolicy ~= "" then
    addText(p.tradePolicy, "GameFontDisableSmall", MUTED)
  end
  addRule()

  local item = getEdit("tradeItem", 180)
  local price = getEdit("tradePrice", 130)
  local note = getEdit("tradeNote", 150)
  item:ClearAllPoints()
  price:ClearAllPoints()
  note:ClearAllPoints()
  item:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  price:SetPoint("LEFT", item, "RIGHT", 8, 0)
  note:SetPoint("LEFT", price, "RIGHT", 8, 0)
  item:Show()
  price:Show()
  note:Show()
  if price.edit:GetText() == "" then
    price.edit:SetText("Free to guild")
  end
  local listBtn = btn("tradeList", "List", 70)
  listBtn:ClearAllPoints()
  listBtn:SetPoint("LEFT", note, "RIGHT", 8, 0)
  listBtn:SetScript("OnClick", function()
    TP.Trade.Post(item.edit:GetText(), price.edit:GetText(), note.edit:GetText())
    item.edit:SetText("")
    note.edit:SetText("")
    price.edit:SetText("Free to guild")
  end)
  listBtn:Show()
  bump(34)
  addText("Item                    price                    note", "GameFontDisableSmall", MUTED)
  bump(4)

  local any = false
  local me = TP.PlayerKey()
  for _, t in ipairs(TP.Trade.List()) do
    if t.status ~= "done" or (t.doneAt and (TP.Now() - t.doneAt) < 86400) then
      any = true
      local label, handler, label2, handler2
      if t.status == "open" then
        if t.seller ~= me then
          label, handler = "Claim", function()
            TP.Trade.Claim(t.id)
          end
        end
        if t.seller == me or (TP.IsOfficer and TP.IsOfficer()) then
          label2, handler2 = "Cancel", function()
            TP.Trade.Cancel(t.id)
          end
          if not label then
            label, handler = label2, handler2
            label2, handler2 = nil, nil
          end
        end
      elseif t.status == "claimed" then
        label, handler = "Done", function()
          TP.Trade.Complete(t.id)
        end
      end
      local noteBit = (t.note and t.note ~= "") and ("\n" .. t.note) or ""
      addCard({
        title = t.item,
        body = string.format(
          "%s%s%s",
          TP.ShortName(t.seller),
          t.buyer and ("  >  " .. TP.ShortName(t.buyer)) or "",
          noteBit
        ),
        meta = t.price,
        badge = string.upper(t.status),
        badgeColor = t.status == "open" and GOOD or WARN,
        btn = label,
        onClick = handler,
        btn2 = label2,
        onClick2 = handler2,
      })
    end
  end
  if not any then
    addCard({ title = "Board empty", body = "List a BoE or mat stack for the guild." })
  end
  finish()
end

local function renderWeek()
  reset()
  local selfProg = TP.Ranks.Progress(TP.PlayerKey())
  local selfKey = TP.PersonKeyForPlayer(TP.PlayerKey())
  local weekPts = TP.db.week.scores[selfKey] or 0
  addText("This Week  ·  " .. TP.Week.Id(), "GameFontNormalLarge", GOLD)
  addText("More activity and contribution = rank up.", "GameFontHighlight", CREAM)
  addRule()

  local filled = math.floor((selfProg.next and selfProg.pct or 1) * 20 + 0.5)
  filled = math.max(0, math.min(20, filled))
  local bar = string.rep("=", filled) .. string.rep("-", 20 - filled)
  local nextLine = selfProg.next
      and string.format("Next %s in %d pts", selfProg.next.name, selfProg.next.minLifetime - selfProg.score)
    or "Top rank"

  addCard({
    title = "You  ·  " .. (selfProg.current and selfProg.current.name or "?"),
    body = string.format("Week %d    Lifetime %d\n%s\n[%s]", weekPts, selfProg.score, nextLine, bar),
    badge = "YOU",
    badgeColor = GOLD,
  })

  addText("Ladder", "GameFontNormal", GOLD)
  for _, r in ipairs(TP.Ranks.List()) do
    local mark = (selfProg.current and selfProg.current.id == r.id) and "  <- you" or ""
    addText(string.format("  %s — %d lifetime%s", r.name, r.minLifetime or 0, mark), "GameFontHighlight", CREAM)
  end
  bump(6)

  if TP.IsOfficer() or (TP.CanManagePact and TP.CanManagePact()) then
    addText("Promotion ready", "GameFontNormal", GOLD)
    local candidates = TP.Ranks.PromotionCandidates()
    if #candidates == 0 then
      addCard({ title = "Clear", body = "No one waiting on a promote." })
    else
      for _, cand in ipairs(candidates) do
        local person = cand.personKey
        addCard({
          title = TP.ShortName(person) .. " earned " .. cand.current.name,
          body = cand.score .. " lifetime",
          badge = "READY",
          badgeColor = GOOD,
          btn = "Promote",
          onClick = function()
            TP.Ranks.PromoteToEarned(person)
          end,
        })
      end
    end
  end

  addText("Standings", "GameFontNormal", GOLD)
  local rank = 0
  local scores = TP.Week.Scores()
  if #scores == 0 then
    addCard({ title = "Quiet week", body = "Complete crafts and trades to climb the board." })
  else
    for _, row in ipairs(scores) do
      rank = rank + 1
      if rank > 12 then
        break
      end
      addCard({
        title = string.format("#%d  %s  ·  %s", rank, TP.ShortName(row.person), row.rankName),
        body = string.format("Week %d    Life %d", row.week, row.life),
      })
    end
  end
  finish()
end

local function renderLead()
  reset()
  if not (TP.CanManagePact and TP.CanManagePact()) then
    addText("Lead", "GameFontNormalLarge", GOLD)
    addText("Officers and the guild leader only.", "GameFontHighlight", CREAM)
    finish()
    return
  end

  local p = profile()
  addText("Lead  ·  " .. TP.Officers.RoleLabel(), "GameFontNormalLarge", GOLD)
  addText("Edit live guild settings. Changes sync to members running The Pact.", "GameFontHighlight", CREAM)
  addRule()

  local function field(label, key, width)
    addText(label, "GameFontNormal", GOLD)
    local e = getEdit("lead_" .. key, width or 420)
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
    e:Show()
    e.edit:SetText(tostring(p[key] or ""))
    local save = btn("save_" .. key, "Save", 70)
    save:ClearAllPoints()
    save:SetPoint("LEFT", e, "RIGHT", 8, 0)
    save:SetScript("OnClick", function()
      TP.Profile.SetField(key, e.edit:GetText())
      TP.Print("Saved " .. key)
    end)
    save:Show()
    bump(36)
  end

  field("Display guild name", "guildName", 400)
  field("Tagline", "tagline", 400)
  field("Discord invite URL", "discordInvite", 400)
  field("Craft policy", "craftPolicy", 400)
  field("Trade policy", "tradePolicy", 400)

  bump(2)
  addText("Contribution weights", "GameFontNormal", GOLD)
  local weights = p.weekWeights or {}
  for _, key in ipairs({ "craftFulfilled", "tradeFreeCompleted", "tradePricedCompleted" }) do
    local e = getEdit("w_" .. key, 70)
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
    e:Show()
    e.edit:SetText(tostring(weights[key] or 0))
    local save = btn("sw_" .. key, "Set " .. (WEIGHT_LABELS[key] or key), 150)
    save:ClearAllPoints()
    save:SetPoint("LEFT", e, "RIGHT", 8, 0)
    save:SetScript("OnClick", function()
      TP.Officers.SetWeight(key, e.edit:GetText())
    end)
    save:Show()
    bump(34)
  end

  bump(2)
  addText("Rank thresholds (lifetime)", "GameFontNormal", GOLD)
  for _, r in ipairs(TP.Ranks.List()) do
    local e = getEdit("rank_" .. r.id, 70)
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
    e:Show()
    e.edit:SetText(tostring(r.minLifetime or 0))
    local save = btn("sr_" .. r.id, "Set " .. r.name, 130)
    save:ClearAllPoints()
    save:SetPoint("LEFT", e, "RIGHT", 8, 0)
    local rankId = r.id
    save:SetScript("OnClick", function()
      TP.Officers.SetRankMin(rankId, e.edit:GetText())
    end)
    save:Show()
    bump(34)
  end

  bump(4)
  addText("Pending alt verifications", "GameFontNormal", GOLD)
  local pending = TP.Atlas.PendingList()
  if #pending == 0 then
    addCard({ title = "None", body = "No pending alt links." })
  else
    for _, pend in ipairs(pending) do
      local item = pend
      addCard({
        title = TP.ShortName(item.main) .. "  >  " .. TP.ShortName(item.alt),
        body = "Code " .. tostring(item.code) .. " — waiting for alt confirm, or force-verify.",
        badge = "PENDING",
        badgeColor = WARN,
        btn = "Force OK",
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

  bump(4)
  addText("Manual verify", "GameFontNormal", GOLD)
  local mainE = getEdit("ov_main", 160)
  local altE = getEdit("ov_alt", 160)
  mainE:ClearAllPoints()
  altE:ClearAllPoints()
  mainE:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  altE:SetPoint("LEFT", mainE, "RIGHT", 8, 0)
  mainE:Show()
  altE:Show()
  mainE.edit:SetText("")
  altE.edit:SetText("")
  local ov = btn("ov_btn", "Verify pair", 110)
  ov:ClearAllPoints()
  ov:SetPoint("LEFT", altE, "RIGHT", 8, 0)
  ov:SetScript("OnClick", function()
    TP.Atlas.OfficerVerify(mainE.edit:GetText(), altE.edit:GetText())
  end)
  ov:Show()
  bump(34)
  addText("Main name          Alt name", "GameFontDisableSmall", MUTED)

  bump(4)
  addText("Officer note on a member", "GameFontNormal", GOLD)
  local whoE = getEdit("on_who", 160)
  local noteE = getEdit("on_note", 280)
  whoE:ClearAllPoints()
  noteE:ClearAllPoints()
  whoE:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  noteE:SetPoint("LEFT", whoE, "RIGHT", 8, 0)
  whoE:Show()
  noteE:Show()
  whoE.edit:SetText("")
  noteE.edit:SetText("")
  local onSave = btn("on_save", "Save note", 100)
  onSave:ClearAllPoints()
  onSave:SetPoint("LEFT", noteE, "RIGHT", 8, 0)
  onSave:SetScript("OnClick", function()
    TP.Atlas.SetOfficerNote(whoE.edit:GetText(), noteE.edit:GetText())
  end)
  onSave:Show()
  bump(34)
  addText("Character          note", "GameFontDisableSmall", MUTED)

  bump(10)
  local resetBtn = btn("resetWeek", "Reset week board", 150)
  resetBtn:ClearAllPoints()
  resetBtn:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 14, y())
  resetBtn:SetScript("OnClick", function()
    TP.Week.Reset()
    TP.Print("Weekly board cleared.")
  end)
  resetBtn:Show()
  bump(36)

  finish()
end

local renderers = {
  welcome = renderWelcome,
  atlas = renderAtlas,
  craft = renderCraft,
  trade = renderTrade,
  week = renderWeek,
  lead = renderLead,
}

local function setTab(tab)
  if tab == "lead" and not (TP.CanManagePact and TP.CanManagePact()) then
    tab = "welcome"
  end
  activeTab = tab
  paintHeader()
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
    frame:SetSize(700, 640)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetFrameStrata("DIALOG")
    frame:Hide()
    paint(frame, 0.98, 0.7, 1)
    tinsert(UISpecialFrames, "ThePactFrame")

    -- gold top bar
    local topBar = frame:CreateTexture(nil, "ARTWORK")
    topBar:SetTexture("Interface\\Buttons\\WHITE8X8")
    topBar:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.18)
    topBar:SetPoint("TOPLEFT", 1, -1)
    topBar:SetPoint("TOPRIGHT", -1, -1)
    topBar:SetHeight(52)

    local leftRail = frame:CreateTexture(nil, "ARTWORK")
    leftRail:SetTexture("Interface\\Buttons\\WHITE8X8")
    leftRail:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.85)
    leftRail:SetWidth(3)
    leftRail:SetPoint("TOPLEFT", 1, -1)
    leftRail:SetPoint("BOTTOMLEFT", 1, 1)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    frame.brand = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.brand:SetPoint("TOPLEFT", 18, -10)
    frame.brand:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    frame.guild = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.guild:SetPoint("LEFT", frame.brand, "RIGHT", 10, 0)
    frame.guild:SetTextColor(CREAM[1], CREAM[2], CREAM[3])

    frame.tagline = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.tagline:SetPoint("TOPLEFT", frame.brand, "BOTTOMLEFT", 0, -1)
    frame.tagline:SetTextColor(MUTED[1], MUTED[2], MUTED[3])

    frame.role = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.role:SetPoint("TOPRIGHT", -40, -14)
    frame.role:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    local rule = frame:CreateTexture(nil, "ARTWORK")
    rule:SetTexture("Interface\\Buttons\\WHITE8X8")
    rule:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.45)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 14, -52)
    rule:SetPoint("TOPRIGHT", -14, -52)

    tabButtons = {}
    local x = 14
    for _, id in ipairs(TAB_ORDER) do
      local b = CreateFrame("Button", nil, frame, "BackdropTemplate")
      paint(b, 1, 0.45, 1)
      b:SetSize(92, 26)
      b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -58)
      b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      b.label:SetPoint("CENTER", 0, 1)
      b.label:SetText(TAB_LABELS[id])
      b.underline = b:CreateTexture(nil, "OVERLAY")
      b.underline:SetTexture("Interface\\Buttons\\WHITE8X8")
      b.underline:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
      b.underline:SetHeight(2)
      b.underline:SetPoint("BOTTOMLEFT", 6, 2)
      b.underline:SetPoint("BOTTOMRIGHT", -6, 2)
      b.underline:Hide()
      b:SetScript("OnClick", function()
        setTab(id)
      end)
      b:SetScript("OnEnter", function(self)
        if id ~= activeTab then
          self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.8)
        end
      end)
      b:SetScript("OnLeave", function()
        refreshTabs()
      end)
      tabButtons[id] = b
      x = x + 96
    end

    local discordBtn = makeButton(frame)
    discordBtn:SetSize(84, 26)
    discordBtn:SetPoint("TOPRIGHT", -36, -58)
    discordBtn:SetText("Discord")
    discordBtn:SetScript("OnClick", TP.OpenDiscord)
    frame.discordBtn = discordBtn

    local panel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", 12, -92)
    panel:SetPoint("BOTTOMRIGHT", -12, 12)
    paint(panel, 0.96, 0.35, 1)
    panel:SetBackdropColor(0.045, 0.045, 0.045, 0.98)

    scroll = CreateFrame("ScrollFrame", "ThePactScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)

    scrollChild = CreateFrame("Frame", nil, scroll)
    scrollChild:SetSize(620, 1400)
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
      GameTooltip:AddLine("Left-click open  ·  Right-click Welcome", 0.8, 0.8, 0.8)
      GameTooltip:Show()
    end)
    mini:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)
  end)

  if not ok then
    TP.Print("|cffff6666Failed to build UI:|r " .. tostring(err))
    frame = nil
  end
end
