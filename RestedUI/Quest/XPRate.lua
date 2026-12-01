local ADDON, ns = ...

-- Gemessene Leveling-Geschwindigkeit (XP pro Minute), gleitend über 30 Minuten.
-- Sample(now, totalXP) erwartet kumulierte XP (über Stufenaufstiege hinweg).
local XPRate = {}
ns.XPRate = XPRate

XPRate.WINDOW = 30 * 60
XPRate.MIN_SPAN = 10 * 60

local Proto = {}
Proto.__index = Proto

function XPRate.New()
  return setmetatable({ samples = {} }, Proto)
end

function Proto:Sample(now, totalXP)
  local s = self.samples
  s[#s + 1] = { t = now, xp = totalXP }
  while #s > 1 and s[1].t < now - XPRate.WINDOW do table.remove(s, 1) end
end

function Proto:PerMinute(fallback)
  local s = self.samples
  if #s < 2 then return fallback end
  local first, last = s[1], s[#s]
  local span = last.t - first.t
  if span < XPRate.MIN_SPAN then return fallback end
  return (last.xp - first.xp) / (span / 60)
end
