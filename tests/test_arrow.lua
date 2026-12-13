-- Pfeil aus, Weg auf der Karte an: die Navigation rechnet weiter (für die Kartenlinie), der Pfeil bleibt versteckt.
-- Nutzer: „wer den Pfeil abschalten will, möchte beide Pfeile deaktivieren (RestedXP und RestedUI)“.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/UI/Arrow.lua", ns)
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  return ns
end

local function stub(rec)
  return setmetatable({}, { __index = function(_, k)
    if k == "Hide" then return function() rec.hidden = true; rec.shown = false end end
    if k == "Show" then return function() rec.shown = true; rec.hidden = false end end
    return function() end
  end })
end

local function run(setup)
  local ns = load()
  local rec, computed = {}, 0
  local f = stub(rec)
  rawset(f, "tex", stub({})); rawset(f, "stone", stub({}))
  rawset(f, "hint", stub({})); rawset(f, "info", stub({}))
  ns.Arrow.frame = f
  ns.Navigator = { deps = {}, Compute = function()
    computed = computed + 1
    return { status = "ok", point = { wx = 1, wy = 1, instance = 0 }, dist = 10 }
  end }
  setup(ns)
  local oldTime = _G.GetTime
  _G.GetTime = function() return 0 end
  pcall(ns.Arrow.Update, ns.Arrow)
  _G.GetTime = oldTime
  return rec, computed
end

-- Navigator-Anbindung: liefert die Abhängigkeiten, die der Pfeil dem Navigator gibt.
-- parts: Attrappen für Departure, QuestService, Adapter-Felder …; now: Spielzeit
local function connect(parts, clock)
  local ns = { W = {} }
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/UI/Arrow.lua", ns)
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  local deps
  ns.Navigator = { SetDeps = function(_, d) deps = d end, Invalidate = function() end }
  ns.Adapter = { GetFlightNodes = function() parts.nodeReads = (parts.nodeReads or 0) + 1; return parts.nodes or {} end,
    GetFlightInfo = function() return parts.flight end,
    GetRecentFlyLocation = function() return parts.flyLoc end,
    GetArrowChain = function() return "chain" end, GetArrowVia = function() return "via" end }
  ns.Route = { FlyNode = function(loc, nodes) return loc and { fromLoc = loc, count = #nodes } or nil end }
  for k, v in pairs(parts.ns or {}) do ns[k] = v end
  local olds = { LibStub = _G.LibStub, GetTime = _G.GetTime, CreateFrame = _G.CreateFrame }
  _G.LibStub = function() return nil end
  _G.GetTime = function() return clock.now end
  _G.CreateFrame = nil
  ns.Arrow:ConnectNavigator()
  _G.LibStub, _G.CreateFrame = olds.LibStub, olds.CreateFrame
  return deps, ns, function() _G.GetTime = olds.GetTime end
end

local function targetOf(name) return { GetNavTarget = function() return name end } end

return {
  ["Navigator-Ziel: Bevor du gehst, dann Quest-Umweg, dann Guide, Abstecher, Fundgebiet"] = function()
    local clock = { now = 0 }
    local order = { "dep", "quest", "guide", "detour", "area" }
    for first = 1, #order + 1 do
      local has = {}
      for i = first, #order do has[order[i]] = true end
      local qs = targetOf(has.quest and "quest" or nil); qs.deps = {}
      local deps, ns, done = connect({ ns = {
        Departure = targetOf(has.dep and "dep" or nil), QuestService = qs,
        MapOverlay = { GetAreaTarget = function() return has.area and "area" or nil end },
      } }, clock)
      ns.Arrow.GuideTarget = function() return has.guide and "guide" or nil end
      ns.Arrow.DetourTarget = function() return has.detour and "detour" or nil end
      T.eq(deps.target(), order[first], "ab " .. tostring(order[first]))
      -- Guide-Kette nur, wenn der Pfeil RestedXPs Ziel folgt
      local own = order[first] == "dep" or order[first] == "quest"
      T.eq(type(deps.chain()), own and "table" or "string", tostring(order[first]))
      if own then T.eq(#deps.chain(), 0) end
      -- Zwischenpunkte vor dem Ziel nur, wenn der Pfeil genau RestedXPs Ziel folgt (nicht Abstecher, Fundgebiet)
      T.eq(deps.via(), order[first] == "guide" and "via" or nil, "via " .. tostring(order[first]))
      done()
    end
    -- Quest-Umweg ohne angeschlossenen Dienst (deps fehlt) zählt nicht
    local deps, ns, done = connect({ ns = { QuestService = targetOf("quest") } }, clock)
    ns.Arrow.GuideTarget = function() return "guide" end
    T.eq(deps.target(), "guide"); T.eq(deps.chain(), "chain")
    done()
  end,

  ["Navigator-Flugziel: laufender Flug, sonst Flugkarten-Haken, sonst abgehakter Flug-Schritt"] = function()
    local clock = { now = 1000 }
    local nodes = { { id = 1, name = "Sturmwind" }, { id = 2, name = "Westfall" } }
    local parts = { nodes = nodes, flight = { dest = 2, started = 900, sec = 120 },
      ns = { TaxiHint = { DestId = function() return 1 end } } }
    local deps, _, done = connect(parts, clock)
    T.eq(deps.taxiDest().name, "Westfall", "laufender Flug")
    clock.now = 900 + 151 -- Flugzeit + 30 s vorbei: alter Eintrag
    T.eq(deps.taxiDest().name, "Sturmwind", "Haken auf der Flugkarte")
    done()
    parts.ns, parts.flyLoc = {}, "Westfall-Ort"
    deps, _, done = connect(parts, clock)
    local n = deps.taxiDest()
    T.eq(n.fromLoc, "Westfall-Ort", "abgehakter Flug-Schritt"); T.eq(n.count, 2)
    parts.flyLoc = nil
    T.eq(deps.taxiDest(), nil)
    -- ohne Flugzeit gilt ein Flug höchstens 30 min
    parts.flight = { dest = 2, started = 0 }
    clock.now = 1799; T.eq(deps.taxiDest().name, "Westfall")
    clock.now = 1801; T.eq(deps.taxiDest(), nil)
    done()
  end,

  ["Navigator-Restflugzeit: selbst gemessen zuerst, sonst RestedXPs Flugzeit"] = function()
    local clock = { now = 1000 }
    local parts = { flight = { dest = 2, started = 950, sec = 120 },
      ns = { FlightTimes = { Current = function() return { left = 42, approx = true } end } } }
    local deps, _, done = connect(parts, clock)
    local left, approx = deps.taxiLeft()
    T.eq(left, 42); T.eq(approx, true)
    done()
    parts.ns = { FlightTimes = { Current = function() return {} end } }
    deps, _, done = connect(parts, clock)
    T.eq(deps.taxiLeft(), 70)
    clock.now = 1200; T.eq(deps.taxiLeft(), nil, "Flug vorbei")
    parts.flight = { dest = 2, started = 1190 }
    T.eq(deps.taxiLeft(), nil, "ohne Flugzeit")
    done()
  end,

  ["Navigator-Flugpunkte: höchstens alle 30 s gelesen, nach dem Lernen sofort"] = function()
    local clock = { now = 100 }
    local parts = { nodes = { { id = 1 } } }
    local deps, ns, done = connect(parts, clock)
    deps.nodes(); deps.nodes(); deps.taxiDest()
    clock.now = 129; deps.nodes()
    T.eq(parts.nodeReads, 1)
    clock.now = 131; deps.nodes()
    T.eq(parts.nodeReads, 2)
    ns.Arrow.resetNodes(); deps.taxiDest()
    T.eq(parts.nodeReads, 3, "nach dem Lernen")
    done()
  end,

  -- Spieltest: „sobald er skaliert rutscht er nach oben“ – die Mitte des Pfeils bleibt stehen
  ["Pfeil skalieren: Mitte bleibt am selben Bildschirmort, Lage gespeichert"] = function()
    local G = dofile("tests/scalegeo.lua")
    local ns = { W = {} }
    T.loadAddonFile("RestedUI/Locale.lua", ns)
    T.loadAddonFile("RestedUI/Core.lua", ns)
    T.loadAddonFile("RestedUI/UI/Arrow.lua", ns)
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    local f = G.Frame(160, 96, 1)
    f:SetPoint("TOP", UIParent, "TOP", 0, -120)
    ns.Arrow.frame = f
    local x, y = G.OnScreen(f.point, 160, 96, 1, "CENTER")
    ns.db.nav.arrowScale = 0.5
    ns.Arrow:ApplyScale(true)
    T.eq(f.scale, 0.5)
    local x2, y2 = G.OnScreen(f.point, 160, 96, 0.5, "CENTER")
    T.truthy(math.abs(x - x2) < 1e-6 and math.abs(y - y2) < 1e-6, y .. " ≠ " .. y2)
    T.eq(ns.db.nav.arrowPoint[5], f.point[5], "gespeichert")
    ns.db.nav.arrowScale = 0.5
    ns.Arrow:ApplyScale(true)
    T.eq(ns.db.nav.arrowPoint[5], f.point[5])
    local x3, y3 = G.OnScreen(f.point, 160, 96, 0.5, "CENTER")
    T.truthy(math.abs(y - y3) < 1e-6, "gleiche Skalierung: bleibt")
    -- Profilwechsel: die Lage des neuen Profils gehört zu dessen Skalierung, nichts umrechnen
    ns.db.nav.arrowPoint = { "TOP", "UIParent", "TOP", 0, -120 }
    ns.db.nav.arrowScale = 1.5
    ns.Arrow:ApplyScale()
    T.eq(f.scale, 1.5)
    T.eq(ns.db.nav.arrowPoint[5], -120, "Profil-Lage unverändert")
  end,

  ["Pfeil aus, Weg an: Navigation rechnet, Pfeil versteckt"] = function()
    local rec, computed = run(function(ns) ns.db.nav.arrow = false end)
    T.eq(computed, 1, "Kartenlinie braucht die Route")
    T.eq(rec.hidden, true)
    T.truthy(not rec.shown, "Pfeil nicht gezeigt")
  end,

  ["Pfeil und Weg aus: nichts rechnen, Pfeil versteckt"] = function()
    local rec, computed = run(function(ns) ns.db.nav.arrow = false; ns.db.nav.mapLine = false end)
    T.eq(computed, 0)
    T.eq(rec.hidden, true)
  end,

  -- CurseForge-Wunsch: Farbe des Pfeils wählen. Nur der Fußweg; Grün am Ziel trägt eine Bedeutung und bleibt
  ["gewählte Pfeilfarbe auf dem Weg, Grün am Ziel bleibt"] = function()
    local function color(choice, arrived)
      local ns = load()
      T.loadAddonFile("RestedUI/Theme.lua", ns)
      T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
      T.loadAddonFile("RestedUI/UI/Arrow.lua", ns)
      ns.db.nav.arrowColor = choice
      local got
      local tex = setmetatable({}, { __index = function(_, k)
        if k == "SetVertexColor" then return function(_, r, g, b) got = { r, g, b } end end
        return function() end
      end })
      local f = stub({})
      rawset(f, "tex", tex); rawset(f, "stone", stub({})); rawset(f, "hint", stub({})); rawset(f, "info", stub({}))
      ns.Arrow.frame = f
      -- Ziel-Zeile und Hinweise lesen Schritte; hier geht es nur um die Farbe
      ns.Arrow.UpdateGoal, ns.Arrow.UpdatePill, ns.Arrow.ShowStone = function() end, function() end, function() end
      ns.Navigator = { deps = {}, Compute = function()
        return { status = "ok", point = { wx = 1, wy = 1, instance = 0 }, dist = 10, arrived = arrived }
      end }
      local oldTime = _G.GetTime
      _G.GetTime = function() return 0 end
      local ok, err = pcall(ns.Arrow.Update, ns.Arrow)
      _G.GetTime = oldTime
      T.truthy(ok, tostring(err))
      return got, ns.Theme
    end
    -- frei gewählt (Farbwähler, „rrggbb“)
    local got, Theme = color("ff5722", false)
    T.eq(got[1], 1); T.near(got[2], 0x57 / 255, 1e-9); T.near(got[3], 0x22 / 255, 1e-9)
    got = color("ff5722", true)
    local r, g, b = Theme.RGBA("turnin")
    T.eq(got[1], r, "am Ziel grün"); T.eq(got[2], g)
    got = color("unbekannt", false)
    r, g, b = Theme.RGBA("gold")
    T.eq(got[1], r, "unbekannte Wahl: Gold"); T.eq(got[3], b)
  end,

  -- Spieltest 08.12.: „Fliegt nach Booty Bay“, Ruhestein in Booty Bay bereit → Ziel-Zeile nennt den Ruhestein
  ["Ziel-Zeile: Ruhestein statt Boot, Zeppelin oder Flug"] = function()
    local function goalFor(text, status)
      local ns = load()
      T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
      T.loadAddonFile("RestedUI/Nav/Hearth.lua", ns)
      local got
      ns.Arrow.frame = { goal = { SetText = function(_, t) got = t end } }
      ns.Adapter = { GetActiveSteps = function() return {} end, GetCurrentIndex = function() return 22 end }
      ns.ViewModel = { TargetStep = function() return nil end, TargetInfo = function() return nil end,
        SideTarget = function() return nil end, ArrowGoal = function() return text end }
      ns.Navigator = { GetState = function() return { status = status or "ok" } end }
      ns.Hearth.TripTask = function() return { text = text } end
      ns.Hearth.Bind = function() return "Booty Bay" end
      local oldTime = _G.GetTime
      _G.GetTime = function() return 0 end
      local ok, err = pcall(ns.Arrow.UpdateGoal, ns.Arrow)
      _G.GetTime = oldTime
      T.truthy(ok, tostring(err))
      return got
    end
    T.eq(goalFor("Fliegt nach Booty Bay im Schlingendorntal"), "Hearth to Booty Bay (instead of flying)")
    T.eq(goalFor("Nehmt das Boot nach Booty Bay"), "Hearth to Booty Bay (instead of the boat)")
    T.eq(goalFor("Nehmt den Zeppelin nach Booty Bay"), "Hearth to Booty Bay (instead of the zeppelin)")
    T.eq(goalFor("Fliegt nach Booty Bay im Schlingendorntal", "taxi"), "Fliegt nach Booty Bay im Schlingendorntal",
      "im Flug bleibt der Guide-Text")
  end,

  -- Spieltest 08.12.: Flug-Schritt ohne Wegpunkt, Ruhestein zum Heimatort → Symbol mit Text statt leerem Platz
  ["Ruhestein ohne Wegpunkt: Pfeil sichtbar mit Ruhestein-Symbol"] = function()
    local stoneRec, texRec = {}, {}
    local rec = run(function(ns)
      rawset(ns.Arrow.frame, "stone", setmetatable({}, { __index = function(_, k)
        if k == "SetShown" then return function(_, on) stoneRec.shown = on end end
        return function() end
      end }))
      rawset(ns.Arrow.frame, "tex", stub(texRec))
      ns.Arrow.UpdateGoal, ns.Arrow.UpdatePill = function() end, function() end
      ns.Navigator.Compute = function()
        return { status = "hearth", hearth = true, hint = "Benutze deinen Ruhestein: Booty Bay", eta = 20 }
      end
    end)
    T.eq(rec.shown, true)
    T.eq(stoneRec.shown, true)
    T.eq(texRec.hidden, true, "kein Pfeil unter dem Symbol")
  end,

  -- Flugroute: der Pfeil zeigt auf den Flugmeister (ohne Schrittnummer), die Ziel-Zeile gehört trotzdem zum Schritt
  -- am Ziel (z. B. ein Nebenbei-Schritt)
  ["Ziel-Zeile: Schritt des Ziels, nicht des Zwischenpunkts"] = function()
    local ns = load()
    local got = {}
    ns.Arrow.frame = { goal = { SetText = function() end } }
    ns.Adapter = { GetActiveSteps = function() return {} end, GetCurrentIndex = function() return 77 end }
    ns.ViewModel = { TargetStep = function(_, idx) got.target = idx end, TargetInfo = function() return nil end,
      SideTarget = function(_, idx) got.side = idx end, ArrowGoal = function() return "" end }
    ns.Navigator = { GetState = function()
      return { status = "ok", point = { wx = 1, wy = 1, instance = 0 }, goal = { wx = 9, wy = 9, instance = 0, stepIndex = 80 } }
    end }
    local oldTime = _G.GetTime
    _G.GetTime = function() return 0 end
    local ok, err = pcall(ns.Arrow.UpdateGoal, ns.Arrow)
    _G.GetTime = oldTime
    T.truthy(ok, tostring(err))
    T.eq(got.target, 80); T.eq(got.side, 80)
  end,

  ["Pfeil an: Pfeil sichtbar"] = function()
    local rec, computed = run(function() end)
    T.eq(computed, 1)
    T.eq(rec.shown, true)
  end,
}
