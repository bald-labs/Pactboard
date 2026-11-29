--[[ Offline stress harness for AltInvite dismiss/dedupe logic.
     Run: lua scripts/stress-altinvite.lua
     Does not load the full addon — mirrors the critical rules.
]]

local function nameKey(n)
  return (tostring(n or ""):lower():gsub("%-", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

local db = { altInvites = {}, altInviteDismissed = {}, discordAltInvites = {} }
local drop = {}
local done = {}
local now = 1000000

local function dismiss(id)
  db.altInviteDismissed[tostring(id)] = now
  drop[tostring(id)] = nil
  if db.discordAltInvites[tostring(id)] then
    db.discordAltInvites[tostring(id)].status = "done"
  end
  done[tostring(id)] = now
end

local function isDismissed(id)
  return db.altInviteDismissed[tostring(id)] ~= nil
end

local function seed(id, altName, created)
  if isDismissed(id) then return false end
  for _, row in ipairs(db.altInvites) do
    if row.status == "open" and nameKey(row.altName) == nameKey(altName) then
      return false
    end
  end
  table.insert(db.altInvites, {
    id = id, altName = altName, status = "open", created = created or now, requester = "Discord",
  })
  drop[id] = { id = id, altName = altName, status = "open", created = created or now }
  return true
end

local function ingestDrop()
  for id, _ in pairs(done) do
    dismiss(id)
  end
  local keep = {}
  for _, row in ipairs(db.altInvites) do
    if not isDismissed(row.id) then
      table.insert(keep, row)
    end
  end
  db.altInvites = keep
  for id, row in pairs(drop) do
    if row.status == "open" and not isDismissed(id) then
      seed(id, row.altName, row.created)
    end
  end
end

local function cancel(id)
  local alt
  for _, row in ipairs(db.altInvites) do
    if row.id == id then alt = row.altName break end
  end
  local keep = {}
  for _, row in ipairs(db.altInvites) do
    if row.id == id or (alt and row.status == "open" and nameKey(row.altName) == nameKey(alt)) then
      dismiss(row.id)
    else
      table.insert(keep, row)
    end
  end
  db.altInvites = keep
end

local function openCount()
  local n = 0
  for _, row in ipairs(db.altInvites) do
    if row.status == "open" then n = n + 1 end
  end
  return n
end

local failed = 0
local function check(name, cond)
  if cond then
    print("  ok  " .. name)
  else
    failed = failed + 1
    print("  FAIL " .. name)
  end
end

print("stress-altinvite")

check("seed four", seed("a", "Test") and seed("b", "bald") and seed("c", "Bald Magus") and seed("d", "Zephyst Skywalker"))
check("open=4", openCount() == 4)
check("dedupe same alt", seed("a2", "Test") == false)
check("open still 4", openCount() == 4)

cancel("a")
ingestDrop() -- would previously resurrect from drop
check("cancel sticks after re-ingest", openCount() == 3)
check("Test dismissed", isDismissed("a"))

-- Discord clear: mark all done
for id, _ in pairs(drop) do done[id] = now end
ingestDrop()
check("clear empties board", openCount() == 0)

-- New invite after clear for same name must work (new id)
check("new invite after clear", seed("e", "Test") == true)
check("open=1 after new", openCount() == 1)

print(failed == 0 and "\nAll passed" or ("\n" .. failed .. " failed"))
os.exit(failed == 0 and 0 or 1)
