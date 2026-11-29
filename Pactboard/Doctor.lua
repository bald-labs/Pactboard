--[[ In-addon smoke checklist: /pact doctor

  Verifies Forever name handling, Discord verify line, Groups, and officer ready queue.
]]

Pactboard = Pactboard or {}
local TP = Pactboard
TP.Doctor = {}

local function ok(msg)
  return { ok = true, msg = msg }
end

local function bad(msg)
  return { ok = false, msg = msg }
end

function TP.Doctor.Run()
  local checks = {}

  -- Character name (Forever spaced names)
  local key = TP.PlayerKey and TP.PlayerKey()
  local short = key and TP.ShortName(key) or nil
  local unit = UnitName and UnitName("player") or nil
  if not key or not short or short == "?" then
    table.insert(checks, bad("Could not read your character name yet - try again in a moment."))
  else
    local spaced = short:find(" ", 1, true) ~= nil
    local unitSpaced = unit and unit:find(" ", 1, true) ~= nil
    if unitSpaced and not spaced then
      table.insert(
        checks,
        bad(
          string.format(
            "Name mismatch: UnitName is |cffffd100%s|r but ShortName is |cffff6666%s|r",
            tostring(unit),
            short
          )
        )
      )
    elseif short:find("-", 1, true) and not short:find(" ", 1, true) then
      table.insert(
        checks,
        bad("ShortName still has hyphens (" .. short .. ") - update Pactboard /reload.")
      )
    else
      table.insert(
        checks,
        ok("Toon name: |cffffd100" .. short .. "|r (key " .. tostring(key) .. ")")
      )
    end
  end

  -- Discord verify line
  if TP.Discord and TP.Discord.VerifyCommand and TP.Discord.MakeVerifyCode then
    local token = (TP.DiscordName and TP.DiscordName(key)) or short
    local code = TP.Discord.MakeVerifyCode(token)
    local cmd = TP.Discord.VerifyCommand(token, code)
    if not code then
      table.insert(checks, bad("Verify code could not be built (check Lead verify secret)."))
    elseif tostring(cmd):find("%s%s") or (token and token:find(" ", 1, true)) then
      table.insert(checks, bad("Verify command has spaces in the name token - use DiscordName form."))
    else
      table.insert(checks, ok("Verify paste: |cffffff00" .. tostring(cmd) .. "|r"))
    end
    local fp = TP.Discord.SecretFingerprint and TP.Discord.SecretFingerprint()
    if fp then
      local hb = TP.db and TP.db.companionHeartbeat
      if hb and hb.secretFp and tostring(hb.secretFp) ~= tostring(fp) then
        table.insert(
          checks,
          bad(
            "Verify secret fingerprint mismatch: addon "
              .. fp
              .. " vs companion "
              .. tostring(hb.secretFp)
              .. " (Lead secret must match companion config.json)"
          )
        )
      else
        table.insert(checks, ok("Verify secret fingerprint: " .. fp))
      end
    end
  else
    table.insert(checks, bad("Discord verify module missing."))
  end

  -- Groups
  if TP.Groups and TP.Groups.List then
    local openN = TP.Groups.OpenCount and TP.Groups.OpenCount() or 0
    table.insert(checks, ok("Groups board: " .. openN .. " open listing(s)"))
    if TP.Groups.Sweep then
      TP.Groups.Sweep()
    end
  else
    table.insert(checks, bad("Groups module missing."))
  end

  -- Invite helper present
  if TP.InviteUnit then
    table.insert(checks, ok("Invite helper ready (full Forever names)."))
  else
    table.insert(checks, bad("Invite helper missing - update Pactboard."))
  end

  -- Officer ready queue
  if TP.IsOfficer and TP.IsOfficer() then
    local sworn = (TP.Ranks and TP.Ranks.DiscordSwornCandidates and TP.Ranks.DiscordSwornCandidates())
      or {}
    local promo = (TP.Ranks and TP.Ranks.PromotionCandidates and TP.Ranks.PromotionCandidates()) or {}
    local newcomers = (TP.Members and TP.Members.NewCandidates and TP.Members.NewCandidates()) or {}
    table.insert(
      checks,
      ok(
        string.format(
          "Officer desk: %d new - %d Discord-to-Sworn - %d promote-ready  (/pact ready)",
          #newcomers,
          #sworn,
          #promo
        )
      )
    )
  else
    table.insert(checks, ok("Officer desk: (you are not an officer - skipped)"))
  end

  -- Companion heartbeat / queue
  local q = (TP.Discord and TP.Discord.QueueSize and TP.Discord.QueueSize()) or 0
  local hb = TP.db and TP.db.companionHeartbeat
  if hb and tonumber(hb.at) then
    local age = TP.Now() - tonumber(hb.at)
    local ageTxt = age < 120 and "just now"
      or (age < 3600 and (math.floor(age / 60) .. "m ago") or (math.floor(age / 3600) .. "h ago"))
    local bot = hb.bot and "bot ON" or "bot OFF"
    local openInv = tonumber(hb.openInvites) or 0
    table.insert(
      checks,
      ok(
        string.format(
          "Companion heartbeat %s - %s - queue %d - Atlas invites %d%s",
          ageTxt,
          bot,
          q,
          openInv,
          hb.ok == false and (" - " .. tostring(hb.detail or "issue")) or ""
        )
      )
    )
    if age > 900 then
      table.insert(
        checks,
        bad("Companion heartbeat is stale (>15m). Is pactboard-bridge.mjs running?")
      )
    end
  else
    table.insert(
      checks,
      ok(
        "Companion heartbeat: none yet (runs when the bridge can write SavedVariables; queue "
          .. q
          .. ")"
      )
    )
  end

  return checks
end

function TP.Doctor.Print()
  TP.Print("|cffffd100Pactboard doctor|r")
  local checks = TP.Doctor.Run()
  local failed = 0
  for _, c in ipairs(checks) do
    if c.ok then
      TP.Print("|cff88ff88OK|r  " .. c.msg)
    else
      failed = failed + 1
      TP.Print("|cffff6666!!|r  " .. c.msg)
    end
  end
  if failed == 0 then
    TP.Print("All checks passed.")
  else
    TP.Print(failed .. " issue(s) - fix above, then /pact doctor again.")
  end
  return checks, failed
end

local LIVE_STEPS = {
  { id = "groups", label = "Groups: Join a listing or Invite + joiners", tab = "groups" },
  { id = "verify", label = "Discord: /pact verify -> paste !pact Name CODE -> /pact verified", tab = "settings" },
  { id = "promote", label = "Lead: Promote someone (Discord-to-Sworn or contribution)", tab = "lead" },
}

function TP.Doctor.MarkLive(stepId)
  if not stepId then
    return
  end
  TP.EnsureDB()
  TP.db.livePass = TP.db.livePass or {}
  if not TP.db.livePass[stepId] then
    TP.db.livePass[stepId] = TP.Now()
    TP.Print("Live check: |cff88ff88" .. tostring(stepId) .. "|r done.")
    if TP.UI and TP.UI.Refresh then
      TP.UI.Refresh()
    end
  end
end

function TP.Doctor.LiveSteps()
  TP.EnsureDB()
  local done = TP.db.livePass or {}
  local out = {}
  local complete = 0
  for _, step in ipairs(LIVE_STEPS) do
    local at = done[step.id]
    local row = {
      id = step.id,
      label = step.label,
      tab = step.tab,
      done = at and true or false,
      at = at,
    }
    if row.done then
      complete = complete + 1
    end
    table.insert(out, row)
  end
  return out, complete, #LIVE_STEPS
end

function TP.Doctor.LivePrint()
  local steps, complete, total = TP.Doctor.LiveSteps()
  TP.Print(string.format("|cffffd100Live guild pass|r - %d/%d", complete, total))
  for _, s in ipairs(steps) do
    if s.done then
      TP.Print("|cff88ff88OK|r  " .. s.label)
    else
      TP.Print("|cffffaa00 - |r  " .. s.label)
    end
  end
  if complete >= total then
    TP.Print("All live checks done for this character.")
  else
    TP.Print("Do the open steps in-game - Pactboard marks them when you use Join/Invite+, verify, or Promote.")
  end
  return steps, complete, total
end

function TP.Doctor.ResetLive()
  TP.EnsureDB()
  TP.db.livePass = {}
  TP.Print("Live guild pass reset.")
  if TP.UI and TP.UI.Refresh then
    TP.UI.Refresh()
  end
end
