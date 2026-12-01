local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  return ns.Geo
end

return {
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
}
