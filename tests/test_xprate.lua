local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/XPRate.lua", ns)
  return ns.XPRate
end

return {
  ["zu wenig Daten: Rückfall"] = function()
    local r = load().New()
    r:Sample(0, 1000)
    r:Sample(300, 6000) -- 5 min
    T.eq(r:PerMinute(777), 777)
  end,

  ["gleichmäßige Rate"] = function()
    local r = load().New()
    for m = 0, 20 do r:Sample(m * 60, m * 1000) end
    T.near(r:PerMinute(1), 1000)
  end,

  ["nur die letzten 30 Minuten zählen"] = function()
    local r = load().New()
    for m = 0, 30 do r:Sample(m * 60, m * 100) end           -- erst 100 XP/min
    for m = 31, 60 do r:Sample(m * 60, 3000 + (m - 30) * 2000) end -- dann 2000 XP/min
    local rate = r:PerMinute(1)
    T.truthy(rate > 1800 and rate <= 2000, "Rate der letzten 30 min: " .. rate)
  end,
}
