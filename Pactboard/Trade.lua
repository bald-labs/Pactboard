Pactboard = Pactboard or {}
local TP = Pactboard
TP.Trade = {}

function TP.Trade.List()
  TP.EnsureDB()
  local order = { open = 1, claimed = 2, done = 3 }
  table.sort(TP.db.trades, function(a, b)
    local ap, bp = a.pinned and 1 or 0, b.pinned and 1 or 0
    if ap ~= bp then
      return ap > bp
    end
    local ao, bo = order[a.status] or 9, order[b.status] or 9
    if ao == bo then
      return (a.created or 0) > (b.created or 0)
    end
    return ao < bo
  end)
  return TP.db.trades
end

function TP.Trade.CanPin(entry)
  if not entry then
    return false
  end
  local me = TP.PlayerKey()
  if me and entry.seller == me then
    return true
  end
  return (TP.CanManagePact and TP.CanManagePact()) or TP.IsOfficer()
end

function TP.Trade.TogglePin(id)
  TP.EnsureDB()
  for _, t in ipairs(TP.db.trades) do
    if t.id == id then
      if not TP.Trade.CanPin(t) then
        TP.Print("Only the seller or an officer can pin.")
        return
      end
      t.pinned = not t.pinned
      TP.Print(t.pinned and "Pinned trade to top of the board." or "Unpinned trade.")
      if TP.Comm then
        TP.Comm.BroadcastTrade(t)
      end
      if TP.UI then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Trade not found.")
end

local VALID_DELIVERY = { Mail = true, Meet = true, COD = true }

function TP.Trade.NormalizeDelivery(v)
  v = tostring(v or "Meet")
  if VALID_DELIVERY[v] then
    return v
  end
  local lower = v:lower()
  if lower:find("mail", 1, true) then
    return "Mail"
  end
  if lower:find("cod", 1, true) then
    return "COD"
  end
  return "Meet"
end

function TP.Trade.Post(item, price, note, delivery)
  item = TP.Util and TP.Util.TrimItem(item, 180) or tostring(item or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if item == "" then
    TP.Print("Trade needs an item name or link.")
    return
  end
  price = tostring(price or "Free to guild"):sub(1, 40)
  TP.EnsureDB()
  local entry = {
    id = TP.GenerateId("trade"),
    item = item,
    seller = TP.PlayerKey(),
    price = price,
    note = tostring(note or ""):sub(1, 120),
    delivery = TP.Trade.NormalizeDelivery(delivery),
    status = "open", -- open | claimed | done
    buyer = nil,
    created = TP.Now(),
  }
  table.insert(TP.db.trades, 1, entry)
  local shown = (TP.Util and TP.Util.PlainItemName(entry.item)) or entry.item
  TP.Print("Listed: " .. shown .. " (" .. entry.price .. ", " .. entry.delivery .. ")")
  if TP.Settings and TP.Settings.Get("announceGuild") and TP.Roster and TP.Roster.Announce then
    local noteBit = entry.note ~= "" and (" - " .. entry.note) or ""
    TP.Roster.Announce(
      string.format(
        "[Pactboard] Trade: %s (%s - %s)%s - /pact trade",
        shown,
        entry.price,
        entry.delivery,
        noteBit
      )
    )
  end
  if TP.Discord and TP.Discord.Trade then
    TP.Discord.Trade(entry)
  end
  if TP.Comm then TP.Comm.BroadcastTrade(entry) end
  if TP.UI then TP.UI.Refresh() end
end

function TP.Trade.Claim(id)
  TP.EnsureDB()
  for _, t in ipairs(TP.db.trades) do
    if t.id == id and t.status == "open" then
      if t.seller == TP.PlayerKey() then
        TP.Print("You cannot claim your own listing.")
        return
      end
      t.status = "claimed"
      t.buyer = TP.PlayerKey()
      local shown = (TP.Util and TP.Util.PlainItemName(t.item)) or t.item
      TP.Print("Claimed: " .. shown)
      if t.seller and TP.Roster then
        TP.Roster.Whisper(t.seller, string.format("[Pactboard] I claimed your trade: %s", shown))
      end
      if TP.Comm and TP.Comm.BroadcastAlert then
        TP.Comm.BroadcastAlert("trade", t.seller, shown, t.buyer)
      end
      if TP.Discord and TP.Discord.Alert then
        TP.Discord.Alert("trade", shown, t.buyer)
      end
      if TP.Comm then
        TP.Comm.BroadcastTrade(t)
      end
      if TP.UI and TP.UI.FocusBoard then
        TP.UI.FocusBoard("trade", "open")
      elseif TP.UI and TP.UI.Refresh then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Listing not found or already claimed.")
end

local function isFreePrice(price)
  local p = tostring(price or ""):lower()
  return p == "" or p:find("free", 1, true) ~= nil
end

function TP.Trade.Release(id)
  TP.EnsureDB()
  local me = TP.PlayerKey()
  local officer = (TP.CanManagePact and TP.CanManagePact()) or (TP.IsOfficer and TP.IsOfficer())
  for _, t in ipairs(TP.db.trades) do
    if t.id == id and t.status == "claimed" then
      if me ~= t.buyer and not officer then
        TP.Print("Only the buyer or an officer can release this claim.")
        return
      end
      local shown = (TP.Util and TP.Util.PlainItemName(t.item)) or t.item
      local was = t.buyer
      t.status = "open"
      t.buyer = nil
      TP.Print("Released trade: " .. tostring(shown) .. " (back to Open)")
      if t.seller and was and t.seller ~= was and TP.Roster and TP.Roster.Whisper then
        TP.Roster.Whisper(t.seller, string.format("[Pactboard] Released your trade: %s (open again)", shown))
      end
      if TP.Comm then
        TP.Comm.BroadcastTrade(t)
      end
      if TP.UI and TP.UI.FocusBoard then
        TP.UI.FocusBoard("trade", "open")
      elseif TP.UI and TP.UI.Refresh then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Listing not found or not claimed.")
end

function TP.Trade.Complete(id)
  TP.EnsureDB()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local weights = profile.weekWeights or {}
  for _, t in ipairs(TP.db.trades) do
    if t.id == id and t.status ~= "done" then
      local me = TP.PlayerKey()
      local officer = (TP.CanManagePact and TP.CanManagePact()) or (TP.IsOfficer and TP.IsOfficer())
      if me ~= t.seller and me ~= t.buyer and not officer then
        TP.Print("Only seller, buyer, or an officer can complete this.")
        return
      end
      t.status = "done"
      t.doneAt = TP.Now()
      local free = isFreePrice(t.price)
      local pts = free and (weights.tradeFreeCompleted or 2) or (weights.tradePricedCompleted or 1)
      -- Seller gets contribution for moving goods through the commons
      TP.DB.AddContribution(t.seller, pts, free and "tradeFreeCompleted" or "tradePricedCompleted", {
        item = t.item,
        id = t.id,
      })
      local who = TP.ShortName(TP.PersonKeyForPlayer(t.seller))
      local shown = (TP.Util and TP.Util.PlainItemName(t.item)) or t.item
      TP.Print(string.format("Trade done: %s (+%d to %s)", shown, pts, who))
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast(string.format("Trade done - +%d life to %s", pts, who), 4)
      end
      if TP.Comm then TP.Comm.BroadcastTrade(t) end
      if TP.UI then TP.UI.Refresh() end
      return
    end
  end
  TP.Print("Listing not found.")
end

function TP.Trade.Cancel(id)
  TP.EnsureDB()
  for i, t in ipairs(TP.db.trades) do
    if t.id == id then
      local me = TP.PlayerKey()
      if me ~= t.seller and not TP.IsOfficer() then
        TP.Print("Only the seller or an officer can cancel.")
        return
      end
      table.remove(TP.db.trades, i)
      TP.Print("Listing removed.")
      if TP.Comm and TP.Comm.BroadcastTradeDel then
        TP.Comm.BroadcastTradeDel(id)
      end
      if TP.UI then TP.UI.Refresh() end
      return
    end
  end
end

function TP.Trade.Purge(opts)
  if not TP.IsOfficer() and not (TP.CanManagePact and TP.CanManagePact()) then
    TP.Print("Officers only.")
    return 0
  end
  opts = opts or { done = true, stale = true }
  TP.EnsureDB()
  local removed = 0
  local keep = {}
  for _, t in ipairs(TP.db.trades) do
    local drop = false
    if opts.done and t.status == "done" then
      drop = true
    elseif opts.stale and TP.Util and TP.Util.IsStale(t.created, t.status) then
      drop = true
    end
    if drop then
      removed = removed + 1
      if TP.Comm and TP.Comm.BroadcastTradeDel then
        TP.Comm.BroadcastTradeDel(t.id)
      end
    else
      table.insert(keep, t)
    end
  end
  TP.db.trades = keep
  TP.Print(string.format("Purged %d trade(s).", removed))
  if TP.UI then
    TP.UI.Refresh()
  end
  return removed
end
