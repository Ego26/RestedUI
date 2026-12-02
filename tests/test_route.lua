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

  ["Ersparnis unter 60 s: laufen"] = function()
    -- Ziel 1000 yd: laufen 143 s × 1,3 Umweg ≈ 186 s; fliegen 100/7 × 1,3 + 20 + 100 ≈ 139 s → 47 s gespart < 60
    local nearB = { id = 2, wx = 1000, wy = 0, instance = 0, known = true }
    local slow = function(a, b) if a == 1 and b == 2 then return 100 end end
    local r = load().Plan(player, { wx = 1000, wy = 0, instance = 0 }, { A, nearB }, slow, 7)
    T.eq(r.mode, "walk")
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

  ["am Flugmeister, aber Flug langsamer: laufen"] = function()
    local IF = { id = 6, wx = 10, wy = 0, instance = 0, known = true }
    local MH = { id = 7, wx = 1050, wy = 140, instance = 0, known = true }
    local fly = function(a, b) if a == 6 and b == 7 then return 400 end end
    local r = load().Plan(player, { wx = 1060, wy = 0, instance = 0 }, { IF, MH }, fly, 7)
    T.eq(r.mode, "walk")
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
    tram.sec = 400
    r = R.Plan(player, { wx = 3000, wy = 0, instance = 0 }, {}, flight, 7, nil, { tram })
    T.eq(r.mode, "walk")
  end,
}
