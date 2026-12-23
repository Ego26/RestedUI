local function load()
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Route.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Navigator.lua", ns)
  return ns
end

-- Welt in Yards, Geschwindigkeit 7
local function world(opts)
  local w = {
    player = { wx = 0, wy = 0, instance = 0 },
    target = opts.target,
    onTaxi = false,
    nodes = opts.nodes or {},
  }
  w.deps = {
    playerPos = function() return w.player end,
    target = function() return w.target end,
    onTaxi = function() return w.onTaxi end,
    nodes = function() return w.nodes end,
    flightTime = opts.flightTime or function() return nil end,
    speed = function() return 7 end,
  }
  return w
end

local A = { id = 1, wx = 100, wy = 0, instance = 0, known = true, name = "Menethil Harbor, Wetlands" }
local B = { id = 2, wx = 9900, wy = 0, instance = 0, known = true, name = "Southshore, Hillsbrad" }
local function fly(a, b) if a == 1 and b == 2 then return 60 end end

return {
  -- Ruhestein: Hinweis, Symbol statt Pfeil, nach der Reise (Abklingzeit) neu planen
  -- Spieltest 08.12. (Die Versunkene Stadt, Schritt 22): „Fliegt nach Booty Bay“ hat keinen Wegpunkt, also kein
  -- Ziel; mit Ruhestein nach Booty Bay soll der Pfeil trotzdem das Ruhestein-Symbol mit Text zeigen
  ["Reise zum Heimatort ohne Wegpunkt: Ruhestein-Symbol statt nichts"] = function()
    local ns = load()
    local w = world({ target = nil })
    local h = { ready = true, trip = true, name = "Booty Bay" }
    local calls = 0
    w.deps.hearth = function() calls = calls + 1; return h end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "hearth"); T.eq(s.hearth, true)
    T.eq(s.hint, "Benutze deinen Ruhestein: Booty Bay")
    T.eq(s.point, nil); T.eq(s.dist, nil); T.eq(s.eta, 20)
    -- gelernter Heimatort: Entfernung dorthin (gleicher Kontinent)
    h.point = { wx = 300, wy = 400, instance = 0 }
    s = ns.Navigator:Compute(2)
    T.near(s.dist, 500); T.eq(s.point, h.point)
    -- höchstens einmal pro Sekunde nachfragen (liest Guide-Schritte)
    local before = calls
    ns.Navigator:Compute(2.3); ns.Navigator:Compute(2.6)
    T.eq(calls, before)
    -- keine Reise zum Heimatort (oder Ruhestein nicht bereit): wie bisher kein Pfeil
    h.trip = false
    T.eq(ns.Navigator:Compute(4).status, "none")
    w.deps.hearth = function() return nil end
    T.eq(ns.Navigator:Compute(6).status, "none")
    -- ohne Spielerposition nichts
    w.deps.hearth = function() return { ready = true, trip = true, name = "Booty Bay" } end
    w.player = nil
    T.eq(ns.Navigator:Compute(8).status, "none")
  end,

  ["Ruhestein vom Guide: Hinweis mit Ort, danach neu planen"] = function()
    local ns = load()
    local w = world({ target = { wx = 3650, wy = 0, instance = 0 } })
    local h = { ready = true, guide = true, name = "Theramore" }
    w.deps.hearth = function() return h end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "ok"); T.eq(s.hearth, true)
    T.eq(s.hint, "Benutze deinen Ruhestein: Theramore")
    T.eq(ns.Navigator.route.mode, "hearth")
    -- gereist: Ruhestein abklingend, Spieler nah am Ziel → zu Fuß
    h.ready = false
    w.player = { wx = 3600, wy = 0, instance = 0 }
    s = ns.Navigator:Compute(1)
    T.eq(ns.Navigator.route.mode, "walk"); T.eq(s.hearth, nil); T.near(s.dist, 50)
  end,

  ["Ruhestein mit bekanntem Heimatort: Restzeit = Ruhestein + Fußweg"] = function()
    local ns = load()
    local w = world({ target = { wx = 3650, wy = 0, instance = 0 } })
    w.deps.hearth = function() return { ready = true, guide = true, name = "Theramore",
      point = { wx = 3580, wy = 0, instance = 0 } } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.hearth, true); T.near(s.eta, 30)
  end,

  ["Ruhestein auf den anderen Kontinent: kein „anderer Kontinent“"] = function()
    local ns = load()
    local w = world({ target = { wx = 50, wy = 0, instance = 1 } })
    w.deps.hearth = function() return { ready = true, name = "Theramore", point = { wx = 0, wy = 0, instance = 1 } } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "ok"); T.eq(s.hearth, true); T.eq(s.dist, nil)
  end,

  -- Teil A: Heimatort auf dem eigenen Kontinent, Ziel drüben → Ruhestein, dann weiter per Schiff
  ["Ruhestein zum Hafen, dann Schiff auf den anderen Kontinent"] = function()
    local ns = load()
    local ship = { kind = "ship", sec = 240, from = { wx = 90000, wy = 0, instance = 0, name = "Menethil Harbor" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    local w = world({ target = { wx = 4300, wy = 0, instance = 1 } })
    w.deps.edges = function() return { ship } end
    w.deps.hearth = function() return { ready = true, guide = true, name = "Menethil",
      point = { wx = 89990, wy = 0, instance = 0 } } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.hint, "Benutze deinen Ruhestein: Menethil")
    T.eq(ns.Navigator.route.mode, "hearth")
    local kinds = {}
    for k, l in ipairs(ns.Navigator.route.legs) do kinds[k] = l.kind end
    T.eq(table.concat(kinds, ","), "hearth,walk,ship,walk")
  end,

  -- Spieltest Gadgetzan: Flugpunkt gelernt, der Pfeil zeigte weiter den Fußweg (Liste/Plan bis zu 45 s alt)
  ["Invalidate: gelernter Flugpunkt gilt sofort, nicht erst beim nächsten Neuplanen"] = function()
    local ns = load()
    local unknownA = { id = 1, wx = 300, wy = 0, instance = 0, known = false, name = "A" }
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { unknownA, B }, flightTime = fly })
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    T.eq(ns.Navigator.route.mode, "walk")
    w.nodes = { A, B }
    ns.Navigator:Compute(1)
    T.eq(ns.Navigator.route.mode, "walk", "ohne Anstoß erst nach REPLAN_SEC")
    ns.Navigator:Invalidate()
    ns.Navigator:Compute(2)
    T.eq(ns.Navigator.route.mode, "fly")
  end,

  ["ohne Ziel status none"] = function()
    local ns = load()
    local w = world({})
    ns.Navigator:SetDeps(w.deps)
    T.eq(ns.Navigator:Compute(0).status, "none")
  end,

  ["Ziel nah: Entfernung, ETA, kein Hinweis"] = function()
    local ns = load()
    local w = world({ target = { wx = 70, wy = 0, instance = 0, radius = 5 } })
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "ok")
    T.near(s.dist, 70)
    T.near(s.eta, 10)
    T.eq(s.hint, nil)
    T.eq(s.point.wx, 70)
  end,

  ["Ziel erreicht"] = function()
    local ns = load()
    local w = world({ target = { wx = 3, wy = 0, instance = 0, radius = 5 } })
    ns.Navigator:SetDeps(w.deps)
    T.eq(ns.Navigator:Compute(0).arrived, true)
  end,

  -- Spieltest: im Questgebiet nur ein Hinweis; Linie/Pfeil führen weiter zum Guide-Punkt (der ist oft
  -- sinnvoll, weil der nächste Schritt in der Nähe liegt)
  ["Im Questgebiet: Hinweis, aber weiter zum Guide-Punkt"] = function()
    local ns = load()
    local w = world({ target = { wx = 500, wy = 0, instance = 0, radius = 5 } })
    w.deps.inArea = function(player, target) return player.wx < 100 and target.wx == 500 end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.inArea, true); T.eq(s.hint, "Im Questgebiet")
    T.eq(s.arrived, false, "nicht grün, solange man nicht am Punkt ist")
    T.eq(s.point.wx, 500); T.truthy(s.route, "Route bleibt (Linie auf den Karten)")
    w.player = { wx = 300, wy = 0, instance = 0 }
    s = ns.Navigator:Compute(1)
    T.eq(s.inArea, nil); T.eq(s.hint, nil)
  end,

  -- Guide-Kette (.goto-Zwischenpunkte): Pfeil zum nächsten Punkt, Restzeit über den ganzen Weg,
  -- Kette im Zustand für die Kartenlinie
  ["Wegkette des Guides: Restzeit über alle Punkte, Kette im Zustand"] = function()
    local ns = load()
    local w = world({ target = { wx = 70, wy = 0, instance = 0, radius = 5 } })
    w.deps.chain = function() return { { wx = 70, wy = 70, instance = 0 }, { wx = 140, wy = 70, instance = 0 } } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.point.wx, 70, "Pfeil zum nächsten Punkt")
    T.near(s.dist, 70)
    T.near(s.eta, (70 + 70 + 70) / 7, 0.01)
    T.eq(#s.chain, 2)
    -- Kette auf anderem Kontinent zählt nicht
    w.deps.chain = function() return { { wx = 70, wy = 70, instance = 1 } } end
    s = ns.Navigator:Compute(1)
    T.near(s.eta, 10); T.eq(s.chain, nil)
  end,

  -- Spieltest 08.12. (Booty Bay → Nesingwary, /rui debug): mit Flug zeigt der Pfeil auf den Flugmeister; die Kette
  -- (Ajeck, Erlgadin nach Nesingwary) begann dort und zog eine Linie quer übers Schlingendorntal. Sie gehört ans Ziel
  ["Wegkette bei Flugroute: beginnt am Ziel, nicht am Flugmeister"] = function()
    local ns = load()
    local target = { wx = 9000, wy = 0, instance = 0 }
    local w = world({ target = target, nodes = { A, B }, flightTime = fly })
    w.deps.chain = function() return { { wx = 9010, wy = 5, instance = 0 } } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(ns.Navigator.route.mode, "fly")
    T.eq(s.point.wx, A.wx, "Pfeil zum Flugmeister")
    T.eq(#s.chain, 1)
    T.eq(s.goal, target, "Kette ab dem Ziel")
  end,

  -- Allgemein: der Pfeil zeigt auf einen Zwischenpunkt (Flugmeister, Anleger), das Ziel des Schritts bleibt bekannt –
  -- für Ziel-Zeile, „Nebenbei“-Hervorhebung, nummerierte Kartenpunkte (/rui debug zeigte target=nil)
  ["Ziel des Schritts bleibt bekannt, auch wenn der Pfeil auf einen Zwischenpunkt zeigt"] = function()
    local ns = load()
    local target = { wx = 9000, wy = 0, instance = 0, stepIndex = 77 }
    local w = world({ target = target, nodes = { A, B }, flightTime = fly })
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.point.wx, A.wx, "Pfeil zum Flugmeister")
    T.eq(s.goal, target)
    T.eq(ns.NavGoalStep(s), 77)
    -- ein Abschnitt: Punkt = Ziel
    w.target = { wx = 50, wy = 0, instance = 0, stepIndex = 12 }
    s = ns.Navigator:Compute(1)
    T.eq(ns.NavGoalStep(s), 12)
    T.eq(ns.NavGoalStep({ point = { stepIndex = 5 } }), 5, "ohne goal: Punkt des Pfeils")
    T.eq(ns.NavGoalStep(nil), nil)
    w.target = nil
    T.eq(ns.Navigator:Compute(2).goal, nil, "ohne Ziel")
  end,

  ["Flugroute: erst Flugmeister, dann Flieg nach, nach Landung zum Ziel"] = function()
    local ns = load()
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B }, flightTime = fly })
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.point.wx, 100)
    T.eq(s.hint, "Zum Flugmeister: Menethil Harbor")
    w.player = { wx = 95, wy = 0, instance = 0 }
    s = ns.Navigator:Compute(1)
    T.eq(s.hint, "Flieg nach Southshore")
    w.onTaxi = true
    T.eq(ns.Navigator:Compute(2).status, "taxi")
    w.onTaxi = false
    w.player = { wx = 9900, wy = 0, instance = 0 }
    s = ns.Navigator:Compute(3)
    T.eq(s.point.wx, 10000)
    T.eq(s.hint, nil)
  end,

  -- Spieltest: im Flug keine Linie. Ziel bleibt im Zustand (Linie, Zielring), Landeplatz aus der Route
  ["Im Flug: Ziel und Landeplatz der geplanten Route bleiben"] = function()
    local ns = load()
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B }, flightTime = fly })
    ns.Navigator:SetDeps(w.deps)
    w.player = { wx = 95, wy = 0, instance = 0 }
    ns.Navigator:Compute(0)
    w.onTaxi = true
    w.player = { wx = 3000, wy = 0, instance = 0 }
    local s = ns.Navigator:Compute(1)
    T.eq(s.status, "taxi")
    T.eq(s.point and s.point.wx, 10000, "Ziel bleibt")
    T.eq(s.landing and s.landing.id, 2, "Landeplatz Southshore")
    T.eq(s.hint, "Im Flug nach Southshore")
    T.near(s.dist, 7000)
  end,

  ["Im Flug: tatsächliches Flugziel vor der Route, ohne Ziel kein Punkt"] = function()
    local ns = load()
    local C = { id = 3, wx = 5000, wy = 0, instance = 0, name = "Refuge Pointe, Arathi" }
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B, C }, flightTime = fly })
    w.deps.taxiDest = function() return C end
    ns.Navigator:SetDeps(w.deps)
    w.onTaxi = true
    local s = ns.Navigator:Compute(0)
    T.eq(s.landing and s.landing.id, 3)
    T.eq(s.hint, "Im Flug nach Refuge Pointe")
    w.target = nil
    s = ns.Navigator:Compute(1)
    T.eq(s.point, nil); T.eq(s.hint, "Im Flug")
  end,

  ["Im Flug zum Hafen, Ziel auf anderem Kontinent: Landeplatz und was danach kommt"] = function()
    -- Spieltest: Flug nach Auberdine, Ziel Menethil → nur „Im Flug“ und darunter „Laufe zu den Docks …“
    local ns = load()
    local Au = { id = 12, wx = 2500, wy = 2000, instance = 1, known = true, name = "Auberdine, Darkshore" }
    local ship = { kind = "ship", sec = 240, from = { wx = 2450, wy = 2050, instance = 1, name = "Auberdine" },
                   to = { wx = 100, wy = 0, instance = 0, name = "Menethil Harbor" } }
    local w = world({ target = { wx = 300, wy = 0, instance = 0 }, nodes = { Au } })
    w.player = { wx = 1000, wy = 1500, instance = 1 }
    w.onTaxi = true
    w.deps.taxiDest = function() return Au end
    w.deps.edges = function() return { ship } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "taxi")
    T.eq(s.landing and s.landing.id, 12)
    T.eq(s.hint, "Im Flug nach Auberdine")
    T.eq(s.nextHint, "Nimm das Schiff nach Menethil Harbor")
    local kinds = {}
    for k, l in ipairs(s.after or {}) do kinds[k] = l.kind end
    T.eq(table.concat(kinds, ","), "walk,ship,walk")
  end,

  ["Im Flug, danach nur noch laufen: kein Danach-Hinweis"] = function()
    local ns = load()
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B }, flightTime = fly })
    w.deps.taxiDest = function() return B end
    ns.Navigator:SetDeps(w.deps)
    w.onTaxi = true
    local s = ns.Navigator:Compute(0)
    T.eq(s.nextHint, nil)
    T.eq(s.after and s.after[#s.after].to.wx, 10000)
  end,

  ["Im Flug: Restzeit bis zur Landung"] = function()
    local ns = load()
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B }, flightTime = fly })
    w.deps.taxiDest = function() return B end
    w.deps.taxiLeft = function() return 42 end
    ns.Navigator:SetDeps(w.deps)
    w.onTaxi = true
    local s = ns.Navigator:Compute(0)
    T.eq(s.flightLeft, 42)
    w.deps.taxiLeft = function() return nil end
    T.eq(ns.Navigator:Compute(1).flightLeft, nil)
  end,

  ["anderer Kontinent"] = function()
    local ns = load()
    local w = world({ target = { wx = 1, wy = 1, instance = 1 } })
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "otherContinent")
    T.eq(s.hint, "Ziel auf anderem Kontinent")
  end,

  ["Lernvorschlag als Hinweis"] = function()
    local ns = load()
    local U = { id = 3, wx = 150, wy = 50, instance = 0, known = false, name = "Refuge Pointe, Arathi" }
    local w = world({ target = { wx = 300, wy = 0, instance = 0 }, nodes = { U } })
    ns.Navigator:SetDeps(w.deps)
    T.eq(ns.Navigator:Compute(0).hint, "Unterwegs Flugpunkt lernen: Refuge Pointe")
  end,

  ["NAV_CHANGED nur bei Wechsel"] = function()
    local ns = load()
    local n = 0
    ns.On(ns.E.NAV_CHANGED, function() n = n + 1 end)
    local w = world({ target = { wx = 70, wy = 0, instance = 0 } })
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    ns.Navigator:Compute(0.1)
    T.eq(n, 1)
    w.target = { wx = 500, wy = 0, instance = 0 }
    ns.Navigator:Compute(0.2)
    T.eq(n, 2)
  end,

  ["Lernhinweis behält den Flugmeister"] = function()
    local ns = load()
    local U = { id = 3, wx = 50, wy = 20, instance = 0, known = false, name = "Refuge Pointe, Arathi" }
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B, U }, flightTime = fly })
    ns.Navigator:SetDeps(w.deps)
    T.eq(ns.Navigator:Compute(0).hint, "Zum Flugmeister: Menethil Harbor · Unterwegs Flugpunkt lernen: Refuge Pointe")
  end,

  ["vom Flugmeister weggegangen: wieder neu planen"] = function()
    local ns = load()
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B }, flightTime = fly })
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    w.player = { wx = 95, wy = 0, instance = 0 }
    T.eq(ns.Navigator:Compute(1).hint, "Flieg nach Southshore")
    w.player = { wx = 200, wy = 0, instance = 0 }
    T.eq(ns.Navigator:Compute(2).hint, "Zum Flugmeister: Menethil Harbor")
  end,

  ["Restzeit ohne Geschwindigkeit bleibt endlich"] = function()
    local ns = load()
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { A, B }, flightTime = fly })
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    w.deps.speed = function() return 0 end
    local s = ns.Navigator:Compute(1)
    T.truthy(s.eta == nil or s.eta < math.huge, "keine unendliche Zeit")
  end,

  ["Schiffsroute: Anlegestelle, unterwegs, nach Ankunft zum Ziel"] = function()
    local ns = load()
    local w = world({ target = { wx = 5000, wy = 0, instance = 1 } })
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    w.deps.edges = function() return { ship } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.point.wx, 100)
    T.eq(s.hint, "Nimm das Schiff nach Theramore")
    T.near(s.eta, 100 / 7 + 240 + 1000 / 7)
    w.player = { wx = 95, wy = 0, instance = 0 }
    T.eq(ns.Navigator:Compute(1).hint, "Nimm das Schiff nach Theramore")
    w.player = { wx = 600, wy = 0, instance = 0 } -- an Bord, das Schiff fährt los
    s = ns.Navigator:Compute(2)
    T.eq(s.status, "transit")
    T.eq(s.hint, "Unterwegs nach Theramore")
    w.player = { wx = 4010, wy = 0, instance = 1 }
    s = ns.Navigator:Compute(3)
    T.eq(s.status, "ok")
    T.eq(s.point.wx, 5000)
    T.eq(s.hint, nil)
  end,

  ["Portal von Darnassus: erst zum Portal, nach dem Teleport direkt zum Ziel"] = function()
    -- Spieltest: in Darnassus zeigte der Pfeil die Luftlinie nach Rut'theran
    local ns = load()
    local w = world({ target = { wx = 600, wy = 950, instance = 0 } })
    w.deps.islands = function()
      return { { instance = 0, poly = { { -500, -500 }, { 1000, -500 }, { 1000, 800 }, { -500, 800 } },
        portal = { kind = "portal", sec = 5, inside = { wx = 50, wy = 0, instance = 0, name = "Darnassus" },
                   outside = { wx = 500, wy = 900, instance = 0, name = "Rut'theran Village" } } } }
    end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.point.wx, 50)
    T.eq(s.hint, "Nimm das Portal nach Rut'theran Village")
    w.player = { wx = 48, wy = 0, instance = 0 }
    T.eq(ns.Navigator:Compute(1).hint, "Nimm das Portal nach Rut'theran Village")
    w.player = { wx = 500, wy = 902, instance = 0 } -- teleportiert
    s = ns.Navigator:Compute(2)
    T.eq(s.status, "ok")
    T.eq(s.point.wx, 600)
    T.eq(s.hint, nil)
  end,

  ["Unterwegs endet nach Zeitüberschreitung (Schiff verpasst) und plant neu"] = function()
    local ns = load()
    local w = world({ target = { wx = 5000, wy = 0, instance = 1 } })
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    w.deps.edges = function() return { ship } end
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    w.player = { wx = 98, wy = 0, instance = 0 }
    ns.Navigator:Compute(1)
    w.player = { wx = 900, wy = 0, instance = 0 } -- ins Landesinnere gelaufen
    T.eq(ns.Navigator:Compute(10).status, "transit")
    local s = ns.Navigator:Compute(1000)
    T.eq(s.status, "ok", "nach Zeitüberschreitung wieder navigieren")
    T.eq(s.point.wx, 100, "zurück zur Anlegestelle")
  end,

  ["Anlegestelle gilt schon mit 20 yd Abstand als erreicht"] = function()
    local ns = load()
    local w = world({ target = { wx = 5000, wy = 0, instance = 1 } })
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    w.deps.edges = function() return { ship } end
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    w.player = { wx = 80, wy = 0, instance = 0 }
    ns.Navigator:Compute(1)
    w.player = { wx = 600, wy = 0, instance = 0 }
    T.eq(ns.Navigator:Compute(2).status, "transit")
  end,

  ["Zieländerung auf dem Schiff hält den Unterwegs-Zustand"] = function()
    local ns = load()
    local w = world({ target = { wx = 5000, wy = 0, instance = 1 } })
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    w.deps.edges = function() return { ship } end
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    w.player = { wx = 98, wy = 0, instance = 0 }
    ns.Navigator:Compute(1)
    w.player = { wx = 600, wy = 0, instance = 0 }
    ns.Navigator:Compute(2)
    w.target = { wx = 5200, wy = 0, instance = 1 }
    T.eq(ns.Navigator:Compute(3).status, "transit")
  end,

  -- Spieltest: in der Tiefenbahn (eigene Instanz) stand nur „Ziel auf anderem Kontinent“, kein Symbol.
  -- Jetzt: Tram-Symbol und die Station, von der aus das Ziel am schnellsten erreichbar ist.
  ["In der Tiefenbahn: Tram statt „anderer Kontinent“, Station nach Ziel, danach normal weiter"] = function()
    local ns = load()
    local w = world({ target = { wx = 9000, wy = 0, instance = 0 } })
    local sw = { wx = 0, wy = 0, instance = 0, name = "Stormwind" }
    local ifo = { wx = 8000, wy = 0, instance = 0, name = "Ironforge" }
    w.deps.edges = function()
      return { { kind = "tram", sec = 90, from = sw, to = ifo }, { kind = "tram", sec = 90, from = ifo, to = sw } }
    end
    w.player = { wx = 50, wy = 50, instance = ns.Navigator.TRAM_INSTANCE }
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "transit")
    T.eq(s.kind, "tram")
    T.eq(s.hint, "Nimm die Tram nach Ironforge")
    T.eq(s.point, w.target, "Ziel bleibt für Karte und Linie")
    w.target = { wx = 300, wy = 0, instance = 0 }
    T.eq(ns.Navigator:Compute(1).hint, "Nimm die Tram nach Stormwind", "Ziel nahe Sturmwind")
    -- ausgestiegen in Eisenschmiede: ganz normal zum Ziel
    w.target = { wx = 9000, wy = 0, instance = 0 }
    ns.Navigator:Compute(2)
    w.player = { wx = 8010, wy = 0, instance = 0 }
    s = ns.Navigator:Compute(3)
    T.eq(s.status, "ok")
    T.eq(s.point.wx, 9000)
  end,

  -- Review: in der Tiefenbahn lief die Stationswahl (zwei volle Wegsuchen) bei jedem Pfeil-Takt
  ["In der Tiefenbahn: Station nur einmal je Ziel berechnen"] = function()
    local ns = load()
    local calls, plan = 0, ns.Route.Plan
    ns.Route.Plan = function(...) calls = calls + 1; return plan(...) end
    local w = world({ target = { wx = 9000, wy = 0, instance = 0 } })
    local sw = { wx = 0, wy = 0, instance = 0, name = "Stormwind" }
    local ifo = { wx = 8000, wy = 0, instance = 0, name = "Ironforge" }
    w.deps.edges = function()
      return { { kind = "tram", sec = 90, from = sw, to = ifo }, { kind = "tram", sec = 90, from = ifo, to = sw } }
    end
    w.player = { wx = 50, wy = 50, instance = ns.Navigator.TRAM_INSTANCE }
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    local first = calls
    T.truthy(first > 0)
    T.eq(ns.Navigator:Compute(1).hint, "Nimm die Tram nach Ironforge")
    T.eq(calls, first, "gleiches Ziel: nicht neu suchen")
    w.target = { wx = 300, wy = 0, instance = 0 }
    T.eq(ns.Navigator:Compute(2).hint, "Nimm die Tram nach Stormwind", "neues Ziel: neu suchen")
  end,

  ["In der Tiefenbahn ohne Tram-Verbindung: Tram-Symbol, kein Fehler"] = function()
    local ns = load()
    local w = world({ target = { wx = 9000, wy = 0, instance = 0 } })
    w.player = { wx = 50, wy = 50, instance = ns.Navigator.TRAM_INSTANCE }
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "transit")
    T.eq(s.kind, "tram")
  end,

  ["Unterwegs auf dem Schiff: Art der Fahrt für das Symbol"] = function()
    local ns = load()
    local w = world({ target = { wx = 5000, wy = 0, instance = 1 } })
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    w.deps.edges = function() return { ship } end
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    w.player = { wx = 95, wy = 0, instance = 0 }
    ns.Navigator:Compute(1)
    w.player = { wx = 600, wy = 0, instance = 0 }
    local s = ns.Navigator:Compute(2)
    T.eq(s.status, "transit")
    T.eq(s.kind, "ship")
  end,

  -- Spieltest: „.goto <Bahneingang Sturmwind>“ + „.zone Ironforge >> Geh zur Tiefeneisenbahn …“ – das Wegziel
  -- ist der Eingang, das eigentliche Ziel die Zone. RestedUI sagte „nach Stormwind“, der Guide „Richtung Ironforge“.
  ["In der Tiefenbahn: Zielzone des Schritts bestimmt die Richtung"] = function()
    local ns = load()
    local sw = { wx = 0, wy = 0, instance = 0, name = "Stormwind", map = 1453 }
    local ifo = { wx = 8000, wy = 0, instance = 0, name = "Ironforge", map = 1455 }
    local w = world({ target = { wx = 10, wy = 0, instance = 0, goalMap = 1455 } })
    w.deps.edges = function()
      return { { kind = "tram", sec = 90, from = sw, to = ifo }, { kind = "tram", sec = 90, from = ifo, to = sw } }
    end
    w.player = { wx = 50, wy = 50, instance = ns.Navigator.TRAM_INSTANCE }
    ns.Navigator:SetDeps(w.deps)
    T.eq(ns.Navigator:Compute(0).hint, "Nimm die Tram nach Ironforge")
  end,

  ["In der Tiefenbahn: Wegziel ist ein Bahneingang → zur anderen Station"] = function()
    local ns = load()
    local sw = { wx = 0, wy = 0, instance = 0, name = "Stormwind" }
    local ifo = { wx = 8000, wy = 0, instance = 0, name = "Ironforge" }
    local w = world({ target = { wx = 30, wy = 20, instance = 0 } })
    w.deps.edges = function()
      return { { kind = "tram", sec = 90, from = sw, to = ifo }, { kind = "tram", sec = 90, from = ifo, to = sw } }
    end
    w.player = { wx = 50, wy = 50, instance = ns.Navigator.TRAM_INSTANCE }
    ns.Navigator:SetDeps(w.deps)
    T.eq(ns.Navigator:Compute(0).hint, "Nimm die Tram nach Ironforge", "schon drin: weg vom Eingang")
  end,

  -- Spieltest: am Ausgang Eisenschmiede (in der Tiefenbahn) stand weiter „Nimm die Tram nach Ironforge“.
  -- Am Bahnsteig der Zielstation: normaler Pfeil zum Ausgang, „Geh raus nach …“.
  ["Tiefenbahn: am Bahnsteig der Zielstation Pfeil zum Ausgang, sonst Tram"] = function()
    local ns = load()
    local T369 = ns.Navigator.TRAM_INSTANCE
    local sw = { wx = 0, wy = 0, instance = 0, name = "Stormwind", map = 1453 }
    local ifo = { wx = 8000, wy = 0, instance = 0, name = "Ironforge", map = 1455,
                  inside = { wx = 10, wy = 37, instance = T369 } }
    local w = world({ target = { wx = 10, wy = 0, instance = 0, goalMap = 1455 } })
    w.deps.edges = function()
      return { { kind = "tram", sec = 90, from = sw, to = ifo }, { kind = "tram", sec = 90, from = ifo, to = sw } }
    end
    ns.Navigator:SetDeps(w.deps)
    w.player = { wx = 40, wy = 37, instance = T369 } -- 30 yd vor dem Ausgang Eisenschmiede
    local s = ns.Navigator:Compute(0)
    T.eq(s.status, "ok")
    T.eq(s.hint, "Geh raus nach Ironforge")
    T.eq(s.point.wx, 10); T.eq(s.point.instance, T369)
    T.near(s.dist, 30)
    T.eq(s.kind, nil, "Pfeil, kein Bahn-Symbol")
    w.player = { wx = 40, wy = 2400, instance = T369 } -- andere Seite / unterwegs
    s = ns.Navigator:Compute(1)
    T.eq(s.status, "transit")
    T.eq(s.hint, "Nimm die Tram nach Ironforge")
  end,
  -- Spieltest Aerie Peak → Sümpfe des Elends: Flug nach Seenhain und Luftlinie über die Berge. Der Guide legt einen
  -- Punkt vor das Ziel (Osten des Dämmerwalds, der Pass) – die Route führt über ihn und fliegt deshalb nach Dunkelhain
  ["Guide-Zwischenpunkt vor dem Ziel: Weg und Flugziel richten sich nach ihm, auch nach der Landung"] = function()
    local ns = load()
    local P = { id = 43, wx = 0, wy = 0, instance = 0, known = true, name = "Aerie Peak" }
    local LS = { id = 5, wx = 10000, wy = 1500, instance = 0, known = true, name = "Lakeshire, Redridge" }
    local DS = { id = 12, wx = 6000, wy = -200, instance = 0, known = true, name = "Darkshire, Duskwood" }
    local times = { ["43:5"] = 300, ["43:12"] = 300 }
    local w = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { P, LS, DS },
      flightTime = function(a, b) return times[a .. ":" .. b] or times[b .. ":" .. a] end })
    local W = { wx = 6000, wy = 0, instance = 0 }
    w.deps.via = function() return { W } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    local legs = s.route.legs
    T.eq(s.hint, "Flieg nach Darkshire")
    T.eq(legs[2].to.name, "Darkshire, Duskwood")
    T.eq(legs[#legs - 1].to, W, "zu Fuß erst zum Zwischenpunkt")
    T.eq(legs[#legs].to.wx, 10000, "dann zum Ziel")
    -- im Flug: der Weg ab der Landung führt ebenfalls über den Punkt
    w.onTaxi = true
    w.deps.taxiDest = function() return DS end
    s = ns.Navigator:Compute(1)
    T.eq(s.after and s.after[1].to, W)
    -- ohne Zwischenpunkt bleibt es beim kürzesten Weg (Kontrolle: Seenhain)
    local ns2 = load()
    local w2 = world({ target = { wx = 10000, wy = 0, instance = 0 }, nodes = { P, LS, DS }, flightTime = w.deps.flightTime })
    ns2.Navigator:SetDeps(w2.deps)
    T.eq(ns2.Navigator:Compute(0).hint, "Flieg nach Lakeshire")
  end,

  -- Spieltest Sturmwind (Ruhestein Theramore, Ziel Gadgetzan): oben stand „Unterwegs nach Ironforge“, nur weil man
  -- am Bahneingang vorbeigelaufen ist. Die Tram fährt in einer eigenen Instanz – daneben stehen ist nicht einsteigen.
  ["Tram: am Bahneingang vorbeigehen ist nicht unterwegs, weggehen plant neu"] = function()
    local ns = load()
    local sw = { wx = 100, wy = 0, instance = 0, name = "Stormwind" }
    local ifo = { wx = 8000, wy = 0, instance = 0, name = "Ironforge" }
    local w = world({ target = { wx = 8100, wy = 0, instance = 0 } })
    w.deps.edges = function()
      return { { kind = "tram", sec = 90, from = sw, to = ifo }, { kind = "tram", sec = 90, from = ifo, to = sw } }
    end
    ns.Navigator:SetDeps(w.deps)
    T.eq(ns.Navigator:Compute(0).hint, "Nimm die Tram nach Ironforge")
    w.player = { wx = 95, wy = 0, instance = 0 } -- am Eingang
    T.eq(ns.Navigator:Compute(1).hint, "Nimm die Tram nach Ironforge")
    w.player = { wx = 100, wy = 45, instance = 0 } -- daran vorbei, gleiche Instanz
    local s = ns.Navigator:Compute(2)
    T.eq(s.status, "ok", "nicht „Unterwegs“")
    T.eq(s.hint, "Nimm die Tram nach Ironforge")
    T.eq(s.point.wx, 100, "weiter zum Eingang")
    -- Ziel ändert sich: neu planen (vorher blockierte der Unterwegs-Zustand das)
    w.target = { wx = 300, wy = 300, instance = 0 }
    s = ns.Navigator:Compute(3)
    T.eq(s.status, "ok"); T.eq(s.point.wx, 300); T.eq(s.hint, nil)
  end,

  -- wie die Tram: ein Portal bringt einen sofort hin – daneben weitergehen ist nicht „Unterwegs“
  ["Portal: am Portal vorbeigehen ist nicht unterwegs"] = function()
    local ns = load()
    local w = world({ target = { wx = 600, wy = 950, instance = 0 } })
    w.deps.islands = function()
      return { { instance = 0, poly = { { -500, -500 }, { 1000, -500 }, { 1000, 800 }, { -500, 800 } },
        portal = { kind = "portal", sec = 5, inside = { wx = 50, wy = 0, instance = 0, name = "Darnassus" },
                   outside = { wx = 500, wy = 900, instance = 0, name = "Rut'theran Village" } } } }
    end
    ns.Navigator:SetDeps(w.deps)
    ns.Navigator:Compute(0)
    w.player = { wx = 48, wy = 0, instance = 0 } -- am Portal
    ns.Navigator:Compute(1)
    w.player = { wx = 50, wy = 40, instance = 0 } -- daran vorbei
    local s = ns.Navigator:Compute(2)
    T.eq(s.status, "ok", "nicht „Unterwegs“")
    T.eq(s.hint, "Nimm das Portal nach Rut'theran Village")
  end,

  -- Spieltest Sturmwind → Gadgetzan, Ruhestein Theramore: der Ruhestein wurde gegen „zu Fuß von Theramore nach
  -- Gadgetzan“ gerechnet. Ohne Reittier war das zu langsam → Tram/Schiff statt Ruhestein. Ab dem Heimatort zählt
  -- der echte Weg (Flug), die Linie zeigt ihn auch.
  ["Ruhestein auf den Kontinent des Ziels: ab dem Heimatort der echte Weg mit Flug"] = function()
    local ns = load()
    local TH = { id = 10, wx = 4000, wy = 10, instance = 1, known = true, name = "Theramore Isle, Dustwallow Marsh" }
    local GZ = { id = 11, wx = 4000, wy = 3400, instance = 1, known = true, name = "Gadgetzan, Tanaris" }
    local w = world({ target = { wx = 4000, wy = 3420, instance = 1 }, nodes = { TH, GZ },
      flightTime = function(a, b) if a == 10 and b == 11 then return 100 end end })
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4050, wy = 0, instance = 1, name = "Theramore" } }
    w.deps.edges = function() return { ship } end
    w.deps.hearth = function() return { ready = true, name = "Theramore", point = { wx = 4000, wy = 0, instance = 1 } } end
    ns.Navigator:SetDeps(w.deps)
    local s = ns.Navigator:Compute(0)
    T.eq(s.hearth, true, "Ruhestein statt Schiff")
    T.eq(s.hint, "Benutze deinen Ruhestein: Theramore")
    local kinds = {}
    for _, l in ipairs(s.route.legs) do kinds[#kinds + 1] = l.kind end
    T.eq(table.concat(kinds, ","), "hearth,walk,fly,walk")
  end,
}
