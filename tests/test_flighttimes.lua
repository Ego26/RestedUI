-- Flugzeiten (Nutzer-Kommentar: Fluguhr fehlte): selbst gemessene Dauer je Strecke merken, sonst schätzen
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Nav/FlightTimes.lua", ns)
  return ns.FlightTimes
end

return {
  -- RestedXP nur über den Adapter: Zielname ohne Knotenlage aus seinen Flugpunkt-Namen
  ["Current: Zielname kommt über den Adapter, auch ohne Knotenlage"] = function()
    local ns = {}
    T.loadAddonFile("RestedUI/Nav/FlightTimes.lua", ns)
    local FT = ns.FlightTimes
    local oldTime, oldRXP = _G.GetTime, _G.RXPCData
    _G.GetTime = function() return 110 end
    _G.RXPCData = nil
    ns.Adapter = { GetFlightInfo = function() return { started = 100, dest = 5 } end,
                   GetFlightNodes = function() return {} end,
                   GetFlightNames = function() return { [5] = "Ratchet" } end }
    ns.Geo = { PlayerPoint = function() return nil end }
    FT.flying, FT.takeoff = true, 100
    local ok, cur = pcall(FT.Current, FT)
    _G.GetTime, _G.RXPCData = oldTime, oldRXP
    T.truthy(ok, tostring(cur))
    T.eq(cur.name, "Ratchet")
  end,

  -- Spieltest: nach einem Reload im Flug waren Ziel und Restzeit weg (nur „Im Flug“, Linie gerade zum Ziel)
  ["Resume: gemerkter Flug gilt nach einem Reload weiter, nicht nach Neustart oder zu lange her"] = function()
    local FT = load()
    local saved = { takeoff = 100, dest = 7 }
    T.eq(FT.Resume(saved, 300).dest, 7); T.eq(FT.Resume(saved, 300).takeoff, 100)
    T.eq(FT.Resume(saved, 50), nil, "Spiel neu gestartet (Uhr kleiner)")
    T.eq(FT.Resume(saved, 100 + FT.MAX_SEC + 1), nil, "zu lange her")
    T.eq(FT.Resume(nil, 300), nil)
    T.eq(FT.Resume({ takeoff = 100 }, 300).dest, nil, "ohne Ziel: wenigstens die Startzeit")
  end,
  ["Record/Get: gemessene Dauer je Strecke, Gegenrichtung als Rückfall"] = function()
    local FT = load()
    local store = {}
    T.eq(FT.Record(store, "Horde", 10, 20, 95.4), true)
    T.eq(FT.Get(store, "Horde", 10, 20), 95)
    T.eq(FT.Get(store, "Horde", 20, 10), 95, "Gegenrichtung als Schätzung")
    T.eq(FT.Get(store, "Alliance", 10, 20), nil, "andere Fraktion")
    T.eq(FT.Get(store, "Horde", 10, 30), nil)
    T.eq(FT.Get(nil, "Horde", 10, 20), nil)
    FT.Record(store, "Horde", 20, 10, 101)
    T.eq(FT.Get(store, "Horde", 20, 10), 101, "eigene Richtung vor Gegenrichtung")
  end,

  ["Record: unplausible Flüge werden nicht gemerkt"] = function()
    local FT = load()
    local store = {}
    T.eq(FT.Record(store, "Horde", 10, 20, 3), false, "zu kurz")
    T.eq(FT.Record(store, "Horde", 10, 20, 4000), false, "zu lang")
    T.eq(FT.Record(store, "Horde", nil, 20, 90), false)
    T.eq(FT.Record(store, "Horde", 10, 10, 90), false, "Start = Ziel")
    T.eq(FT.Get(store, "Horde", 10, 20), nil)
  end,

  ["Estimate: Restentfernung durch Geschwindigkeit, sonst Standardtempo"] = function()
    local FT = load()
    local p = { wx = 0, wy = 0, instance = 1 }
    local d = { wx = 300, wy = 400, instance = 1 }
    T.eq(FT.Estimate(p, d, 25), 20)
    T.eq(FT.Estimate(p, d, 0), 500 / FT.SPEED)
    T.eq(FT.Estimate(p, { wx = 1, wy = 1, instance = 2 }, 25), nil, "anderer Kontinent")
    T.eq(FT.Estimate(nil, d, 25), nil)
  end,

  -- Reihenfolge: RestedXPs Flugzeit, eigene gemessene, sonst Schätzung („ca.“)
  ["Left: Restzeit aus RestedXP, gelernt oder geschätzt, nie negativ"] = function()
    local FT = load()
    local fi = { started = 100, sec = 90 }
    local left, approx, total = FT.Left(fi, 130, 200, function() return 999 end)
    T.eq(left, 60); T.eq(approx, false); T.eq(total, 90)
    left, approx, total = FT.Left({ started = 100 }, 130, 80, function() return 999 end)
    T.eq(left, 50); T.eq(approx, false); T.eq(total, 80)
    left, approx, total = FT.Left({ started = 100 }, 130, nil, function() return 42 end)
    T.eq(left, 42); T.eq(approx, true); T.eq(total, nil)
    T.eq((FT.Left({ started = 100, sec = 20 }, 130)), 0)
    T.eq(FT.Left({ started = 100 }, 130, nil, function() return nil end), nil)
    T.eq(FT.Left(nil, 130), nil)
  end,
}
