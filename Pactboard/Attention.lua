--[[ Personal attention inbox for minimap / Home / stale nudges. ]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Attention = {}

local NUDGE_COOLDOWN = 45 * 60 -- don't spam the same nudge
local CLAIM_NUDGE_AGE = 2 * 3600 -- nudge claimed work after 2h
local CHECK_EVERY = 12 * 60

local function samePlayer(a, b)
  if not a or not b then
    return false
  end
  if a == b then
    return true
  end
  if TP.FoldName then
    return TP.FoldName(a) == TP.FoldName(b)
  end
  return (TP.ShortName(a) or ""):lower() == (TP.ShortName(b) or ""):lower()
end

--- Snapshot of things that need the player's eyes right now.
function TP.Attention.Snapshot()
  local lines = {}
  local total = 0
  local tab = "welcome"
  local me = TP.PlayerKey and TP.PlayerKey()

  local claims = 0
  local myStale = 0
  local now = (TP.Now and TP.Now()) or time()
  if TP.Craft and TP.Craft.List then
    for _, c in ipairs(TP.Craft.List() or {}) do
      if c.status == "claimed" and me and (samePlayer(c.crafter, me) or samePlayer(c.requester, me)) then
        claims = claims + 1
      end
      if
        (c.status == "open" or c.status == "claimed")
        and me
        and samePlayer(c.requester, me)
        and TP.Util
        and TP.Util.IsStale
        and TP.Util.IsStale(c.created, c.status)
      then
        myStale = myStale + 1
      end
    end
  end
  if TP.Trade and TP.Trade.List then
    for _, t in ipairs(TP.Trade.List() or {}) do
      if t.status == "claimed" and me and (samePlayer(t.buyer, me) or samePlayer(t.seller, me)) then
        claims = claims + 1
      end
      if
        (t.status == "open" or t.status == "claimed")
        and me
        and samePlayer(t.seller, me)
        and TP.Util
        and TP.Util.IsStale
        and TP.Util.IsStale(t.created, t.status)
      then
        myStale = myStale + 1
      end
    end
  end
  if claims > 0 then
    total = total + claims
    table.insert(lines, claims .. " claim(s) need Done / Release")
    tab = "craft"
  end
  if myStale > 0 then
    total = total + myStale
    table.insert(lines, myStale .. " of your posts are stale")
    if tab == "welcome" then
      tab = "craft"
    end
  end

  local pendingAlts = #(TP.Atlas and TP.Atlas.PendingForMe and TP.Atlas.PendingForMe() or {})
  if pendingAlts > 0 then
    total = total + pendingAlts
    table.insert(lines, pendingAlts .. " alt link(s) to confirm")
    tab = "atlas"
  end

  local altInv = TP.AltInvite and TP.AltInvite.OpenCount and TP.AltInvite.OpenCount() or 0
  if altInv > 0 then
    total = total + altInv
    table.insert(lines, altInv .. " alt guild invite(s)")
    tab = "atlas"
  end

  local myLayer = TP.Layer and TP.Layer.MyOpen and TP.Layer.MyOpen()
  if myLayer then
    total = total + 1
    table.insert(lines, "Your layer ask is open")
    tab = "layer"
  end
  local layerN = TP.Layer and TP.Layer.OpenCount and TP.Layer.OpenCount() or 0
  if layerN > 0 and TP.Layer.IsHost and TP.Layer.IsHost() then
    total = total + layerN
    table.insert(lines, layerN .. " layer swap ask(s)")
    tab = "layer"
  end

  if TP.CanManagePact and TP.CanManagePact() and TP.Officers and TP.Officers.NeedsAttention then
    local attn = TP.Officers.NeedsAttention()
    local n = (attn and attn.total) or 0
    if n > 0 then
      total = total + n
      table.insert(lines, n .. " Lead promote / newcomer item(s)")
      tab = "lead"
    end
  end

  return {
    total = total,
    lines = lines,
    tab = tab,
    claims = claims,
    myStale = myStale,
    pendingAlts = pendingAlts,
    altInv = altInv,
    layer = (myLayer and 1 or 0) + ((layerN > 0 and TP.Layer.IsHost and TP.Layer.IsHost()) and layerN or 0),
  }
end

local function claimNudgeCandidates()
  local me = TP.PlayerKey and TP.PlayerKey()
  if not me then
    return nil
  end
  local now = (TP.Now and TP.Now()) or time()
  local best = nil
  local function consider(kind, entry, actor)
    if not entry or entry.status ~= "claimed" then
      return
    end
    if not samePlayer(actor, me) then
      return
    end
    local age = now - (tonumber(entry.created) or now)
    if age < CLAIM_NUDGE_AGE then
      return
    end
    if TP.Util and TP.Util.IsStale and TP.Util.IsStale(entry.created, entry.status) then
      age = age + 86400 -- prefer fully stale
    end
    if not best or age > best.age then
      local item = entry.item or "?"
      if TP.Util and TP.Util.PlainItemName then
        item = TP.Util.PlainItemName(item)
      end
      best = { kind = kind, id = entry.id, item = item, age = age }
    end
  end
  for _, c in ipairs((TP.Craft and TP.Craft.List and TP.Craft.List()) or {}) do
    consider("craft", c, c.crafter or c.requester)
  end
  for _, t in ipairs((TP.Trade and TP.Trade.List and TP.Trade.List()) or {}) do
    consider("trade", t, t.buyer or t.seller)
  end
  return best
end

function TP.Attention.MaybeNudge(force)
  if TP.Settings and TP.Settings.Get("alertToast") == false then
    return
  end
  if TP.Settings and TP.Settings.Get("attentionNudge") == false then
    return
  end
  TP.EnsureDB()
  local s = TP.db.settings
  local now = (TP.Now and TP.Now()) or time()
  if not force and s.lastAttentionNudgeAt and (now - s.lastAttentionNudgeAt) < NUDGE_COOLDOWN then
    return
  end
  local hit = claimNudgeCandidates()
  if not hit then
    -- stale posts you own
    local snap = TP.Attention.Snapshot()
    if snap.myStale > 0 then
      s.lastAttentionNudgeAt = now
      s.lastAttentionNudgeKey = "stale"
      local msg = snap.myStale .. " of your posts are stale - open Craft/Trade"
      if TP.UI and TP.UI.Toast then
        TP.UI.Toast(msg, 5)
      end
      TP.Print(msg .. " (|cffffff00/pact craft|r)")
    end
    if TP.UI and TP.UI.UpdateAttentionBadge then
      TP.UI.UpdateAttentionBadge()
    end
    return
  end
  local key = hit.kind .. ":" .. tostring(hit.id)
  if not force and s.lastAttentionNudgeKey == key and s.lastAttentionNudgeAt and (now - s.lastAttentionNudgeAt) < NUDGE_COOLDOWN then
    return
  end
  s.lastAttentionNudgeAt = now
  s.lastAttentionNudgeKey = key
  local msg = string.format("Still claimed: %s - mark Done when finished", hit.item or "?")
  if TP.UI and TP.UI.Toast then
    TP.UI.Toast(msg, 5.5)
  end
  TP.Print(msg .. " (|cffffff00/pact " .. hit.kind .. "|r)")
  if TP.UI and TP.UI.UpdateAttentionBadge then
    TP.UI.UpdateAttentionBadge()
  end
end

function TP.Attention.Init()
  if TP._attentionInit then
    return
  end
  TP._attentionInit = true
  TP.After(8, function()
    TP.Attention.MaybeNudge(false)
  end)
  local f = CreateFrame("Frame")
  local elapsed = 0
  f:SetScript("OnUpdate", function(_, e)
    elapsed = elapsed + (e or 0)
    if elapsed < CHECK_EVERY then
      return
    end
    elapsed = 0
    TP.Attention.MaybeNudge(false)
    if TP.UI and TP.UI.UpdateAttentionBadge then
      TP.UI.UpdateAttentionBadge()
    end
  end)
end
