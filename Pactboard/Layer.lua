--[[ Guild layer swap coordination for WoW Forever.

  Forever no longer exposes readable layer IDs on creature GUIDs (1.60.1+).
  Pactboard cannot force a layer change. Instead we coordinate group invites:
  someone on another layer invites you; accepting is how Forever moves you.

  Flow:
    1. Ask  -> broadcast LAYERREQ to guild Pactboard users (+ optional guild chat)
    2. Host -> Prefs "Layer host: ON"; see requests on Group tab; click Invite
    3. Accept the party invite; after a short settle, auto-leave (Prefs)
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Layer = {}

local EXPIRE_SEC = 10 * 60
local INVITED_KEEP_SEC = 3 * 60
local ASK_COOLDOWN = 45
local LEAVE_DELAY = 15 -- safer default; Forever may need a moment to stick
local LEAVE_CHOICES = { 8, 15, 20 }

local leaveState = {
  pending = false,
  reqId = nil,
  at = 0,
  ticker = nil,
}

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
    local invAge = now - (tonumber(row.invitedAt) or tonumber(row.created) or 0)
    if row.status == "open" then
      if age > EXPIRE_SEC then
        table.remove(list, i)
      end
    elseif row.status == "invited" then
      if invAge > INVITED_KEEP_SEC then
        table.remove(list, i)
      end
    else
      table.remove(list, i)
    end
  end
end

local function inGroup()
  local party = (GetNumPartyMembers and GetNumPartyMembers()) or (GetNumSubgroupMembers and GetNumSubgroupMembers()) or 0
  local raid = (GetNumRaidMembers and GetNumRaidMembers()) or (GetNumGroupMembers and GetNumGroupMembers()) or 0
  return (party and party > 0) or (raid and raid > 1)
end

local function doLeaveParty()
  if LeaveParty then
    pcall(LeaveParty)
    return true
  end
  if C_PartyInfo and C_PartyInfo.LeaveParty then
    pcall(C_PartyInfo.LeaveParty)
    return true
  end
  return false
end

local function clearLeave()
  leaveState.pending = false
  leaveState.reqId = nil
  leaveState.at = 0
  if leaveState.ticker then
    leaveState.ticker:SetScript("OnUpdate", nil)
    leaveState.ticker = nil
  end
end

local function finishAsk(reqId)
  local list = ensure()
  for i, row in ipairs(list) do
    if row.id == reqId then
      table.remove(list, i)
      break
    end
  end
  if TP.Comm and TP.Comm.BroadcastLayerDel and reqId then
    TP.Comm.BroadcastLayerDel(reqId)
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end

function TP.Layer.LeaveDelay()
  local delay = LEAVE_DELAY
  if TP.Settings and TP.Settings.Get("layerLeaveDelay") then
    delay = tonumber(TP.Settings.Get("layerLeaveDelay")) or LEAVE_DELAY
  end
  return math.max(3, math.min(30, delay))
end

function TP.Layer.CycleLeaveDelay()
  local cur = TP.Layer.LeaveDelay()
  local next = LEAVE_CHOICES[1]
  for i, v in ipairs(LEAVE_CHOICES) do
    if v == cur and LEAVE_CHOICES[i + 1] then
      next = LEAVE_CHOICES[i + 1]
      break
    elseif v == cur then
      next = LEAVE_CHOICES[1]
      break
    end
  end
  if TP.Settings then
    TP.Settings.Set("layerLeaveDelay", next)
  end
  TP.Print("Layer auto-leave delay: " .. next .. "s")
  return next
end

function TP.Layer.LeavePending()
  return leaveState.pending and true or false
end

function TP.Layer.CancelLeave()
  if not leaveState.pending then
    return false
  end
  clearLeave()
  TP.Print("Auto-leave cancelled - leave the party yourself when ready.")
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Staying grouped", 3)
  end
  return true
end

local function performLeave(reqId)
  if UnitAffectingCombat and UnitAffectingCombat("player") then
    TP.Print("Still in combat - leave the party manually when safe.")
    return false
  end
  if not inGroup() then
    finishAsk(reqId)
    return true
  end
  if doLeaveParty() then
    TP.Print("Left party after layer swap.")
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast("Left party - layer swap done", 3)
    end
    finishAsk(reqId)
    return true
  end
  TP.Print("Could not leave party - use Leave Party.")
  return false
end

function TP.Layer.LeaveNow()
  local id = leaveState.reqId
  if not id and TP.Layer.MyOpen then
    local row = TP.Layer.MyOpen()
    id = row and row.id
  end
  clearLeave()
  if not id then
    if inGroup() and doLeaveParty() then
      TP.Print("Left party.")
      return true
    end
    TP.Print("No layer leave pending.")
    return false
  end
  return performLeave(id)
end

local function scheduleAutoLeave(reqId)
  if leaveState.pending then
    return
  end
  if TP.Settings and TP.Settings.Get("layerAutoLeave") == false then
    return
  end
  leaveState.pending = true
  leaveState.reqId = reqId
  leaveState.at = 0
  leaveState.started = GetTime and GetTime() or nil
  local delay = TP.Layer.LeaveDelay()
  TP.Print(
    string.format(
      "Layer group joined - leaving party in %ds (Leave now / Stay on Layer tab).",
      delay
    )
  )
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast("Leaving in " .. delay .. "s - Layer tab: Leave / Stay", math.min(delay, 6))
  end
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
  if not leaveState.ticker then
    leaveState.ticker = CreateFrame("Frame")
  end
  leaveState.ticker:SetScript("OnUpdate", function(self)
    if not leaveState.pending then
      self:SetScript("OnUpdate", nil)
      return
    end
    local waited = 0
    if GetTime and leaveState.started then
      waited = GetTime() - leaveState.started
    else
      leaveState.at = (leaveState.at or 0) + 0.05
      waited = leaveState.at
    end
    if waited < delay then
      return
    end
    self:SetScript("OnUpdate", nil)
    local id = leaveState.reqId
    clearLeave()
    performLeave(id)
  end)
end

local function myPendingAsk()
  prune()
  local me = TP.PlayerKey and TP.PlayerKey()
  for _, row in ipairs(ensure()) do
    if samePlayer(row.requester, me) and (row.status == "open" or row.status == "invited") then
      return row
    end
  end
  return nil
end

local function onGroupChanged()
  local row = myPendingAsk()
  if not row then
    return
  end
  if not inGroup() then
    return
  end
  scheduleAutoLeave(row.id)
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

function TP.Layer.AutoLeaveOn()
  if TP.Settings and TP.Settings.Get then
    return TP.Settings.Get("layerAutoLeave") ~= false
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
  return myPendingAsk()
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
  if inGroup() then
    TP.Print("Leave your current group first, then ask for a layer.")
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
  clearLeave()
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
  local leaveHint = TP.Layer.AutoLeaveOn()
      and (" Auto-leave ~" .. TP.Layer.LeaveDelay() .. "s after accept.")
    or ""
  TP.Print(
    "Asked guild for a layer swap from |cffffd100"
      .. entry.zone
      .. "|r - accept the party invite when it comes."
      .. leaveHint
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
        "[Pactboard] Need layer swap (%s) - hosts: Layer tab -> Invite",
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
  clearLeave()
  local me = TP.PlayerKey()
  local list = ensure()
  for i, row in ipairs(list) do
    if
      row.id == id
      or (
        not id
        and samePlayer(row.requester, me)
        and (row.status == "open" or row.status == "invited")
      )
    then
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
      .. "|r - they accept, then auto-leave (or leave manually)."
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
        "|cffffd100%s|r needs a layer swap (%s) - Layer tab -> Invite",
        who,
        z
      )
    )
    if TP.UI and TP.UI.Toast then
      TP.UI.Toast(who .. " needs layer - open Layer", 4)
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
      row.invitedAt = TP.Now()
      if samePlayer(row.requester, me) then
        local leaveHint = TP.Layer.AutoLeaveOn()
            and (" Auto-leave ~" .. TP.Layer.LeaveDelay() .. "s after you accept.")
          or " Stay grouped or leave when ready."
        TP.Print(
          "Layer invite coming from |cffffd100"
            .. TP.ShortName(host)
            .. "|r - accept the party invite."
            .. leaveHint
        )
        if TP.UI and TP.UI.Toast then
          TP.UI.Toast("Accept party invite from " .. TP.ShortName(host), 5)
        end
        -- If already grouped (accepted very fast), start leave now
        if inGroup() then
          scheduleAutoLeave(row.id)
        end
      end
      break
    end
  end
end

function TP.Layer.ApplyDel(id)
  if leaveState.reqId == id then
    clearLeave()
  end
  local list = ensure()
  for i, row in ipairs(list) do
    if row.id == id then
      table.remove(list, i)
      break
    end
  end
end

-- Watch party join so we can auto-leave after a layer ask.
do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PARTY_MEMBERS_CHANGED")
  f:RegisterEvent("RAID_ROSTER_UPDATE")
  pcall(function()
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
  end)
  f:SetScript("OnEvent", function()
    onGroupChanged()
  end)
end
