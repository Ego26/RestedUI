local ADDON, ns = ...

-- Schiffe, Zeppeline und Tram (eigene Tabelle, keine Fremddaten).
-- ACHTUNG: Anlegestellen aus Classic-Erfahrungswerten (Zonenkoordinaten 0–1, Karten-IDs des
-- modernen Clients) – im Spiel prüfen (docs/testing/part5-ingame-checklist.md) und hier korrigieren.
-- Eine Anlegestelle hat entweder map/x/y (Zone) oder world = {wx, wy, instance} (Welt, HBD-Reihenfolge).
-- sec = Fahrt inkl. durchschnittlicher Wartezeit.
local TR = {}
ns.Transports = TR

local WETLANDS, DUSTWALLOW, DARKSHORE, TELDRASSIL = 1437, 1445, 1439, 1438
local BARRENS, STV, DUROTAR, TIRISFAL = 1413, 1434, 1411, 1420
local STORMWIND, IRONFORGE = 1453, 1455

TR.LIST = {
  { kind = "ship", faction = "Alliance", sec = 240,
    a = { map = WETLANDS, x = 0.0495, y = 0.6370, name = "Menethil Harbor" },
    b = { map = DUSTWALLOW, x = 0.7150, y = 0.5630, name = "Theramore Isle" } },
  { kind = "ship", faction = "Alliance", sec = 240,
    a = { map = WETLANDS, x = 0.0460, y = 0.5710, name = "Menethil Harbor" },
    b = { map = DARKSHORE, x = 0.3240, y = 0.4380, name = "Auberdine" } },
  { kind = "ship", faction = "Alliance", sec = 150,
    a = { map = DARKSHORE, x = 0.3320, y = 0.4020, name = "Auberdine" },
    b = { map = TELDRASSIL, x = 0.5490, y = 0.9625, name = "Rut'theran Village" } },
  -- WoW Forever: Schiff Sturmwind-Hafen ↔ Auberdine
  { kind = "ship", faction = "Alliance", sec = 240,
    a = { map = STORMWIND, x = 0.2280, y = 0.5600, name = "Stormwind Harbor" },
    b = { world = { wx = 926.4, wy = 6542.9, instance = 1 }, name = "Auberdine" } },
  { kind = "ship", sec = 240,
    a = { map = BARRENS, x = 0.6370, y = 0.3860, name = "Ratchet" },
    b = { map = STV, x = 0.2590, y = 0.7310, name = "Booty Bay" } },
  { kind = "zeppelin", faction = "Horde", sec = 210,
    a = { map = DUROTAR, x = 0.5060, y = 0.1260, name = "Orgrimmar" },
    b = { map = TIRISFAL, x = 0.6070, y = 0.5880, name = "Undercity" } },
  { kind = "zeppelin", faction = "Horde", sec = 210,
    a = { map = DUROTAR, x = 0.5080, y = 0.1380, name = "Orgrimmar" },
    b = { map = STV, x = 0.3140, y = 0.3020, name = "Grom'gol" } },
  { kind = "zeppelin", faction = "Horde", sec = 210,
    a = { map = TIRISFAL, x = 0.6190, y = 0.5900, name = "Undercity" },
    b = { map = STV, x = 0.3160, y = 0.2910, name = "Grom'gol" } },
  { kind = "tram", faction = "Alliance", sec = 90,
    a = { world = { wx = 522.12, wy = -8352.80, instance = 0 }, name = "Stormwind" },
    b = { map = IRONFORGE, x = 0.7660, y = 0.5120, name = "Ironforge" } },
}

local function place(p, worldOf)
  local w = p.world or (p.map and worldOf(p.map, p.x, p.y))
  if not w then return nil end
  return { wx = w.wx, wy = w.wy, instance = w.instance, name = p.name }
end

-- Fahrbare Verbindungen in beide Richtungen für eine Fraktion, in Weltkoordinaten
function TR.Edges(faction, worldOf)
  local out = {}
  for _, t in ipairs(TR.LIST) do
    if not t.faction or t.faction == faction then
      local a, b = place(t.a, worldOf), place(t.b, worldOf)
      if a and b then
        out[#out + 1] = { kind = t.kind, sec = t.sec, from = a, to = b }
        out[#out + 1] = { kind = t.kind, sec = t.sec, from = b, to = a }
      end
    end
  end
  return out
end
