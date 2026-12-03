local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  return ns.Geo
end

return {
  -- Spieltest: „Yards ist nur englisch?“ – deutsches Spiel zeigt Meter (Pfeil und Kartentooltip)
  ["Einheit nach Spielsprache"] = function()
    local G = load()
    local orig = _G.GetLocale
    _G.GetLocale = function() return "deDE" end
    T.eq(G.Unit(), "m")
    _G.GetLocale = function() return "enUS" end
    T.eq(G.Unit(), "yd")
    _G.GetLocale = orig
  end,

  -- Spieltest: im Kampf liefert der Forever-Client geheime Zahlen (GetUnitSpeed …); vergleichen
  -- bricht ab und schaltete die Navigation ab. Geheime Werte gelten als „nicht lesbar“.
  ["Readable: geheime Werte → nil, sonst der Wert"] = function()
    local G = load()
    local orig = _G.issecretvalue
    _G.issecretvalue = nil
    T.eq(G.Readable(7), 7, "Client ohne geheime Werte")
    local secret = {}
    _G.issecretvalue = function(v) return v == secret end
    T.eq(G.Readable(secret), nil)
    T.eq(G.Readable(4.5), 4.5)
    T.eq(G.Readable(nil), nil)
    _G.issecretvalue = orig
  end,

  ["Distanz 3-4-5"] = function()
    T.near(load().Distance(0, 0, 3, 4), 5)
  end,

  ["ETA aus Entfernung und Geschwindigkeit"] = function()
    local G = load()
    T.near(G.ETA(70, 7), 10)
    T.eq(G.ETA(70, 0), nil)
    T.eq(G.ETA(70, nil), nil)
  end,

  ["Entfernung in Metern oder Yards"] = function()
    local G = load()
    T.eq(G.FormatDistance(100, "m"), "91 m")
    T.eq(G.FormatDistance(100, "yd"), "100 yd")
    T.eq(G.FormatDistance(0.4, "m"), "0 m")
  end,

  ["Zeit als Sekunden oder Minuten"] = function()
    local G = load()
    T.eq(G.FormatTime(40), "40 s")
    T.eq(G.FormatTime(100), "1:40")
    T.eq(G.FormatTime(3723), "1:02:03")
    T.eq(G.FormatTime(nil), nil)
  end,

  ["Abstand Punkt zu Strecke"] = function()
    local G = load()
    T.near(G.PointSegmentDistance(50, 10, 0, 0, 100, 0), 10)
    T.near(G.PointSegmentDistance(110, 0, 0, 0, 100, 0), 10)
    T.near(G.PointSegmentDistance(-3, -4, 0, 0, 100, 0), 5)
  end,

  ["Punkte entlang einer Strecke"] = function()
    local d = load().Dots(0, 0, 100, 0, 25)
    T.eq(#d, 4)
    T.near(d[1].x, 25)
    T.near(d[4].x, 100); T.near(d[4].y, 0)
    T.eq(#load().Dots(0, 0, 0, 0, 25), 0)
  end,

  ["nächster Punkt"] = function()
    local p, dist = load().Nearest({ { x = 10, y = 0 }, { x = 3, y = 4 }, { x = 50, y = 50 } }, 0, 0)
    T.eq(p.x, 3)
    T.near(dist, 5)
    T.eq(load().Nearest({}, 0, 0), nil)
  end,

  ["Ziel auf anderem Kontinent"] = function()
    local G = load()
    T.eq(G.Relative({ wx = 1, wy = 1, instance = 1 }, { wx = 0, wy = 0, instance = 0 }), "otherContinent")
    T.eq(G.Relative({ wx = 1, wy = 1, instance = 0 }, { wx = 0, wy = 0, instance = 0 }), "ok")
    T.eq(G.Relative(nil, { wx = 0, wy = 0, instance = 0 }), "none")
    T.eq(G.Relative({ wx = 1, wy = 1, instance = 0 }, nil), "none")
  end,

  -- Review Teil 6: Minimap-Linien selbst projizieren (wie HereBeDragons-Pins drawMinimapPin)
  ["MinimapOffset: Versatz zur Minimap-Mitte wie HereBeDragons, mit Drehung"] = function()
    local G = load()
    local x, y = G.MinimapOffset(0, 0, -50, 0, 100, 70, 70, false, 0)
    T.near(x, 35); T.near(y, 0)
    x, y = G.MinimapOffset(0, 0, 0, -50, 100, 70, 70, false, 0)
    T.near(x, 0); T.near(y, -35)
    -- drehende Minimap, Blickrichtung 90°
    x, y = G.MinimapOffset(0, 0, -50, 0, 100, 70, 70, true, math.pi / 2)
    T.near(x, 0); T.near(y, -35)
  end,

  -- Teil 6: durchgehende Linie auf der Minimap – Strecke auf den sichtbaren Kreis kürzen
  ["ClipSegment: Strecke auf Kreis gekürzt, außerhalb nil"] = function()
    local G = load()
    -- ganz innen: unverändert
    local x1, y1, x2, y2 = G.ClipSegment(0, 0, 10, 0, 0, 0, 100)
    T.near(x1, 0); T.near(x2, 10)
    -- von innen nach weit draußen: Ende auf dem Kreis
    x1, y1, x2, y2 = G.ClipSegment(0, 0, 500, 0, 0, 0, 100)
    T.near(x1, 0); T.near(x2, 100); T.near(y2, 0)
    -- quer durch: beide Enden auf dem Kreis
    x1, y1, x2, y2 = G.ClipSegment(-500, 0, 500, 0, 0, 0, 100)
    T.near(x1, -100); T.near(x2, 100)
    -- vorbei: nil
    T.eq(G.ClipSegment(-500, 200, 500, 200, 0, 0, 100), nil)
    T.eq(G.ClipSegment(200, 0, 500, 0, 0, 0, 100), nil)
  end,

  ["Punkt im Vieleck (auch mit Einbuchtung)"] = function()
    local G = load()
    -- Quadrat 0..10 mit Bucht unten in der Mitte (x 4..6, y 8..10)
    local poly = { { 0, 0 }, { 10, 0 }, { 10, 10 }, { 6, 10 }, { 6, 8 }, { 4, 8 }, { 4, 10 }, { 0, 10 } }
    T.eq(G.InPolygon(5, 5, poly), true)
    T.eq(G.InPolygon(1, 9, poly), true)
    T.eq(G.InPolygon(5, 9, poly), false)
    T.eq(G.InPolygon(11, 5, poly), false)
    T.eq(G.InPolygon(-1, -1, poly), false)
  end,

  -- Fehler im Spiel: „HBD and HBD:Get…()“ kürzte auf einen Rückgabewert → wy/instance fehlten
  -- Spieltest: im Kampf keine Linie/Ringe auf den Karten. Forever macht Werte im Kampf geheim; dann gilt
  -- die letzte lesbare Position (wie bei der Laufgeschwindigkeit), statt gar keiner.
  ["geheime Position im Kampf: letzte lesbare Position gilt weiter"] = function()
    local G = load()
    local SECRET = {}
    _G.issecretvalue = function(v) return v == SECRET end
    local pos = { 100, 200, 0 }
    local hbd = { GetPlayerWorldPosition = function() return pos[1], pos[2], pos[3] end }
    local p = G.PlayerPoint(hbd)
    T.eq(p.wx, 100); T.eq(p.stale, nil)
    pos = { SECRET, SECRET, 0 }
    p = G.PlayerPoint(hbd)
    T.eq(p and p.wx, 100); T.eq(p and p.wy, 200); T.eq(p and p.instance, 0); T.eq(p and p.stale, true)
    pos = { 150, 250, 0 }
    p = G.PlayerPoint(hbd)
    T.eq(p.wx, 150); T.eq(p.stale, nil)
    _G.issecretvalue = nil
  end,

  ["geheime Position ohne frühere: keine"] = function()
    local G = load()
    local SECRET = {}
    _G.issecretvalue = function(v) return v == SECRET end
    T.eq(G.PlayerPoint({ GetPlayerWorldPosition = function() return SECRET, SECRET, 0 end }), nil)
    _G.issecretvalue = nil
  end,

  ["Spieler- und Zonenpunkt aus HBD sind vollständig"] = function()
    local G = load()
    local hbd = {
      GetPlayerWorldPosition = function() return 100, 200, 0 end,
      GetWorldCoordinatesFromZone = function(_, x, y, map) return x * 10, y * 10, map == 1 and 1 or 0 end,
    }
    local p = G.PlayerPoint(hbd)
    T.eq(p.wx, 100); T.eq(p.wy, 200); T.eq(p.instance, 0)
    local z = G.ZonePoint(hbd, 1, 0.5, 0.25)
    T.eq(z.wx, 5); T.eq(z.wy, 2.5); T.eq(z.instance, 1)
    T.eq(G.PlayerPoint(nil), nil)
    T.eq(G.ZonePoint(nil, 1, 0.5, 0.5), nil)
    T.eq(G.PlayerPoint({ GetPlayerWorldPosition = function() return nil, nil, 0 end }), nil)
  end,
}
