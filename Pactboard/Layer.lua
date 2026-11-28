--[[ Guild layer swap coordination for WoW Forever.

  Forever no longer exposes readable layer IDs on creature GUIDs (1.60.1+).
  Pactboard cannot force a layer change. Instead we coordinate group invites:
  someone on another layer invites you; accepting + staying grouped is how
  Forever moves you.

  Flow:
    1. Ask  -> broadcast LAYERREQ to guild Pactboard users (+ optional guild chat)
    2. Host -> Prefs "Layer host: ON"; see requests on Group tab; click Invite
    3. Accept the party invite in-game and stay grouped briefly
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Layer = {}

local EXPIRE_SEC = 10 * 60
local ASK_COOLDOWN = 45

local function ensure()
  TP.EnsureDB()
  TP.db.layerReqs = TP.db.layerReqs or {}
  return TP.db.layerReqs
end

local function zoneName()
  if GetZoneText then
    local z = GetZoneText()
    if z and z ~= "" then
      return z
    end
  end
  if GetRealZoneText then
    local z = GetRealZoneText()
    if z and z ~= "" then
      return z
    end
  end
  return "Unknown"
end

local function samePlayer(a, b)
  if not a or not b then
    return false
  end
  if a == b then
    return true
  end
  local fa = (TP.FoldName and TP.FoldName(a)) or ((TP.ShortName(a) or ""):lower())
  local fb = (TP.FoldName and TP.FoldName(b)) or ((TP.ShortName(b) or ""):lower())
  return fa ~= "" and fa == fb
end

local function prune()
  local list = ensure()
  local now = TP.Now()
  for i = #list, 1, -1 do
    local row = list[i]
    local age = now - (tonumber(row.created) or 0)
    if row.status ~= "open" or age > EXPIRE_SEC then
      table.remove(list, i)
    end
  end
end

function TP.Layer.IsHost()
  if TP.Settings and TP.Settings.Get then
    local v = TP.Settings.Get("layerHost")
    if v == nil then
      return true
    end
    return v and true or false
  end
  return true
end

function TP.Layer.OpenCount()
  prune()
  local n = 0
  local me = TP.PlayerKey and TP.PlayerKey()
  for _, row in ipairs(ensure()) do
    if row.status == "open" and not samePlayer(row.requester, me) then
      n = n + 1
    end
  end
  return n
end

function TP.Layer.MyOpen()
  prune()
  local me = TP.PlayerKey and TP.PlayerKey()
  for _, row in ipairs(ensure()) do
    if row.status == "open" and samePlayer(row.requester, me) then
      return row
    end
  end
  return nil
end

function TP.Layer.ListOpen()
  prune()
  local out = {}
  for _, row in ipairs(ensure()) do
    if row.status == "open" then
      table.insert(out, row)
    end
  end
  return out
end

function TP.Layer.Ask(note)
  if not IsInGuild or not IsInGuild() then
    TP.Print("Join the guild first - layer swaps use guild invites.")
    return nil
  end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
    TP.Print("Can't ask while dead or a ghost.")
    return nil
  end
  local me = TP.PlayerKey()
  if not me then
    return nil
  end
  local now = TP.Now()
  if TP._layerAskAt and (now - TP._layerAskAt) < ASK_COOLDOWN then
    local left = math.ceil(ASK_COOLDOWN - (now - TP._layerAskAt))
    TP.Print("Wait " .. left .. "s before asking again.")
    return nil
  end
  prune()
  local existing = TP.Layer.MyOpen()
  if existing then
    TP.Print("You already asked - cancel first or wait for an Invite.")
    return existing
  end
  local entry = {
    id = TP.GenerateId and TP.GenerateId("layer") or ("layer-" .. tostring(now)),
    status = "open",
    requester = me,
    zone = zoneName(),
    note = tostring(note or ""):sub(1, 60),
    created = now,
  }
  table.insert(ensure(), 1, entry)
  TP._layerAskAt = now
  TP.Print(
    "Asked guild for a layer swap from |cffffd100"
      .. entry.zone
      .. "|r - stay online; accept the party invite when it comes."
  )
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Layer ask sent - wait for Invite", 3.5)
  end
  if TP.Comm and TP.Comm.BroadcastLayerReq then
    TP.Comm.BroadcastLayerReq(entry)
  end
  if TP.Settings and TP.Settings.Get("layerAnnounce") ~= false and TP.Roster and TP.Roster.Announce then
    TP.Roster.Announce(
      string.format(
        "[Pactboard] Need layer swap (%s) - hosts: Group tab -> Invite",
        TP.ShortName(me)
      )
    )
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return entry
end

function TP.Layer.Cancel(id)
  prune()
  local me = TP.PlayerKey()
  local list = ensure()
  for i, row in ipairs(list) do
    if row.id == id or (not id and samePlayer(row.requester, me) and row.status == "open") then
      if samePlayer(row.requester, me) or (TP.IsOfficer and TP.IsOfficer()) then
        local rid = row.id
        table.remove(list, i)
        if TP.Comm and TP.Comm.BroadcastLayerDel then
          TP.Comm.BroadcastLayerDel(rid)
        end
        TP.Print("Layer ask cancelled.")
        if TP.UI and TP.UI.Refresh then
          TP.UI.Refresh()
        end
        return true
      end
    end
  end
  TP.Print("No open layer ask to cancel.")
  return false
end

function TP.Layer.Invite(id)
  prune()
  local row
  for _, r in ipairs(ensure()) do
    if r.id == id and r.status == "open" then
      row = r
      break
    end
  end
  if not row then
    TP.Print("That layer request expired.")
    return false
  end
  local me = TP.PlayerKey()
  if samePlayer(row.requester, me) then
    TP.Print("That's your own ask - wait for a host.")
    return false
  end
  if UnitAffectingCombat and UnitAffectingCombat("player") then
    TP.Print("Leave combat before inviting.")
    return false
  end
  local invited = nil
  if TP.InviteUnit then
    invited = TP.InviteUnit(row.requester)
  elseif InviteUnit then
    invited = TP.ShortName(row.requester)
    pcall(InviteUnit, invited)
  end
  if not invited then
    TP.Print("Could not send party invite.")
    return false
  end
  row.status = "invited"
  row.host = me
  row.invitedAt = TP.Now()
  TP.Print(
    "Invited |cffffd100"
      .. TP.ShortName(row.requester)
      .. "|r - they should accept and stay grouped to keep your layer."
  )
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Invited " .. TP.ShortName(row.requester), 3)
  end
  if TP.Comm and TP.Comm.BroadcastLayerOk then
    TP.Comm.BroadcastLayerOk(row.id, me)
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  return true
end

function TP.Layer.ApplyRemote(entry)
  if not entry or not entry.id or not entry.requester then
    return
  end
  prune()
  local list = ensure()
  for _, row in ipairs(list) do
    if row.id == entry.id then
      row.status = entry.status or row.status
      row.zone = entry.zone or row.zone
      row.note = entry.note or row.note
      return
    end
  end
  -- Dedupe open asks from same person
  local me = TP.PlayerKey()
  for i = #list, 1, -1 do
    if samePlayer(list[i].requester, entry.requester) and list[i].status == "open" then
      table.remove(list, i)
    end
  end
  entry.status = entry.status or "open"
  entry.created = tonumber(entry.created) or TP.Now()
  table.insert(list, 1, entry)
  if TP.Layer.IsHost() and not samePlayer(entry.requester, me) then
    local who = TP.ShortName(entry.requester)
    local z = entry.zone or "?"
    TP.Print(
      string.format(
        "|cffffd100%s|r needs a layer swap (%s) - Group tab -> Invite",
        who,
        z
      )
    )
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast(who .. " needs layer - Invite?", 4)
    end
    if TP.UI and TP.UI.Ding then
      TP.UI.Ding(who .. " needs a layer swap")
    end
  end
end

function TP.Layer.ApplyOk(id, host)
  prune()
  local me = TP.PlayerKey()
  for _, row in ipairs(ensure()) do
    if row.id == id then
      row.status = "invited"
      row.host = host
      if samePlayer(row.requester, me) then
        TP.Print(
          "Layer invite coming from |cffffd100"
            .. TP.ShortName(host)
            .. "|r - accept the party invite and stay grouped."
        )
        if TP.UI and TP.UI.Toast then
          TP.UI.Toast("Accept party invite from " .. TP.ShortName(host), 5)
        end
      end
      break
    end
  end
end

function TP.Layer.ApplyDel(id)
  local list = ensure()
  for i, row in ipairs(list) do
    if row.id == id then
      table.remove(list, i)
      break
    end
  end
end
