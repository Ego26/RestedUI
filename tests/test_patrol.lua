-- Laufwege herumlaufender NPCs (Nutzerwunsch: Händler, Quest-NPCs): Pfeil folgt dem Weg, Karte zeigt ihn,
-- „in Sichtweite“, sobald das Spiel den NPC zeigt
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Patrol.lua", ns)
  return ns.Patrol, ns
end

local function line(closed)
  return { id = 5, instance = 1, closed = closed, points = {
    { wx = 0, wy = 0 }, { wx = 100, wy = 0 }, { wx = 200, wy = 0 }, { wx = 300, wy = 0 } } }
end

return {
  ["Nächster Punkt und Abstand zum Weg, nur in derselben Welt"] = function()
    local P = load()
    local i, d = P.Nearest(line(), { wx = 190, wy = 30, instance = 1 })
    T.eq(i, 3); T.near(d, math.sqrt(100 + 900))
    T.near(P.Dist(line(), { wx = 120, wy = 40, instance = 1 }), 40, nil, "Abstand zum Abschnitt, nicht zum Punkt")
    T.eq(P.Nearest(line(), { wx = 0, wy = 0, instance = 2 }), nil)
    T.eq(P.Dist(line(), { wx = 0, wy = 0, instance = 2 }), nil)
    T.eq(P.Dist(nil, { wx = 0, wy = 0, instance = 1 }), nil)
  end,

  ["Weiter am Weg: Runde läuft rum, offener Weg kehrt am Ende um"] = function()
    local P = load()
    local function nx(...) return table.concat({ P.Next(...) }, ",") end
    T.eq(nx(line(true), 4, 1), "1,1")
    T.eq(nx(line(true), 1, -1), "4,-1")
    T.eq(nx(line(false), 4, 1), "3,-1")
    T.eq(nx(line(false), 1, -1), "2,1")
    T.eq(nx(line(false), 2, 1), "3,1")
  end,

  ["Linien für die Karte: je Abschnitt, bei einer Runde zurück zum Anfang"] = function()
    local P = load()
    T.eq(#P.Segments(line(false)), 3)
    local s = P.Segments(line(true))
    T.eq(#s, 4)
    T.eq(s[4].ax, 300); T.eq(s[4].bx, 0); T.eq(s[4].inst, 1)
    T.eq(#P.Segments(nil), 0)
  end,

  ["NPC-Nummer aus der GUID"] = function()
    local P = load()
    T.eq(P.IdFromGUID("Creature-0-5250-1-27-11059-0000ABCDEF"), 11059)
    T.eq(P.IdFromGUID("Vehicle-0-5250-1-27-42-0000ABCDEF"), 42)
    T.eq(P.IdFromGUID("Player-5250-0ABC"), nil)
    T.eq(P.IdFromGUID(nil), nil)
  end,

  ["In Sichtweite: Ziel, Maus oder Namensplakette zeigt den NPC"] = function()
    local P = load()
    local guids = { nameplate3 = "Creature-0-1-1-1-11059-1", target = "Creature-0-1-1-1-99-1" }
    local guid = function(unit) return guids[unit] end
    T.eq(P.Sighted(11059, guid), true)
    T.eq(P.Sighted(99, guid), true)
    T.eq(P.Sighted(7, guid), false)
    T.eq(P.Sighted(nil, guid), false)
  end,

  ["Hinweis am Pfeil"] = function()
    local P = load()
    T.eq(P.Hint(true, false), "walks around")
    T.eq(P.Hint(true, true), "in sight")
    T.eq(P.Hint(false, true), "in sight")
    T.eq(P.Hint(false, false), nil)
  end,

  ["Laufwege des Schritts: je NPC einmal, nur Herumläufer"] = function()
    local P = load()
    local steps = { { index = 3, tasks = { { kind = "accept", questId = 1 }, { kind = "turnin", questId = 2 },
      { kind = "kill", questId = 3 } } }, { index = 4, tasks = { { kind = "talk", questId = 2 } } } }
    local npcOf = function(task) return ({ [1] = 10, [2] = 20, [3] = 30 })[task.questId] end
    local routeOf = function(id) return id ~= 10 and { id = id } or nil end
    local list = P.StepRoutes(steps, npcOf, routeOf)
    T.eq(#list, 1, "NPC 20 doppelt, 10 steht fest, Töten zählt nicht")
    T.eq(list[1].id, 20)
  end,
}
