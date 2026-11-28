--[[ Localization stub - enUS strings live inline; L[key] falls back to key. ]]

Pactboard = Pactboard or {}
local TP = Pactboard

local enUS = {
  ADDON_NAME = "Pactboard",
  TOGGLE = "Toggle Pactboard",
  OPEN_CRAFT = "Open Craft",
  OPEN_TRADE = "Open Trade",
  OPEN_WEEK = "Open Week",
  OPEN_ATLAS = "Open Atlas",
  OPEN_SETTINGS = "Open Settings",
}

TP.L = setmetatable({}, {
  __index = function(_, key)
    return enUS[key] or key
  end,
})

-- Seed known keys so callers can use TP.L.TOGGLE etc.
for k, v in pairs(enUS) do
  rawset(TP.L, k, v)
end
