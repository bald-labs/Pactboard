Guildhaven = Guildhaven or {}
local GH = Guildhaven
GH.Craft = {}

function GH.Craft.List()
  GH.EnsureDB()
  return GH.db.crafts
end

function GH.Craft.Post(item, matsReady, note)
  item = tostring(item or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if item == "" then
    GH.Print("Craft request needs an item name or link.")
    return
  end
  GH.EnsureDB()
  local entry = {
    id = GH.GenerateId("craft"),
    item = item:sub(1, 100),
    requester = GH.PlayerKey(),
    matsReady = matsReady and true or false,
    note = tostring(note or ""):sub(1, 120),
    status = "open", -- open | claimed | done
    crafter = nil,
    created = GH.Now(),
  }
  table.insert(GH.db.crafts, 1, entry)
  GH.Print("Craft requested: " .. entry.item)
  if GH.Comm then GH.Comm.BroadcastCraft() end
  if GH.UI then GH.UI.Refresh() end
end

function GH.Craft.Claim(id)
  GH.EnsureDB()
  for _, c in ipairs(GH.db.crafts) do
    if c.id == id and c.status == "open" then
      c.status = "claimed"
      c.crafter = GH.PlayerKey()
      GH.Print("Claimed craft: " .. c.item)
      if GH.Comm then GH.Comm.BroadcastCraft() end
      if GH.UI then GH.UI.Refresh() end
      return
    end
  end
  GH.Print("Craft not found or already claimed.")
end

function GH.Craft.Complete(id)
  GH.EnsureDB()
  local weights = (GuildhavenProfile and GuildhavenProfile.weekWeights) or {}
  local pts = weights.craftFulfilled or 3
  for _, c in ipairs(GH.db.crafts) do
    if c.id == id and c.status ~= "done" then
      local actor = c.crafter or GH.PlayerKey()
      -- Only crafter or requester/officer can complete
      local me = GH.PlayerKey()
      if me ~= actor and me ~= c.requester and not GH.IsOfficer() then
        GH.Print("Only the crafter, requester, or an officer can complete this.")
        return
      end
      c.status = "done"
      c.doneAt = GH.Now()
      if not c.crafter then
        c.crafter = me
        actor = me
      end
      GH.DB.AddContribution(actor, pts, "craftFulfilled", { item = c.item, id = c.id })
      GH.Print(string.format("Craft done: %s (+%d contribution to %s)", c.item, pts, GH.ShortName(GH.PersonKeyForPlayer(actor))))
      if GH.Comm then GH.Comm.BroadcastCraft() end
      if GH.UI then GH.UI.Refresh() end
      return
    end
  end
  GH.Print("Craft not found.")
end

function GH.Craft.Cancel(id)
  GH.EnsureDB()
  for i, c in ipairs(GH.db.crafts) do
    if c.id == id then
      local me = GH.PlayerKey()
      if me ~= c.requester and not GH.IsOfficer() then
        GH.Print("Only the requester or an officer can cancel.")
        return
      end
      table.remove(GH.db.crafts, i)
      GH.Print("Craft request removed.")
      if GH.UI then GH.UI.Refresh() end
      return
    end
  end
end
