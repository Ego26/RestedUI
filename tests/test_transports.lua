local function load(list)
  local ns = {}
  T.loadAddonFile("RestedUI/Nav/Transports.lua", ns)
  if list then ns.Transports.LIST = list end
  return ns.Transports
end

-- worldOf: Karte 1 → Kontinent 0, Karte 2 → Kontinent 1, Karte 99 unbekannt
local function worldOf(map, x, y)
  if map == 99 then return nil end
  return { wx = x * 1000, wy = y * 1000, instance = map == 1 and 0 or 1 }
end

local LIST = {
  { kind = "ship", faction = "Alliance", sec = 240,
    a = { map = 1, x = 0.1, y = 0.2, name = "Menethil" }, b = { map = 2, x = 0.3, y = 0.4, name = "Theramore" } },
  { kind = "zeppelin", faction = "Horde", sec = 210,
    a = { map = 2, x = 0.5, y = 0.1, name = "Orgrimmar" }, b = { map = 1, x = 0.6, y = 0.5, name = "Undercity" } },
  { kind = "ship", sec = 240,
    a = { map = 2, x = 0.6, y = 0.3, name = "Ratchet" }, b = { map = 99, x = 0.2, y = 0.7, name = "Booty Bay" } },
}

return {
  ["Insel mit Portal in Weltkoordinaten"] = function()
    local TR = load()
    TR.ISLANDS = { { map = 2, poly = { { 0, 0 }, { 1, 0 }, { 1, 0.5 }, { 0, 0.5 } },
      portal = { kind = "portal", sec = 5, inside = { map = 2, x = 0.2, y = 0.3, name = "Darnassus" },
                 outside = { map = 2, x = 0.5, y = 0.9, name = "Rut'theran Village" } } } }
    local isl = TR.Islands(worldOf)
    T.eq(#isl, 1)
    T.eq(isl[1].instance, 1)
    T.eq(#isl[1].poly, 4); T.eq(isl[1].poly[2][1], 1000); T.eq(isl[1].poly[3][2], 500)
    T.eq(isl[1].portal.kind, "portal"); T.eq(isl[1].portal.sec, 5)
    T.eq(isl[1].portal.inside.wx, 200); T.eq(isl[1].portal.outside.name, "Rut'theran Village")
  end,

  ["Teldrassil: Darnassus innen, Rut'theran außen (mitgelieferte Tabelle)"] = function()
    local TR = load()
    local isl
    for _, i in ipairs(TR.ISLANDS) do if i.name == "Teldrassil" then isl = i end end
    T.truthy(isl, "Teldrassil fehlt")
    local G = {}
    T.loadAddonFile("RestedUI/Nav/Geo.lua", G)
    local function inside(x, y)
      local poly = {}
      for i, p in ipairs(isl.poly) do poly[i] = { p[1], p[2] } end
      return G.Geo.InPolygon(x, y, poly)
    end
    T.eq(inside(0.50, 0.40), true)                                  -- Dolanaar/Krone
    T.eq(inside(isl.portal.outside.x, isl.portal.outside.y), false)  -- Portal unten in Rut'theran
    T.eq(inside(0.584, 0.940), false)                               -- Flugmeister Rut'theran
    T.eq(inside(0.549, 0.9625), false)                              -- Anleger Schiff nach Auberdine
  end,

  ["beide Richtungen mit Namen und Weltkoordinaten"] = function()
    local e = load(LIST).Edges("Alliance", worldOf)
    T.eq(#e, 2)
    T.eq(e[1].kind, "ship"); T.eq(e[1].sec, 240)
    T.eq(e[1].from.name, "Menethil"); T.eq(e[1].to.name, "Theramore")
    T.eq(e[1].from.instance, 0); T.eq(e[1].to.instance, 1); T.near(e[1].from.wx, 100)
    T.eq(e[2].from.name, "Theramore"); T.eq(e[2].to.name, "Menethil")
  end,

  ["Fraktionsfilter"] = function()
    local T2 = load(LIST)
    for _, e in ipairs(T2.Edges("Horde", worldOf)) do T.truthy(e.kind == "zeppelin", "Horde sieht kein Allianz-Schiff") end
    T.eq(#T2.Edges("Horde", worldOf), 2)
  end,

  ["unauflösbare Anlegestelle fällt weg"] = function()
    local e = load(LIST).Edges("Alliance", worldOf)
    for _, x in ipairs(e) do T.truthy(x.from.name ~= "Ratchet", "Booty Bay unbekannt") end
  end,

  ["mitgelieferte Tabelle ist vollständig beschriftet"] = function()
    for _, t in ipairs(load().LIST) do
      T.truthy(t.kind == "ship" or t.kind == "zeppelin" or t.kind == "tram", "Art")
      T.truthy(t.a.name and t.b.name and (t.a.map or t.a.world) and (t.b.map or t.b.world) and t.sec > 0, "Daten")
    end
    T.truthy(#load().LIST >= 8, "alle Verbindungen")
  end,

  ["Anlegestellen auch in Weltkoordinaten; Sturmwind-Hafen ↔ Auberdine vorhanden"] = function()
    local TR = load()
    local found = false
    for _, t in ipairs(TR.LIST) do
      if (t.a.name == "Stormwind Harbor" and t.b.name == "Auberdine") then found = true end
    end
    T.truthy(found, "Forever-Schiff Sturmwind–Auberdine")
    TR.LIST = { { kind = "ship", sec = 200, a = { world = { wx = 1, wy = 2, instance = 0 }, name = "A" },
                  b = { map = 2, x = 0.1, y = 0.1, name = "B" } } }
    local e = TR.Edges("Alliance", worldOf)
    T.eq(#e, 2)
    T.eq(e[1].from.wx, 1); T.eq(e[1].from.instance, 0); T.eq(e[1].from.name, "A")
  end,

  ["Tram-Stationen kennen ihre Stadtkarte (Richtung nach „.zone“)"] = function()
    local TR = load()
    local maps = {}
    for _, e in ipairs(TR.Edges("Alliance", function(map, x, y) return { wx = x, wy = y, instance = 0 } end)) do
      if e.kind == "tram" then maps[e.to.name] = e.to.map end
    end
    T.eq(maps.Stormwind, 1453); T.eq(maps.Ironforge, 1455)
  end,

  ["Tram: Ausgänge in der Tiefenbahn bei Sturmwind und Eisenschmiede (Spiel-Messung)"] = function()
    local TR = load()
    for _, e in ipairs(TR.Edges("Alliance", function(map, x, y) return { wx = x, wy = y, instance = 0 } end)) do
      if e.kind == "tram" and e.to.name == "Stormwind" then
        T.near(e.to.inside.wx, 2490.6); T.near(e.to.inside.wy, 36.4); T.eq(e.to.inside.instance, 369)
      end
    end
    for _, e in ipairs(TR.Edges("Alliance", function(map, x, y) return { wx = x, wy = y, instance = 0 } end)) do
      if e.kind == "tram" and e.to.name == "Ironforge" then
        T.near(e.to.inside.wx, 10.4); T.near(e.to.inside.wy, 37.2); T.eq(e.to.inside.instance, 369)
        return
      end
    end
    error("keine Tram nach Ironforge")
  end,
}
