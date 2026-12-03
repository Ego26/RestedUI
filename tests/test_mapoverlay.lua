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
  -- Spieltest mit OpenMap: im Kampf macht es Blizzards Kartenfläche durchsichtig (eigene Ansicht darüber,
  -- nur HereBeDragons-Punkte werden mitgenommen) → Linien/Flecken dann als Kartenpunkte zeichnen
  ["durchsichtige Kartenfläche erkennen"] = function()
    local ns = load()
    local function canvas(a) return { GetEffectiveAlpha = function() return a end } end
    T.eq(ns.MapOverlay.CanvasHidden(canvas(0)), true)
    T.eq(ns.MapOverlay.CanvasHidden(canvas(0.01)), true)
    T.eq(ns.MapOverlay.CanvasHidden(canvas(1)), false)
    T.eq(ns.MapOverlay.CanvasHidden(canvas(0.5)), false, "Blizzards Ausblenden beim Laufen ist kein Verstecken")
    T.eq(ns.MapOverlay.CanvasHidden(nil), false)
    T.eq(ns.MapOverlay.CanvasHidden({}), false)
  end,

  -- /rui debug: zweite Overlay-Zeile läuft auch ohne gezeichnete Teile (Fehlersuche „im Kampf unsichtbar“)
  ["Debug-Detailzeile ohne Linien, Flecken und Ring"] = function()
    local ns = load()
    local line = ns.MapOverlay:DebugDetail()
    T.truthy(line:find("^overlay2 areas=0 blobs=0") ~= nil, line)
    T.truthy(line:find("ring nil", 1, true) ~= nil, line)
  end,

  -- Spieltest: Linie wurde nachgezogen (Start = Spielerposition beim letzten Neuaufbau) → erster Abschnitt „live“
  ["erster Fußabschnitt beginnt live beim Spieler, spätere nicht"] = function()
    local ns = load()
    ns.Navigator = { leg = 1 }
    local pl = { wx = 0, wy = 0, instance = 0 }
    local fm = { wx = 100, wy = 0, instance = 0 }
    local far = { wx = 5000, wy = 0, instance = 0 }
    local state = { status = "ok", route = { legs = {
      { kind = "walk", from = pl, to = fm }, { kind = "fly", from = fm, to = far }, { kind = "walk", from = far, to = far } } } }
    local legs = ns.MapOverlay.RouteLegs(state, pl)
    T.eq(legs[1].live, true)
    T.eq(legs[2].live, nil)
    T.eq(legs[3].live, nil)
  end,

  ["am Flugmeister (Route beginnt mit dem Flug): kein Live-Abschnitt"] = function()
    local ns = load()
    ns.Navigator = { leg = 2 }
    local fm = { wx = 100, wy = 0, instance = 0 }
    local far = { wx = 5000, wy = 0, instance = 0 }
    local state = { status = "ok", route = { legs = {
      { kind = "walk", from = fm, to = fm }, { kind = "fly", from = fm, to = far } } } }
    local legs = ns.MapOverlay.RouteLegs(state, { wx = 98, wy = 0, instance = 0 })
    T.eq(legs[1].live, nil)
  end,

  ["im Flug: Fluglinie beginnt live beim Spieler"] = function()
    local ns = load()
    ns.Navigator = { leg = 1 }
    local land = { wx = 3000, wy = 0, instance = 0 }
    local legs = ns.MapOverlay.RouteLegs({ status = "taxi", point = { wx = 3100, wy = 0, instance = 0 }, landing = land },
      { wx = 0, wy = 0, instance = 0 })
    T.eq(legs[1].kind, "fly"); T.eq(legs[1].live, true)
  end,

  -- Spieltest: Linie lief bis in die Mitte des Zielrings → endet jetzt am Ringrand
  ["Linie endet am Ringrand (und beginnt an einem Ring am Anfang)"] = function()
    local ns = load()
    local ax, ay, bx, by = ns.MapOverlay.Shorten(0, 0, 100, 0, 0, 8)
    T.near(ax, 0); T.near(bx, 92); T.near(by, 0)
    ax, ay, bx, by = ns.MapOverlay.Shorten(0, 0, 0, -50, 5, 10)
    T.near(ay, -5); T.near(by, -40); T.near(ax, 0); T.near(bx, 0)
  end,

  ["Linie kürzer als beide Ringe zusammen: nichts zeichnen"] = function()
    local ns = load()
    T.eq(ns.MapOverlay.Shorten(0, 0, 10, 0, 6, 6), nil)
  end,

  ["Ringradius aus der Pin-Größe (Außenrand der Ringtextur)"] = function()
    local ns = load()
    T.near(ns.MapOverlay.RingRadius(17), 17 * 30 / 64)
  end,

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
