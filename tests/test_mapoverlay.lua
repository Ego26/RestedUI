-- Kartenpunkte: Zielring über Questsymbolen (Spieltest: der Ring verdeckte das „?“ darunter, man konnte
-- die Quest nicht mehr anschauen) → liegt ein fremdes Symbol unter der Maus, gibt der Ring die Maus frei.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  T.loadAddonFile("RestedUI/UI/MapOverlay.lua", ns)
  return ns
end

-- Rahmen-Attrappe: sichtbar, Maus an, unter dem Mauszeiger (alles einstellbar)
local function frame(o)
  o = o or {}
  local f = { kids = o.kids or {}, over = o.over ~= false, mouse = o.mouse ~= false, shown = o.shown ~= false,
              w = o.w or 20, h = o.h or 20, mapKind = o.mapKind }
  function f:GetChildren() return unpack(self.kids) end
  function f:IsVisible() return self.shown end
  function f:IsMouseEnabled() return self.mouse end
  function f:IsMouseOver() return self.over end
  function f:GetWidth() return self.w end
  function f:GetHeight() return self.h end
  return f
end

return {
  ["Ring gibt die Maus an ein Questsymbol darunter ab"] = function()
    local ns = load()
    local ring = frame({ mapKind = "world" })
    local ourPin = frame({ mouse = false, kids = { ring } })     -- HereBeDragons-Hülle um unseren Ring
    local quest = frame()                                         -- Questie-Symbol
    local questPin = frame({ mouse = false, kids = { quest } })
    local canvas = frame({ kids = { ourPin, questPin } })
    T.eq(ns.MapOverlay.CoveredBy(ring, canvas), quest)
  end,

  ["Ring behält die Maus ohne fremdes Symbol darunter"] = function()
    local ns = load()
    local ring = frame({ mapKind = "world" })
    local blob = frame({ mapKind = "world", w = 36, h = 36 })    -- eigener Fundfleck
    local far = frame({ over = false })                            -- Symbol woanders
    local hidden = frame({ shown = false })
    local deaf = frame({ mouse = false })                          -- reine Grafik
    local huge = frame({ w = 1000, h = 700 })                      -- Kartenfläche/Hervorhebung
    local canvas = frame({ kids = { frame({ mouse = false, kids = { ring } }), blob, far, hidden, deaf, huge } })
    T.eq(ns.MapOverlay.CoveredBy(ring, canvas), nil)
  end,
}
