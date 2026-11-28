Pactboard = Pactboard or {}
local TP = Pactboard
TP.Craft = {}

function TP.Craft.List()
  TP.EnsureDB()
  local order = { open = 1, claimed = 2, done = 3 }
  table.sort(TP.db.crafts, function(a, b)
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
  return TP.db.crafts
end

function TP.Craft.CanPin(entry)
  if not entry then
    return false
  end
  local me = TP.PlayerKey()
  if me and entry.requester == me then
    return true
  end
  return (TP.CanManagePact and TP.CanManagePact()) or TP.IsOfficer()
end

function TP.Craft.TogglePin(id)
  TP.EnsureDB()
  for _, c in ipairs(TP.db.crafts) do
    if c.id == id then
      if not TP.Craft.CanPin(c) then
        TP.Print("Only the requester or an officer can pin.")
        return
      end
      c.pinned = not c.pinned
      TP.Print(c.pinned and "Pinned craft to top of the board." or "Unpinned craft.")
      if TP.Comm then
        TP.Comm.BroadcastCraft(c)
      end
      if TP.UI then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Craft not found.")
end

function TP.Craft.Post(item, matsReady, note)
  item = TP.Util and TP.Util.TrimItem(item, 180) or tostring(item or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if item == "" then
    TP.Print("Craft request needs an item name or link.")
    return
  end
  TP.EnsureDB()
  local entry = {
    id = TP.GenerateId("craft"),
    item = item,
    requester = TP.PlayerKey(),
    matsReady = matsReady and true or false,
    note = tostring(note or ""):sub(1, 120),
    status = "open", -- open | claimed | done
    crafter = nil,
    created = TP.Now(),
  }
  table.insert(TP.db.crafts, 1, entry)
  local shown = (TP.Util and TP.Util.PlainItemName(entry.item)) or entry.item
  TP.Print("Craft requested: " .. shown)
  if TP.Settings and TP.Settings.Get("announceGuild") and TP.Roster and TP.Roster.Announce then
    local mats = entry.matsReady and "mats ready" or "mats TBD"
    local noteBit = entry.note ~= "" and (" - " .. entry.note) or ""
    TP.Roster.Announce(
      string.format("[Pactboard] Craft needed: %s (%s)%s - /pact craft", shown, mats, noteBit)
    )
  end
  if TP.Discord and TP.Discord.Craft then
    TP.Discord.Craft(entry)
  end
  if TP.Comm then TP.Comm.BroadcastCraft(entry) end
  if TP.UI then TP.UI.Refresh() end
end

function TP.Craft.Claim(id)
  TP.EnsureDB()
  local me = TP.PlayerKey()
  for _, c in ipairs(TP.db.crafts) do
    if c.id == id and c.status == "open" then
      if c.requester and me and c.requester == me then
        TP.Print("You can't claim your own craft.")
        return
      end
      c.status = "claimed"
      c.crafter = me
      local shown = (TP.Util and TP.Util.PlainItemName(c.item)) or c.item
      TP.Print("Claimed craft: " .. shown)
      if c.requester and c.requester ~= me then
        if TP.Roster then
          TP.Roster.Whisper(c.requester, string.format("[Pactboard] I claimed your craft: %s", shown))
        end
        if TP.Comm and TP.Comm.BroadcastAlert then
          TP.Comm.BroadcastAlert("craft", c.requester, shown, c.crafter)
        end
        if TP.Discord and TP.Discord.Alert then
          TP.Discord.Alert("craft", shown, c.crafter)
        end
      end
      if TP.Comm then
        TP.Comm.BroadcastCraft(c)
      end
      if TP.UI and TP.UI.FocusBoard then
        TP.UI.FocusBoard("craft", "open")
      elseif TP.UI and TP.UI.Refresh then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Craft not found or already claimed.")
end

function TP.Craft.Release(id)
  TP.EnsureDB()
  local me = TP.PlayerKey()
  local officer = (TP.CanManagePact and TP.CanManagePact()) or (TP.IsOfficer and TP.IsOfficer())
  for _, c in ipairs(TP.db.crafts) do
    if c.id == id and c.status == "claimed" then
      if me ~= c.crafter and not officer then
        TP.Print("Only the crafter or an officer can release this claim.")
        return
      end
      local shown = (TP.Util and TP.Util.PlainItemName(c.item)) or c.item
      local was = c.crafter
      c.status = "open"
      c.crafter = nil
      TP.Print("Released craft: " .. tostring(shown) .. " (back to Open)")
      if c.requester and was and c.requester ~= was and TP.Roster and TP.Roster.Whisper then
        TP.Roster.Whisper(c.requester, string.format("[Pactboard] Released your craft: %s (open again)", shown))
      end
      if TP.Comm then
        TP.Comm.BroadcastCraft(c)
      end
      if TP.UI and TP.UI.FocusBoard then
        TP.UI.FocusBoard("craft", "open")
      elseif TP.UI and TP.UI.Refresh then
        TP.UI.Refresh()
      end
      return
    end
  end
  TP.Print("Craft not found or not claimed.")
end

function TP.Craft.Complete(id)
  TP.EnsureDB()
  local profile = (TP.Profile and TP.Profile.Get and TP.Profile.Get()) or PactboardProfile or {}
  local weights = profile.weekWeights or {}
  local pts = weights.craftFulfilled or 3
  for _, c in ipairs(TP.db.crafts) do
    if c.id == id and c.status ~= "done" then
      local actor = c.crafter or TP.PlayerKey()
      -- Only crafter or requester/officer can complete
      local me = TP.PlayerKey()
      local officer = (TP.CanManagePact and TP.CanManagePact()) or (TP.IsOfficer and TP.IsOfficer())
      if me ~= actor and me ~= c.requester and not officer then
        TP.Print("Only the crafter, requester, or an officer can complete this.")
        return
      end
      c.status = "done"
      c.doneAt = TP.Now()
      if not c.crafter then
        c.crafter = me
        actor = me
      end
      TP.DB.AddContribution(actor, pts, "craftFulfilled", { item = c.item, id = c.id })
      local who = TP.ShortName(TP.PersonKeyForPlayer(actor))
      local shown = (TP.Util and TP.Util.PlainItemName(c.item)) or c.item
      TP.Print(string.format("Craft done: %s (+%d contribution to %s)", shown, pts, who))
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast(string.format("Craft done - +%d life to %s", pts, who), 4)
      end
      if TP.Comm then TP.Comm.BroadcastCraft(c) end
      if TP.UI then TP.UI.Refresh() end
      return
    end
  end
  TP.Print("Craft not found.")
end

function TP.Craft.Cancel(id)
  TP.EnsureDB()
  for i, c in ipairs(TP.db.crafts) do
    if c.id == id then
      local me = TP.PlayerKey()
      if me ~= c.requester and not TP.IsOfficer() then
        TP.Print("Only the requester or an officer can cancel.")
        return
      end
      table.remove(TP.db.crafts, i)
      TP.Print("Craft request removed.")
      if TP.Comm and TP.Comm.BroadcastCraftDel then
        TP.Comm.BroadcastCraftDel(id)
      end
      if TP.UI then TP.UI.Refresh() end
      return
    end
  end
end

-- Officers: remove done and/or stale open/claimed crafts.
function TP.Craft.Purge(opts)
  if not TP.IsOfficer() and not (TP.CanManagePact and TP.CanManagePact()) then
    TP.Print("Officers only.")
    return 0
  end
  opts = opts or { done = true, stale = true }
  TP.EnsureDB()
  local removed = 0
  local keep = {}
  for _, c in ipairs(TP.db.crafts) do
    local drop = false
    if opts.done and c.status == "done" then
      drop = true
    elseif opts.stale and TP.Util and TP.Util.IsStale(c.created, c.status) then
      drop = true
    end
    if drop then
      removed = removed + 1
      if TP.Comm and TP.Comm.BroadcastCraftDel then
        TP.Comm.BroadcastCraftDel(c.id)
      end
    else
      table.insert(keep, c)
    end
  end
  TP.db.crafts = keep
  TP.Print(string.format("Purged %d craft(s).", removed))
  if TP.UI then
    TP.UI.Refresh()
  end
  return removed
end
