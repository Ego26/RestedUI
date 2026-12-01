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
}
