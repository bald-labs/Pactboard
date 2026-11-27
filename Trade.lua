Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.Trade = {}

function GH.Trade.List()
  GH.EnsureDB()
  return GH.db.trades
end

function GH.Trade.Post(item, price, note)
  item = tostring(item or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if item == "" then
    GH.Print("Trade needs an item name or link.")
    return
  end
  price = tostring(price or "Free to guild"):sub(1, 40)
  GH.EnsureDB()
  local entry = {
    id = GH.GenerateId("trade"),
    item = item:sub(1, 100),
    seller = GH.PlayerKey(),
    price = price,
    note = tostring(note or ""):sub(1, 120),
    status = "open", -- open | claimed | done
    buyer = nil,
    created = GH.Now(),
  }
  table.insert(GH.db.trades, 1, entry)
  GH.Print("Listed: " .. entry.item .. " (" .. entry.price .. ")")
  if GH.Comm then GH.Comm.BroadcastTrade() end
  if GH.UI then GH.UI.Refresh() end
end

function GH.Trade.Claim(id)
  GH.EnsureDB()
  for _, t in ipairs(GH.db.trades) do
    if t.id == id and t.status == "open" then
      if t.seller == GH.PlayerKey() then
        GH.Print("You cannot claim your own listing.")
        return
      end
      t.status = "claimed"
      t.buyer = GH.PlayerKey()
      GH.Print("Claimed: " .. t.item)
      if GH.Comm then GH.Comm.BroadcastTrade() end
      if GH.UI then GH.UI.Refresh() end
      return
    end
  end
  GH.Print("Listing not found or already claimed.")
end

local function isFreePrice(price)
  local p = tostring(price or ""):lower()
  return p == "" or p:find("free", 1, true) ~= nil
end

function GH.Trade.Complete(id)
  GH.EnsureDB()
  local weights = (GuildhavenProfile and GuildhavenProfile.weekWeights) or {}
  for _, t in ipairs(GH.db.trades) do
    if t.id == id and t.status ~= "done" then
      local me = GH.PlayerKey()
      if me ~= t.seller and me ~= t.buyer and not GH.IsOfficer() then
        GH.Print("Only seller, buyer, or an officer can complete this.")
        return
      end
      t.status = "done"
      t.doneAt = GH.Now()
      local free = isFreePrice(t.price)
      local pts = free and (weights.tradeFreeCompleted or 2) or (weights.tradePricedCompleted or 1)
      -- Seller gets contribution for moving goods through the commons
      GH.DB.AddContribution(t.seller, pts, free and "tradeFreeCompleted" or "tradePricedCompleted", {
        item = t.item,
        id = t.id,
      })
      GH.Print(string.format("Trade done: %s (+%d to %s)", t.item, pts, GH.ShortName(GH.PersonKeyForPlayer(t.seller))))
      if GH.Comm then GH.Comm.BroadcastTrade() end
      if GH.UI then GH.UI.Refresh() end
      return
    end
  end
  GH.Print("Listing not found.")
end

function GH.Trade.Cancel(id)
  GH.EnsureDB()
  for i, t in ipairs(GH.db.trades) do
    if t.id == id then
      local me = GH.PlayerKey()
      if me ~= t.seller and not GH.IsOfficer() then
        GH.Print("Only the seller or an officer can cancel.")
        return
      end
      table.remove(GH.db.trades, i)
      GH.Print("Listing removed.")
      if GH.UI then GH.UI.Refresh() end
      return
    end
  end
end
