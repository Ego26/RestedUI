-- Tests für das feine Begehbarkeits-Raster (synthetische Eingaben).
-- Aufruf: luajit tools/navmesh/test_raster.lua
local here = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local R = dofile(here .. "/raster.lua")
local U = R.U

local fails, passes = 0, 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then passes = passes + 1 else fails = fails + 1; print("FAIL " .. name .. "\n     " .. tostring(err)) end
end
local function eq(a, b, msg)
  if a ~= b then error((msg and msg .. ": " or "") .. "expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end

-- Chunk über den Zellen 0..7 × 0..7 eines 16×16-Rasters, alle Höhen h (oder Funktion der Ecke)
local function chunk(o)
  o = o or {}
  local heights = {}
  for k = 1, 145 do heights[k] = o.h or 0 end
  return { px = 8 * U, py = 8 * U, area = o.area or 12, holesLo = o.holesLo or 0, holesHi = 0,
           heights = heights, water = o.water }
end
local function grid(o) return R.newGrid(0, 0, 16, 16) end
local function water(level, ltype)
  local lv = {}
  for k = 1, 81 do lv[k] = level end
  return { maskLo = 0xFFFFFFFF, maskHi = 0xFFFFFFFF, levels = lv, type = ltype or 1240 }
end

-- Quader als Kollisionsnetz (Weltkoordinaten): x0..x1, y0..y1, z0..z1
local function box(x0, y0, x1, y1, z0, z1)
  local v = {
    { x0, y0, z0 }, { x1, y0, z0 }, { x1, y1, z0 }, { x0, y1, z0 },
    { x0, y0, z1 }, { x1, y0, z1 }, { x1, y1, z1 }, { x0, y1, z1 },
  }
  local t = { { 1, 2, 6 }, { 1, 6, 5 }, { 2, 3, 7 }, { 2, 7, 6 }, { 3, 4, 8 }, { 3, 8, 7 }, { 4, 1, 5 }, { 4, 5, 8 },
              { 5, 6, 7 }, { 5, 7, 8 }, { 1, 3, 2 }, { 1, 4, 3 } }
  return { verts = v, tris = t }
end

test("Hang 49° begehbar, 51° nicht", function()
  local function slope(deg)
    local t = math.tan(math.rad(deg))
    return R.cellWalkable(0, U * t, 0, U * t, U / 2 * t)
  end
  eq(slope(49), true)
  eq(slope(51), false)
  eq(slope(0), true)
end)

test("Loch im Gelände: gesperrt, Nachbar frei", function()
  local g = grid()
  R.ingestChunk(g, chunk({ holesLo = 1 }))            -- Zelle (Zeile 0, Spalte 0) des Chunks
  eq(R.walkable(g, 7, 7), false, "Loch")               -- Spalte 0 / Zeile 0 liegt bei den größten Indizes
  eq(R.walkable(g, 6, 7), true)
end)

test("flaches Wasser begehbar, tiefes Wasser = schwimmen", function()
  local g = grid()
  R.ingestChunk(g, chunk({ h = 0, water = water(1) }))
  eq(R.walkable(g, 3, 3), true)
  eq(R.swim(g, 3, 3), false)
  local g2 = grid()
  R.ingestChunk(g2, chunk({ h = -5, water = water(0) }))
  eq(R.walkable(g2, 3, 3), true, "schwimmbar zählt als begehbar")
  eq(R.swim(g2, 3, 3), true)
end)

test("Schwimmen höchstens 150 yd am Stück: weiter als 75 yd vom Ufer gesperrt", function()
  local g = R.newGrid(0, 0, 60, 1)
  for i = 0, 59 do R.setCell(g, i, 0, { z = -5, water = 0 }) end
  R.setCell(g, 0, 0, { z = 0 })                        -- Ufer bei i = 0
  R.limitSwim(g)
  eq(R.walkable(g, math.floor(60 / U), 0), true, "60 yd vom Ufer")
  eq(R.walkable(g, math.floor(100 / U), 0), false, "100 yd vom Ufer: offenes Meer")
end)

test("Hindernis 3×3 yd, 2 yd hoch sperrt; 0,4 yd hoch nicht", function()
  local g = grid()
  R.ingestChunk(g, chunk())
  local cx, cy = 3.5 * U, 3.5 * U
  R.rasterModels(g, { box(cx - 1.5, cy - 1.5, cx + 1.5, cy + 1.5, 0, 2) })
  eq(R.walkable(g, 3, 3), false, "Würfel")
  eq(R.walkable(g, 6, 6), true, "weit weg")
  local g2 = grid()
  R.ingestChunk(g2, chunk())
  R.rasterModels(g2, { box(cx - 1.5, cy - 1.5, cx + 1.5, cy + 1.5, 0, 0.4) })
  eq(R.walkable(g2, 3, 3), true, "Kleinkram")
end)

test("Brücke über tiefem Wasser: begehbar ohne Schwimmen", function()
  local g = grid()
  R.ingestChunk(g, chunk({ h = -10, water = water(0) }))
  -- Brückendeck 1 yd über dem Wasser, quer über das Raster
  R.rasterModels(g, { box(0, 3 * U, 8 * U, 4 * U, 0.5, 1) })
  eq(R.walkable(g, 4, 3), true)
  eq(R.swim(g, 4, 3), false, "auf der Brücke")
  eq(R.swim(g, 4, 6), true, "daneben im Wasser")
end)

test("gewölbte Brücke (20° Steigung) bleibt begehbar", function()
  local g = grid()
  R.ingestChunk(g, chunk({ h = -10, water = water(0) }))
  local deck = { verts = { { 0, 3 * U, 0.5 }, { 8 * U, 3 * U, 12.5 }, { 8 * U, 4 * U, 12.5 }, { 0, 4 * U, 0.5 } },
                 tris = { { 1, 2, 3 }, { 1, 3, 4 } } }
  R.rasterModels(g, { deck })
  for i = 1, 6 do
    eq(R.walkable(g, i, 3), true, "Zelle " .. i)
    eq(R.swim(g, i, 3), false, "Zelle " .. i)
  end
end)

test("niedrige Decke über dem Boden sperrt", function()
  local g = grid()
  R.ingestChunk(g, chunk())
  local cx = 3.5 * U
  -- Platte 1,8 yd über dem Boden, Unterseite zeigt nach unten
  local slab = { verts = { { cx - 3, cx - 3, 1.8 }, { cx + 3, cx - 3, 1.8 }, { cx + 3, cx + 3, 1.8 }, { cx - 3, cx + 3, 1.8 } },
                 tris = { { 1, 3, 2 }, { 1, 4, 3 } } }
  R.rasterModels(g, { slab })
  eq(R.walkable(g, 3, 3), false)
end)

test("Stadt-Gebiets-ID: Stadt-Kennung", function()
  local g = grid()
  R.ingestChunk(g, chunk({ area = 1637 }))
  eq(R.city(g, 3, 3), true)
  local g2 = grid()
  R.ingestChunk(g2, chunk({ area = 12 }))
  eq(R.city(g2, 3, 3), false)
end)

test("Lava: gesperrt", function()
  local g = grid()
  R.ingestChunk(g, chunk({ h = -1, water = water(0, 7) }))
  eq(R.walkable(g, 3, 3), false)
end)

print(string.format("%d passed, %d failed", passes, fails))
if fails > 0 then os.exit(1) end
