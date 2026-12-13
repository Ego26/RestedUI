local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Route.lua", ns)
  return ns.Route
end

-- Geschwindigkeit 7 yd/s (Laufen). Knoten A nahe Start, B nahe Ziel, U unbekannt.
local A = { id = 1, wx = 100, wy = 0, instance = 0, known = true, name = "A" }
local B = { id = 2, wx = 9900, wy = 0, instance = 0, known = true, name = "B" }
local function flight(a, b)
  if (a == 1 and b == 2) or (a == 2 and b == 1) then return 60 end
end
local player = { wx = 0, wy = 0, instance = 0 }

-- Insel 0..1000 × 0..800 (Krone), Portal innen bei Darnassus, außen unten in Rut'theran
local function island()
  return { instance = 1, poly = { { 0, 0 }, { 1000, 0 }, { 1000, 800 }, { 0, 800 } },
    portal = { kind = "portal", sec = 5, inside = { wx = 120, wy = 400, instance = 1, name = "Darnassus" },
               outside = { wx = 480, wy = 880, instance = 1, name = "Rut'theran Village" } } }
end
local function legKinds(r)
  local k = {}
  for i, l in ipairs(r.legs) do k[i] = l.kind end
  return table.concat(k, ",")
end

return {
  ["kurze Strecke: laufen"] = function()
    local r = load().Plan(player, { wx = 300, wy = 0, instance = 0 }, { A, B }, flight, 7)
    T.eq(r.mode, "walk")
    T.eq(#r.legs, 1)
    T.eq(r.legs[1].kind, "walk")
  end,

  ["lange Strecke mit bekannten Knoten: fliegen in drei Abschnitten"] = function()
    local r = load().Plan(player, { wx = 10000, wy = 0, instance = 0 }, { A, B }, flight, 7)
    T.eq(r.mode, "fly")
    T.eq(#r.legs, 3)
    T.eq(r.legs[1].kind, "walk"); T.eq(r.legs[1].node.id, 1)
    T.eq(r.legs[2].kind, "fly"); T.eq(r.legs[2].from.id, 1); T.eq(r.legs[2].to.id, 2); T.eq(r.legs[2].sec, 60)
    T.eq(r.legs[3].kind, "walk")
    T.truthy(r.total < r.direct, "schneller als laufen")
  end,

  -- Nutzer (08.12.): „Ersparnis ist Ersparnis“ – Fliegen, sobald es schneller ist. Wer erst ab einer Mindest-
  -- ersparnis fliegen will, stellt sie ein („Fliegen ab einer Ersparnis von“)
  ["kleine Ersparnis: fliegen; mit eingestellter Mindestersparnis: laufen"] = function()
    -- Ziel 1000 yd: laufen 143 s × 1,3 Umweg ≈ 186 s; fliegen 100/7 × 1,3 + 20 + 100 ≈ 139 s → 47 s gespart
    local nearB = { id = 2, wx = 1000, wy = 0, instance = 0, known = true }
    local slow = function(a, b) if a == 1 and b == 2 then return 100 end end
    local r = load().Plan(player, { wx = 1000, wy = 0, instance = 0 }, { A, nearB }, slow, 7)
    T.eq(r.mode, "fly")
    r = load().Plan(player, { wx = 1000, wy = 0, instance = 0 }, { A, nearB }, slow, 7, { minSaveSec = 60 })
    T.eq(r.mode, "walk", "Regler auf 60 s")
  end,

  ["am Flugmeister: fliegen, sobald es schneller ist (Eisenschmiede → Menethil)"] = function()
    -- Spieltest: am Greifenmeister stehend, Ziel 1060 yd Luftlinie (2:31), Flug 128 s.
    -- Der echte Fußweg ist viel länger als die Luftlinie; fliegen spart hier keinen Umweg zum Flugmeister.
    local IF = { id = 6, wx = 10, wy = 0, instance = 0, known = true, name = "Ironforge" }
    local MH = { id = 7, wx = 1050, wy = 140, instance = 0, known = true, name = "Menethil Harbor" }
    local fly = function(a, b) if a == 6 and b == 7 then return 128 end end
    local r = load().Plan(player, { wx = 1060, wy = 0, instance = 0 }, { IF, MH }, fly, 7)
    T.eq(r.mode, "fly")
    T.eq(r.legs[2].from.id, 6); T.eq(r.legs[2].to.id, 7)
  end,

  -- Spieltest Gadgetzan: am noch unbekannten Flugmeister stehend zeigte der Pfeil den Fußweg nach Theramore.
  -- Lernen = ansprechen, im selben Gespräch kann man losfliegen → zählt als Abflugort.
  ["am unbekannten Flugmeister: lernen und fliegen"] = function()
    local GZ = { id = 40, wx = 10, wy = 0, instance = 1, known = false, name = "Gadgetzan" }
    local TM = { id = 32, wx = 3600, wy = 0, instance = 1, known = true, name = "Theramore" }
    local fly = function(a, b) if a == 40 and b == 32 then return 150 end end
    local r = load().Plan({ wx = 0, wy = 0, instance = 1 }, { wx = 3650, wy = 0, instance = 1 }, { GZ, TM }, fly, 7)
    T.eq(r.mode, "fly")
    T.eq(r.legs[2].from.id, 40); T.eq(r.legs[2].to.id, 32)
    T.eq(r.learn and r.learn.id, 40, "Hinweis: Flugpunkt dabei lernen")
  end,

  ["unbekannter Flugmeister weiter weg: kein Abflugort"] = function()
    local GZ = { id = 40, wx = 300, wy = 0, instance = 1, known = false }
    local TM = { id = 32, wx = 3600, wy = 0, instance = 1, known = true }
    local fly = function(a, b) if a == 40 and b == 32 then return 150 end end
    local r = load().Plan({ wx = 0, wy = 0, instance = 1 }, { wx = 3650, wy = 0, instance = 1 }, { GZ, TM }, fly, 7)
    T.eq(r.mode, "walk")
  end,

  -- Spieltest 08.12. (Allianz, Booty Bay → Hemet Nesingwary, Schlingendorntal II Schritt 77): am Flugmeister
  -- zeigte die Karte den Flug nach Späherkuppe, ein paar Schritte weiter den Fußweg (die 25-%-Schwelle griff nur
  -- abseits des Flugmeisters). Nutzer: „Hier rauflaufen dauert ewig, weil man nicht einfach geradeaus laufen kann
  -- wegen Mobs“ – überall in Booty Bay fliegen. Echte Daten (RestedXP-Flugzeiten, Questie 35,7/10,8)
  ["Booty Bay → Nesingwary: überall in Booty Bay fliegen, nicht hin und her"] = function()
    local BB = { id = 19, wx = 464.15, wy = -14473.05, instance = 0, known = true, name = "Booty Bay" }
    local SH = { id = 4, wx = 1036.68, wy = -10628.89, instance = 0, known = true, name = "Sentinel Hill" }
    local DS = { id = 12, wx = -1261.65, wy = -10515.46, instance = 0, known = true, name = "Darkshire" }
    local times = { [19] = { [4] = 181, [12] = 175 } }
    local fly = function(a, b) return times[a] and times[a][b] end
    local nes = { wx = 2220.83 - 6381.25 * 0.357, wy = -11168.75 - 4254.17 * 0.108, instance = 0 }
    for _, off in ipairs({ 0, 20, 39, 60, 150 }) do
      local p = { wx = BB.wx, wy = BB.wy + off, instance = 0 }
      local r = load().Plan(p, nes, { BB, SH, DS }, fly, 7)
      T.eq(r.mode, "fly", off .. " yd vom Flugmeister")
      T.eq(r.legs[2].to.id, 4, "nach Späherkuppe")
    end
  end,

  ["am Flugmeister, aber Flug langsamer: laufen"] = function()
    local IF = { id = 6, wx = 10, wy = 0, instance = 0, known = true }
    local MH = { id = 7, wx = 1050, wy = 140, instance = 0, known = true }
    local fly = function(a, b) if a == 6 and b == 7 then return 400 end end
    local r = load().Plan(player, { wx = 1060, wy = 0, instance = 0 }, { IF, MH }, fly, 7)
    T.eq(r.mode, "walk")
  end,

  ["von der Insel herunter: Laufen, Portal, Laufen statt Luftlinie"] = function()
    -- Spieltest Darnassus: Pfeil zeigte die Luftlinie zum Flugmeister in Rut'theran, man muss aber das Portal nehmen
    local isl = island()
    local r = load().Plan({ wx = 100, wy = 100, instance = 1 }, { wx = 500, wy = 900, instance = 1 }, {}, flight, 7,
      nil, nil, { isl })
    T.eq(r.mode, "transport")
    T.eq(legKinds(r), "walk,portal,walk")
    T.eq(r.legs[1].to.name, "Darnassus"); T.eq(r.legs[2].name, "Rut'theran Village")
    T.eq(r.legs[3].to.wx, 500)
  end,

  ["auf die Insel hinauf: ebenfalls über das Portal"] = function()
    local r = load().Plan({ wx = 500, wy = 900, instance = 1 }, { wx = 100, wy = 100, instance = 1 }, {}, flight, 7,
      nil, nil, { island() })
    T.eq(legKinds(r), "walk,portal,walk")
    T.eq(r.legs[2].name, "Darnassus")
  end,

  ["auf der Insel bleiben: wie bisher"] = function()
    local r = load().Plan({ wx = 100, wy = 100, instance = 1 }, { wx = 300, wy = 300, instance = 1 }, {}, flight, 7,
      nil, nil, { island() })
    T.eq(r.mode, "walk"); T.eq(#r.legs, 1)
  end,

  ["von der Insel zum Flugmeister unten und weiterfliegen"] = function()
    local R = { id = 11, wx = 520, wy = 950, instance = 1, known = true, name = "Rut'theran Village" }
    local F = { id = 12, wx = 9000, wy = 900, instance = 1, known = true, name = "Far" }
    local fly = function(a, b) if a == 11 and b == 12 then return 120 end end
    local r = load().Plan({ wx = 100, wy = 100, instance = 1 }, { wx = 9100, wy = 900, instance = 1 }, { R, F }, fly, 7,
      nil, nil, { island() })
    T.eq(r.mode, "fly")
    T.eq(legKinds(r), "walk,portal,walk,fly,walk")
    T.eq(r.legs[3].node.id, 11)
  end,

  ["von der Insel auf einen anderen Kontinent: Portal, Flug zum Hafen, Schiff"] = function()
    -- Spieltest: in Darnassus zeigte der Pfeil „Nimm das Schiff …“ mit Luftlinie übers Meer nach Auberdine
    local R = { id = 11, wx = 520, wy = 950, instance = 1, known = true, name = "Rut'theran Village" }
    local Au = { id = 12, wx = 2500, wy = 2000, instance = 1, known = true, name = "Auberdine" }
    local fly = function(a, b) if a == 11 and b == 12 then return 90 end end
    local ship = { kind = "ship", sec = 240, from = { wx = 2450, wy = 2050, instance = 1, name = "Auberdine" },
                   to = { wx = 100, wy = 0, instance = 0, name = "Stormwind Harbor" } }
    local r = load().Plan({ wx = 100, wy = 100, instance = 1 }, { wx = 300, wy = 0, instance = 0 }, { R, Au }, fly, 7,
      nil, { ship }, { island() })
    T.eq(r.mode, "transport")
    T.eq(legKinds(r), "walk,portal,walk,fly,walk,ship,walk")
  end,

  ["fehlende Flugzeit: laufen"] = function()
    local r = load().Plan(player, { wx = 10000, wy = 0, instance = 0 }, { A, B }, function() return nil end, 7)
    T.eq(r.mode, "walk")
  end,

  ["unbekannter Knoten nahe der Strecke: lernen"] = function()
    local U = { id = 3, wx = 150, wy = 50, instance = 0, known = false, name = "U" }
    local r = load().Plan(player, { wx = 300, wy = 0, instance = 0 }, { U }, flight, 7)
    T.eq(r.mode, "walk")
    T.eq(r.learn and r.learn.id, 3)
  end,

  ["unbekannter Knoten weit weg: kein Lernen"] = function()
    local U = { id = 3, wx = 150, wy = 900, instance = 0, known = false }
    local r = load().Plan(player, { wx = 300, wy = 0, instance = 0 }, { U }, flight, 7)
    T.eq(r.learn, nil)
  end,

  ["anderer Kontinent oder keine Geschwindigkeit: einfach laufen"] = function()
    local R = load()
    local r = R.Plan(player, { wx = 10000, wy = 0, instance = 1 }, { A, B }, flight, 7)
    T.eq(r.mode, "walk"); T.eq(#r.legs, 1)
    r = R.Plan(player, { wx = 10000, wy = 0, instance = 0 }, { A, B }, flight, 0)
    T.eq(r.mode, "walk")
  end,

  ["anderer Kontinent mit Schiff: Laufen, Schiff, Laufen"] = function()
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    local r = load().Plan(player, { wx = 5000, wy = 0, instance = 1 }, {}, flight, 7, nil, { ship })
    T.eq(r.mode, "transport")
    T.eq(#r.legs, 3)
    T.eq(r.legs[1].kind, "walk"); T.eq(r.legs[1].to.name, "Menethil")
    T.eq(r.legs[2].kind, "ship"); T.eq(r.legs[2].name, "Theramore"); T.eq(r.legs[2].sec, 240)
    T.eq(r.legs[3].kind, "walk"); T.eq(r.legs[3].to.wx, 5000)
    T.near(r.total, 100 / 7 + 240 + 1000 / 7)
  end,

  ["anderer Kontinent ohne passende Verbindung: wie bisher"] = function()
    local r = load().Plan(player, { wx = 5000, wy = 0, instance = 1 }, {}, flight, 7, nil, {})
    T.eq(r.mode, "walk"); T.eq(#r.legs, 1)
  end,

  ["Schiff und danach Flug auf dem Zielkontinent"] = function()
    local ship = { kind = "ship", sec = 240, from = { wx = 100, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    local C = { id = 5, wx = 4100, wy = 0, instance = 1, known = true, name = "Theramore FM" }
    local D = { id = 6, wx = 39900, wy = 0, instance = 1, known = true, name = "Far" }
    local fly = function(a, b) if a == 5 and b == 6 then return 100 end end
    local r = load().Plan(player, { wx = 40000, wy = 0, instance = 1 }, { C, D }, fly, 7, nil, { ship })
    T.eq(r.mode, "transport")
    local kinds = {}
    for i, l in ipairs(r.legs) do kinds[i] = l.kind end
    T.eq(table.concat(kinds, ","), "walk,ship,walk,fly,walk")
  end,

  ["Tram auf demselben Kontinent nur, wenn schneller"] = function()
    local R = load()
    local tram = { kind = "tram", sec = 90, from = { wx = 100, wy = 0, instance = 0, name = "SW" },
                   to = { wx = 2900, wy = 0, instance = 0, name = "IF" } }
    local r = R.Plan(player, { wx = 3000, wy = 0, instance = 0 }, {}, flight, 7, nil, { tram })
    T.eq(r.mode, "transport")
    tram.sec = 600 -- langsamer als zu Fu� (3000 yd � 1,3 / 7 � 557 s)
    r = R.Plan(player, { wx = 3000, wy = 0, instance = 0 }, {}, flight, 7, nil, { tram })
    T.eq(r.mode, "walk")
  end,
  -- Ruhestein (wie Zygor): Spieltest Gadgetzan → Theramore, der Guide sah „Ruhestein nach Theramore“ vor
  ["Ruhestein: Guide sieht ihn vor, Heimatort unbekannt → Ruhestein"] = function()
    local R = load()
    local walk = R.Plan(player, { wx = 3650, wy = 0, instance = 0 }, {}, flight, 7)
    local r = R.Hearth(walk, player, { wx = 3650, wy = 0, instance = 0 }, { ready = true, guide = true, name = "Theramore" }, 7)
    T.eq(r.mode, "hearth")
    T.eq(#r.legs, 1); T.eq(r.legs[1].kind, "hearth"); T.eq(r.legs[1].name, "Theramore")
  end,

  ["Ruhestein: Heimatort bekannt → danach zu Fuß zum Ziel"] = function()
    local R = load()
    local target = { wx = 3650, wy = 0, instance = 0 }
    local home = { wx = 3600, wy = 0, instance = 0 }
    local r = R.Hearth(R.Plan(player, target, {}, flight, 7), player, target,
      { ready = true, guide = true, name = "Theramore", point = home }, 7)
    T.eq(legKinds(r), "hearth,walk")
    T.eq(r.legs[1].to, home); T.eq(r.legs[2].from, home); T.eq(r.legs[2].to, target)
    T.truthy(r.total < 60, "Ruhestein + 50 yd")
  end,

  -- Spieltest: „Nehmt das Boot nach Booty Bay“, Ruhestein steht in Booty Bay → der Ruhestein IST die Reise
  -- (trip): auch wenn das Ziel (Anleger) nah ist oder der Heimatort woanders liegt als der Anleger
  ["Ruhestein statt Boot zum Heimatort (trip): immer Ruhestein, nur ein Abschnitt"] = function()
    local R = load()
    local dock = { wx = 300, wy = 0, instance = 0 }
    local walk = R.Plan(player, dock, {}, flight, 7)
    local home = { wx = -9000, wy = 0, instance = 1 }
    local r = R.Hearth(walk, player, dock, { ready = true, trip = true, name = "Booty Bay", point = home }, 7)
    T.eq(r.mode, "hearth"); T.eq(legKinds(r), "hearth"); T.eq(r.legs[1].to, home); T.eq(r.legs[1].name, "Booty Bay")
    T.eq(r.alt, walk, "der Weg zum Boot bleibt als Linie (wer den Ruhestein nicht nutzen will)")
    T.eq(R.Hearth(walk, player, dock, { ready = false, trip = true, name = "Booty Bay" }, 7), walk, "abklingend: Boot")
  end,

  -- Spieltest: „Nehmt das Boot nach Booty Bay“ – die Linie endete am Anleger, keine Überfahrt übers Meer (OpenMap
  -- zeigt sie gepunktet) → Überfahrt als letzter Abschnitt, wenn am Ziel ein passender Anleger liegt
  -- wie RestedXPs Auto-Flug: Name des Flugpunkts enthält das Ziel aus dem Guide (groß geschrieben)
  ["FlyNode: Flugpunkt aus dem Ziel des Flug-Schritts"] = function()
    local R = load()
    local nodes = {
      { id = 1, name = "Booty Bay, Stranglethorn", known = true },
      { id = 2, name = "Sentinel Hill, Westfall", known = true },
      { id = 3, name = "Sentinel Hill, Westfall", known = false },
      { id = 4 },
    }
    T.eq(R.FlyNode("WESTFALL", nodes).id, 2)
    T.eq(R.FlyNode("SENTINEL HILL", nodes).id, 2)
    T.eq(R.FlyNode("RATCHET", nodes), nil)
    T.eq(R.FlyNode(nil, nodes), nil)
    T.eq(R.FlyNode("WESTFALL", { nodes[3] }).id, 3, "unbekannter Punkt, wenn es nur den gibt")
    -- deutscher Name von der Flugkarte, der Guide schreibt englisch („.fly Darkshire“)
    local de = { { id = 12, name = "Dunkelhain, Dämmerwald", enName = "Darkshire, Duskwood", known = true } }
    T.eq(R.FlyNode("DARKSHIRE", de).id, 12)
  end,
  ["Crossing: Boot-Schritt bekommt die Überfahrt als letzten Abschnitt"] = function()
    local R = load()
    local dock = { wx = 3000, wy = 0, instance = 1 }
    local walk = R.Plan(player, dock, {}, flight, 7)
    local ratchet = { wx = 3040, wy = 0, instance = 1, name = "Ratchet" }
    local bb = { wx = -500, wy = 0, instance = 0, name = "Booty Bay" }
    local other = { wx = 3020, wy = 0, instance = 1, name = "Ratchet" }
    local edges = { { kind = "ship", sec = 240, from = ratchet, to = bb },
                    { kind = "zeppelin", sec = 210, from = other, to = { wx = 0, wy = 0, instance = 0, name = "Undercity" } },
                    { kind = "ship", sec = 240, from = bb, to = ratchet } }
    local r = R.Crossing(walk, dock, edges, "Booty Bay", "ship")
    T.eq(legKinds(r), legKinds(walk) .. ",ship"); T.eq(r.legs[#r.legs].to, bb); T.eq(r.legs[#r.legs].from, ratchet)
    T.eq(r.total, walk.total + 240)
    T.eq(#walk.legs + 1, #r.legs, "Original bleibt unverändert")
    T.eq(legKinds(R.Crossing(walk, dock, edges, "Beutebucht", "ship")), legKinds(walk) .. ",ship",
      "Name passt nicht (übersetzt): einziger Schiffsanleger am Ziel")
    T.eq(R.Crossing(walk, { wx = 9000, wy = 0, instance = 1 }, edges, "Booty Bay", "ship"), walk,
      "kein Anleger am Ziel: unverändert")
    T.eq(R.Crossing(walk, dock, edges, nil, "ship"), walk)
  end,

  ["Ruhestein: nicht bereit → Route bleibt"] = function()
    local R = load()
    local walk = R.Plan(player, { wx = 3650, wy = 0, instance = 0 }, {}, flight, 7)
    T.eq(R.Hearth(walk, player, { wx = 3650, wy = 0, instance = 0 }, { ready = false, guide = true }, 7), walk)
  end,

  ["Ruhestein: Ziel nah (unter 2 min) → laufen, auch wenn der Guide ihn vorsieht"] = function()
    local R = load()
    local walk = R.Plan(player, { wx = 300, wy = 0, instance = 0 }, {}, flight, 7)
    T.eq(R.Hearth(walk, player, { wx = 300, wy = 0, instance = 0 }, { ready = true, guide = true }, 7).mode, "walk")
  end,

  ["Ruhestein: Heimatort weit vom Ziel → Guide-Schritt gilt später, Route bleibt"] = function()
    local R = load()
    local target = { wx = 3650, wy = 0, instance = 0 }
    local walk = R.Plan(player, target, {}, flight, 7)
    local r = R.Hearth(walk, player, target, { ready = true, guide = true, point = { wx = -9000, wy = 0, instance = 0 } }, 7)
    T.eq(r, walk)
  end,

  ["Ruhestein ohne Guide-Schritt: nur mit bekanntem Heimatort, deutlich schneller und nicht reserviert"] = function()
    local R = load()
    local target = { wx = 3650, wy = 0, instance = 0 }
    local home = { wx = 3600, wy = 0, instance = 0 }
    local walk = R.Plan(player, target, {}, flight, 7)
    T.eq(R.Hearth(walk, player, target, { ready = true, point = home }, 7).mode, "hearth")
    T.eq(R.Hearth(walk, player, target, { ready = true }, 7), walk, "ohne Heimatort kein Ruhestein")
    T.eq(R.Hearth(walk, player, target, { ready = true, point = home, reserved = true }, 7), walk,
      "Guide braucht den Ruhestein gleich selbst")
  end,

  ["Ruhestein auf den anderen Kontinent"] = function()
    local R = load()
    local target = { wx = 50, wy = 0, instance = 1 }
    local far = R.Plan(player, target, {}, flight, 7)
    local r = R.Hearth(far, player, target, { ready = true, point = { wx = 0, wy = 0, instance = 1 } }, 7)
    T.eq(r.mode, "hearth")
  end,

  -- Teil A „Der ganze Weg“: beliebig viele Umstiege (vorher höchstens ein Verkehrsmittel → „anderer Kontinent“)
  ["Eisenschmiede → Darnassus: Schiff, Schiff, Portal"] = function()
    local menethil = { wx = 100, wy = 0, instance = 0, name = "Menethil Harbor" }
    local auberdineA = { wx = 2450, wy = 2050, instance = 1, name = "Auberdine" }
    local auberdineB = { wx = 2400, wy = 2000, instance = 1, name = "Auberdine" }
    local ruttheran = { wx = 500, wy = 900, instance = 1, name = "Rut'theran Village" }
    local edges = {
      { kind = "ship", sec = 240, from = menethil, to = auberdineA },
      { kind = "ship", sec = 150, from = auberdineB, to = ruttheran },
    }
    local r = load().Plan(player, { wx = 120, wy = 400, instance = 1 }, {}, flight, 7, nil, edges, { island() })
    T.eq(r.mode, "transport")
    T.eq(legKinds(r), "walk,ship,walk,ship,walk,portal,walk")
  end,

  ["Flug, Schiff, Flug"] = function()
    local fmA = { id = 1, wx = 200, wy = 0, instance = 0, known = true, name = "A" }
    local fmHafen = { id = 2, wx = 9000, wy = 0, instance = 0, known = true, name = "Hafen" }
    local fmC = { id = 5, wx = 4100, wy = 0, instance = 1, known = true, name = "C" }
    local fmD = { id = 6, wx = 39900, wy = 0, instance = 1, known = true, name = "D" }
    local fly = function(a, b)
      if a == 1 and b == 2 then return 100 end
      if a == 5 and b == 6 then return 100 end
    end
    local ship = { kind = "ship", sec = 240, from = { wx = 9050, wy = 0, instance = 0, name = "Hafen" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Drüben" } }
    local r = load().Plan(player, { wx = 40000, wy = 0, instance = 1 }, { fmA, fmHafen, fmC, fmD }, fly, 7, nil, { ship })
    T.eq(legKinds(r), "walk,fly,walk,ship,walk,fly,walk")
    T.eq(r.legs[1].node.id, 1)
    T.eq(r.legs[5].node.id, 5)
  end,

  ["Horde: kein Allianz-Schiff (Edges kommen schon gefiltert) → nichts gefunden, anderer Kontinent"] = function()
    local r = load().Plan(player, { wx = 5000, wy = 0, instance = 1 }, {}, flight, 7, nil, {})
    T.eq(r.mode, "walk"); T.eq(#r.legs, 1)
  end,

  ["Ruhestein nach Menethil, dann Schiff zum Ziel"] = function()
    local R = load()
    local ship = { kind = "ship", sec = 240, from = { wx = 50, wy = 0, instance = 0, name = "Menethil" },
                   to = { wx = 4000, wy = 0, instance = 1, name = "Theramore" } }
    local target = { wx = 4300, wy = 0, instance = 1 }
    local start = { wx = 90000, wy = 0, instance = 0 }
    local base = R.Plan(start, target, {}, flight, 7, nil, {})        -- ohne Schiff von hier: nichts
    local h = { ready = true, guide = true, name = "Menethil", point = { wx = 0, wy = 0, instance = 0 } }
    local planFrom = function(p) return R.Plan(p, target, {}, flight, 7, nil, { ship }) end
    local r = R.Hearth(base, start, target, h, 7, nil, planFrom)
    T.eq(r.mode, "hearth")
    T.eq(legKinds(r), "hearth,walk,ship,walk")
  end,

  ["Ruhestein auf den falschen Kontinent ohne Weiterweg: Route bleibt"] = function()
    local R = load()
    local target = { wx = 4300, wy = 0, instance = 1 }
    local start = { wx = 90000, wy = 0, instance = 0 }
    local base = R.Plan(start, target, {}, flight, 7, nil, {})
    local h = { ready = true, name = "Menethil", point = { wx = 0, wy = 0, instance = 0 } }
    local planFrom = function(p) return R.Plan(p, target, {}, flight, 7, nil, {}) end
    T.eq(R.Hearth(base, start, target, h, 7, nil, planFrom), base)
  end,

  ["Netz mit 60 Flugmeistern plant ohne Fehler"] = function()
    local nodes = {}
    for i = 1, 60 do nodes[i] = { id = i, wx = i * 500, wy = (i % 7) * 300, instance = 0, known = true, name = "N" .. i } end
    local fly = function(a, b) return math.abs(a - b) * 20 end
    local r = load().Plan(player, { wx = 30000, wy = 0, instance = 0 }, nodes, fly, 7)
    T.eq(r.mode, "fly")
    T.truthy(r.total > 0)
  end,

  -- Spieltest Aerie Peak: „Flieg nach Menethil“, obwohl man am Flugmeister einfach das Endziel wählt und das Spiel
  -- die Zwischenstopps selbst fliegt. RestedXPs Direktzeit (531 s) ist länger als die zwei Teilstrecken (176 + 309)
  ["Zwei Flüge hintereinander: ein Flug zum Endziel, mit dessen Flugzeit"] = function()
    local AP = { id = 43, wx = 0, wy = 0, instance = 0, known = true, name = "Aerie Peak" }
    local MH = { id = 7, wx = 4000, wy = 3000, instance = 0, known = true, name = "Menethil Harbor" }
    local DS = { id = 12, wx = 10000, wy = 0, instance = 0, known = true, name = "Darkshire" }
    local times = { ["43:7"] = 176, ["7:12"] = 309, ["43:12"] = 531 }
    local fly = function(a, b) return times[a .. ":" .. b] or times[b .. ":" .. a] end
    local r = load().Plan({ wx = 5, wy = 0, instance = 0 }, { wx = 10050, wy = 0, instance = 0 }, { AP, MH, DS }, fly, 7)
    T.eq(legKinds(r), "walk,fly,walk")
    T.eq(r.legs[2].from.name, "Aerie Peak"); T.eq(r.legs[2].to.name, "Darkshire")
    T.eq(r.legs[2].sec, 531)
  end,

  -- RestedXP kennt nicht jede Strecke (Aerie Peak → Seenhain fehlt): dann über einen Zwischenstopp, aber als ein Flug
  ["Endziel ohne bekannte Direktzeit: ein Flug, Zeit der Teilstrecken ohne zweites Landen"] = function()
    local AP = { id = 43, wx = 0, wy = 0, instance = 0, known = true, name = "Aerie Peak" }
    local MH = { id = 7, wx = 4000, wy = 3000, instance = 0, known = true, name = "Menethil Harbor" }
    local LS = { id = 5, wx = 10000, wy = 0, instance = 0, known = true, name = "Lakeshire" }
    local times = { ["43:7"] = 176, ["7:5"] = 441 }
    local fly = function(a, b) return times[a .. ":" .. b] or times[b .. ":" .. a] end
    local r = load().Plan({ wx = 5, wy = 0, instance = 0 }, { wx = 10050, wy = 0, instance = 0 }, { AP, MH, LS }, fly, 7)
    T.eq(legKinds(r), "walk,fly,walk")
    T.eq(r.legs[2].from.name, "Aerie Peak"); T.eq(r.legs[2].to.name, "Lakeshire")
    T.eq(r.legs[2].sec, 617)
  end,
  -- Spieltest „Reist zu den Sümpfen des Elends“: der Guide legt einen Punkt im Osten des Dämmerwalds vor das Ziel
  -- (der Weg über den Gebirgspass); RestedUI lief per Luftlinie von Seenhain aus über die Berge
  ["Via: Zwischenpunkt des Guides, solange er noch vor einem liegt und kein großer Umweg ist"] = function()
    local R = load()
    local T0 = { wx = 10000, wy = 0, instance = 0 }
    local W = { wx = 9500, wy = -1000, instance = 0 }
    T.eq(R.Via({ wx = 0, wy = 0, instance = 0 }, T0, { W }), W, "weit weg: über den Zwischenpunkt")
    T.eq(R.Via({ wx = 9800, wy = 200, instance = 0 }, T0, { W }), nil, "schon näher am Ziel als der Punkt")
    T.eq(R.Via({ wx = 9520, wy = -1010, instance = 0 }, T0, { W }), nil, "am Punkt angekommen")
    T.eq(R.Via({ wx = 0, wy = 0, instance = 0 }, { wx = 1000, wy = 0, instance = 0 },
      { { wx = 1000, wy = 600, instance = 0 } }), nil, "großer Umweg")
    local past, ahead = { wx = 2000, wy = 0, instance = 0 }, { wx = 8000, wy = 500, instance = 0 }
    T.eq(R.Via({ wx = 5000, wy = 0, instance = 0 }, T0, { past, ahead }), ahead, "erster, der noch vor einem liegt")
    T.eq(R.Via({ wx = 0, wy = 0, instance = 0 }, T0, { { wx = 9500, wy = -1000, instance = 1 } }), nil,
      "anderer Kontinent")
    T.eq(R.Via({ wx = 0, wy = 0, instance = 0 }, T0, nil), nil)
  end,
  -- mehrere Punkte hintereinander (Osten des Dämmerwalds, dann der Pass): der Weg führt durch alle, die noch vor
  -- einem liegen, in Guide-Reihenfolge
  ["Via: Weg durch alle Punkte, die noch vor einem liegen"] = function()
    local R = load()
    local T0 = { wx = 10000, wy = 0, instance = 0 }
    local P1, P2 = { wx = 8000, wy = 800, instance = 0 }, { wx = 9500, wy = 300, instance = 0 }
    local first, path = R.Via({ wx = 0, wy = 0, instance = 0 }, T0, { P1, P2 })
    T.eq(first, P1); T.eq(#path, 2); T.eq(path[2], P2)
    local r = R.Through({ legs = { { kind = "walk", from = {}, to = P1 } }, total = 0 }, path, T0, 7)
    T.eq(legKinds(r), "walk,walk,walk")
    T.eq(r.legs[2].from, P1); T.eq(r.legs[2].to, P2); T.eq(r.legs[3].to, T0)
    first, path = R.Via({ wx = 8100, wy = 700, instance = 0 }, T0, { P1, P2 })
    T.eq(first, P2, "P1 schon erreicht"); T.eq(#path, 1)
  end,
}
