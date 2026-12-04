-- Feines Begehbarkeits-Raster eines Kontinents (eine Zelle je Höhenpunkt-Abstand, ~4,17 yd).
-- Aufruf: luajit tools/navmesh/raster.lua <inst>   (liest out/<inst>/terrain.bin, models.bin, mesh/)
-- Schreibt out/<inst>/grid.bin + grid.json (Format: README.md). Als Modul (dofile) gibt es R zurück.
local ffi = require("ffi")
local bit = require("bit")
local band, bor, bnot, lshift = bit.band, bit.bor, bit.bnot, bit.lshift
local floor, sqrt, huge = math.floor, math.sqrt, math.huge

local R = {}
R.TILE = 1600 / 3
R.U = R.TILE / 128
R.ORIGIN = 32 * R.TILE
local U = R.U

R.MAX_SLOPE = 50                         -- Grad
R.COS = math.cos(math.rad(R.MAX_SLOPE))
R.WADE = 1.5                             -- Wassertiefe, bis zu der man läuft
R.SHORE = 75                             -- weiter vom Ufer: offenes Meer (Querung ≤ 150 yd)
R.NEAR = 1.5                             -- Modellfläche so nah am Boden zählt als Boden (Stege, Böden)
R.BRIDGE = 40                            -- höchstens so weit über Wasser/Abgrund: Brücke
R.STEP = 0.6                             -- niedriger: Kleinkram, sperrt nicht
R.HEAD = 2.2                             -- Kopfhöhe
R.LAVA = { [3] = true, [7] = true }      -- Flüssigkeitsarten, die sperren (Vorschau prüfen)
R.CITIES = { [1519] = true, [1537] = true, [1497] = true, [1637] = true, [1638] = true, [1657] = true }

-- Zell-Kennungen
R.WALK, R.SWIM, R.SEA, R.CITY, R.DATA, R.MODEL = 1, 2, 4, 8, 16, 32

ffi.cdef [[
void *malloc(size_t n);
void free(void *p);
void *memset(void *p, int c, size_t n);
]]

local function alloc(ctype, n, fill)
  local p = ffi.cast(ctype .. "*", ffi.C.malloc(ffi.sizeof(ctype) * math.max(n, 1)))
  assert(p ~= nil, "kein Speicher")
  ffi.gc(p, ffi.C.free)
  if fill == 0 then ffi.C.memset(p, 0, ffi.sizeof(ctype) * n)
  elseif fill then for k = 0, n - 1 do p[k] = fill end end
  return p
end

-- Raster: Zelle (i, j) deckt wx ∈ [x0 + i·U, x0 + (i+1)·U), wy ∈ [y0 + j·U, …); Index j·w + i.
function R.newGrid(x0, y0, w, h)
  local n = w * h
  return {
    x0 = x0, y0 = y0, w = w, h = h, n = n,
    flag = alloc("uint8_t", n, 0),
    area = alloc("uint16_t", n, 0),
    z = alloc("float", n, 0),          -- Höhe der begehbaren Ebene (Boden, Wasser, Steg, Brücke)
    gz = alloc("float", n, 0),         -- Bodenhöhe (Zellmitte)
    surf = alloc("float", n, 0 / 0),   -- gewählte Modellfläche (NaN: keine)
  }
end

local function idx(g, i, j)
  if i < 0 or j < 0 or i >= g.w or j >= g.h then return nil end
  return j * g.w + i
end
R.idx = idx

function R.walkable(g, i, j)
  local k = idx(g, i, j)
  return k ~= nil and band(g.flag[k], R.WALK + R.SWIM) ~= 0
end
function R.swim(g, i, j)
  local k = idx(g, i, j)
  return k ~= nil and band(g.flag[k], R.SWIM) ~= 0
end
function R.city(g, i, j)
  local k = idx(g, i, j)
  return k ~= nil and band(g.flag[k], R.CITY) ~= 0
end

-- Neigung: z-Anteil der Normalen eines Dreiecks
local function nz(ax, ay, az, bx, by, bz, cx, cy, cz)
  local ux, uy, uz = bx - ax, by - ay, bz - az
  local vx, vy, vz = cx - ax, cy - ay, cz - az
  local x, y, z = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
  local l = sqrt(x * x + y * y + z * z)
  if l == 0 then return 0, 0 end
  return z / l, l
end

-- Geländezelle: 4 Dreiecke von der Mitte zu den Kanten; begehbar, wenn alle ≤ 50° sind.
-- h00 Ecke (Zeile, Spalte), h01 (Zeile, Spalte+1), h10 (Zeile+1, Spalte), h11; hc Mitte.
function R.cellWalkable(h00, h01, h10, h11, hc)
  local m = U / 2
  local c = R.COS
  local function ok(ax, ay, az, bx, by, bz)
    local v = nz(ax, ay, az, bx, by, bz, m, m, hc)
    return math.abs(v) >= c
  end
  return ok(0, 0, h00, U, 0, h01) and ok(U, 0, h01, U, U, h11) and ok(U, U, h11, 0, U, h10)
     and ok(0, U, h10, 0, 0, h00)
end

-- Zelle direkt setzen (Tests): o = {z = Bodenhöhe, water = Pegel|nil, area}
function R.setCell(g, i, j, o)
  local k = idx(g, i, j)
  local f = R.DATA
  g.gz[k], g.z[k] = o.z, o.z
  if o.water and o.water - o.z >= R.WADE then
    f = f + R.SWIM; g.z[k] = o.water
  else
    f = f + R.WALK
  end
  g.flag[k] = f
  g.area[k] = o.area or 0
end

local function bitset(lo, hi, b)
  if b < 32 then return band(lo, lshift(1, b)) ~= 0 end
  return band(hi, lshift(1, b - 32)) ~= 0
end

-- Ein MCNK: rec = {px, py, area, holesLo, holesHi, heights[145] (1-basiert, absolut),
--   water = {maskLo, maskHi, levels[81], type} | nil}
function R.ingestChunk(g, rec)
  local H = rec.heights
  local bi = floor((rec.py - g.x0) / U + 0.5)
  local bj = floor((rec.px - g.y0) / U + 0.5)
  local w = rec.water
  local city = R.CITIES[rec.area]
  local lava = w and R.LAVA[w.type]
  for r = 0, 7 do
    for c = 0, 7 do
      local k = idx(g, bi - c - 1, bj - r - 1)
      if k then
        local h00, h01 = H[r * 17 + c + 1], H[r * 17 + c + 2]
        local h10, h11 = H[(r + 1) * 17 + c + 1], H[(r + 1) * 17 + c + 2]
        local hc = H[r * 17 + 9 + c + 1]
        local f = R.DATA
        if city then f = f + R.CITY end
        g.gz[k], g.z[k] = hc, hc
        g.area[k] = rec.area < 65536 and rec.area or 0
        local b = r * 8 + c
        local hole = bitset(rec.holesLo or 0, rec.holesHi or 0, b)
        local ground = not hole and R.cellWalkable(h00, h01, h10, h11, hc)
        if w and bitset(w.maskLo, w.maskHi, b) then
          local L = w.levels
          local wl = (L[r * 9 + c + 1] + L[r * 9 + c + 2] + L[(r + 1) * 9 + c + 1] + L[(r + 1) * 9 + c + 2]) / 4
          if wl > hc then g.z[k] = wl end
          if lava then
            -- gesperrt
          elseif wl - hc >= R.WADE then
            f = f + R.SWIM
          elseif ground then
            f = f + R.WALK
          end
        elseif ground then
          f = f + R.WALK
        end
        g.flag[k] = f
      end
    end
  end
end

-- Modelle -------------------------------------------------------------------------------------

-- Dreieck in Stücke mit Kanten ≤ U/2 zerlegen; fn(ax,ay,az, bx,by,bz, cx,cy,cz) je Stück.
local LIM2 = (U / 2) ^ 2
local function split(fn, ax, ay, az, bx, by, bz, cx, cy, cz, depth)
  local ab = (ax - bx) ^ 2 + (ay - by) ^ 2
  local bc = (bx - cx) ^ 2 + (by - cy) ^ 2
  local ca = (cx - ax) ^ 2 + (cy - ay) ^ 2
  if depth > 12 or (ab <= LIM2 and bc <= LIM2 and ca <= LIM2) then
    return fn(ax, ay, az, bx, by, bz, cx, cy, cz)
  end
  -- längste Kante halbieren
  if ab >= bc and ab >= ca then
    local mx, my, mz = (ax + bx) / 2, (ay + by) / 2, (az + bz) / 2
    split(fn, ax, ay, az, mx, my, mz, cx, cy, cz, depth + 1)
    split(fn, mx, my, mz, bx, by, bz, cx, cy, cz, depth + 1)
  elseif bc >= ca then
    local mx, my, mz = (bx + cx) / 2, (by + cy) / 2, (bz + cz) / 2
    split(fn, ax, ay, az, bx, by, bz, mx, my, mz, depth + 1)
    split(fn, ax, ay, az, mx, my, mz, cx, cy, cz, depth + 1)
  else
    local mx, my, mz = (cx + ax) / 2, (cy + ay) / 2, (cz + az) / 2
    split(fn, ax, ay, az, bx, by, bz, mx, my, mz, depth + 1)
    split(fn, mx, my, mz, bx, by, bz, cx, cy, cz, depth + 1)
  end
end

-- Zellen, die ein Stück berührt (Ecken + Schwerpunkt), ohne Doppelte
local touched = { 0, 0, 0, 0 }
local function cellsOf(g, ax, ay, bx, by, cx, cy)
  local n = 0
  local px = { ax, bx, cx, (ax + bx + cx) / 3 }
  local py = { ay, by, cy, (ay + by + cy) / 3 }
  for q = 1, 4 do
    local k = idx(g, floor((px[q] - g.x0) / U), floor((py[q] - g.y0) / U))
    if k then
      local dup = false
      for e = 1, n do if touched[e] == k then dup = true; break end end
      if not dup then n = n + 1; touched[n] = k end
    end
  end
  return n
end

-- Durchgang 1: begehbare Modellflächen (Normale ≤ 50°, nach oben).
--  Boden begehbar: Fläche bis R.NEAR um die Bodenhöhe ersetzt den Boden (höchste gewinnt).
--  sonst (Wasser, Lava, Steilhang, Loch): niedrigste Fläche von Pegel − NEAR bis + BRIDGE (Brücke).
--  Tiefer liegende Flächen (Höhlen, Tunnel) bleiben hier außen vor.
local function surfacePiece(g, ax, ay, az, bx, by, bz, cx, cy, cz)
  local n = cellsOf(g, ax, ay, bx, by, cx, cy)
  local zc = (az + bz + cz) / 3
  for e = 1, n do
    local k = touched[e]
    local f = g.flag[k]
    if band(f, R.DATA) ~= 0 then
      local base, s = g.z[k], g.surf[k]
      if band(f, R.WALK) ~= 0 then
        if zc >= base - R.NEAR and zc <= base + R.NEAR and (s ~= s or zc > s) then g.surf[k] = zc end
      else
        if zc >= base - R.NEAR and zc <= base + R.BRIDGE and (s ~= s or zc < s) then g.surf[k] = zc end
      end
    end
  end
end

local function applySurfaces(g)
  for k = 0, g.n - 1 do
    local s = g.surf[k]
    if s == s then
      local f = g.flag[k]
      f = band(f, bnot(R.SWIM + R.SEA))
      g.flag[k] = bor(f, R.WALK + R.MODEL)
      g.z[k] = s
    end
  end
end

-- Durchgang 2: Wände und Decken. Ein kollidierendes Stück sperrt eine Zelle, wenn es zwischen
-- Ebene + STEP und Ebene + HEAD liegt. Begehbare Flächen (Rampen, gewölbte Brücken, Stufen)
-- sperren nie; eine zu hohe Stufe sperrt über ihre Seitenwand.
local function wallPiece(g, ax, ay, az, bx, by, bz, cx, cy, cz)
  local n = cellsOf(g, ax, ay, bx, by, cx, cy)
  local lo, hi = math.min(az, bz, cz), math.max(az, bz, cz)
  for e = 1, n do
    local k = touched[e]
    local f = g.flag[k]
    if band(f, R.WALK + R.SWIM) ~= 0 then
      local L = g.z[k]
      if hi > L + R.STEP and lo < L + R.HEAD then
        g.flag[k] = band(f, bnot(R.WALK + R.SWIM))
      end
    end
  end
end

-- models: Liste {verts = {{x,y,z},…} (Welt, HBD), tris = {{a,b,c},…} (1-basiert), flags = {…}|nil}
-- oder Funktion each(fn) mit fn(ax,ay,az,bx,by,bz,cx,cy,cz, flag) für große Mengen.
local function eachTri(models, fn)
  if type(models) == "function" then return models(fn) end
  for _, m in ipairs(models) do
    local v = m.verts
    for t, tri in ipairs(m.tris) do
      local fl = m.flags and m.flags[t] or 1
      local a, b, c = v[tri[1]], v[tri[2]], v[tri[3]]
      fn(a[1], a[2], a[3], b[1], b[2], b[3], c[1], c[2], c[3], fl)
    end
  end
end

function R.rasterModels(g, models)
  eachTri(models, function(ax, ay, az, bx, by, bz, cx, cy, cz, fl)
    if band(fl, 1) == 0 then return end
    local up = nz(ax, ay, az, bx, by, bz, cx, cy, cz)
    if up >= R.COS then
      split(function(...) surfacePiece(g, ...) end, ax, ay, az, bx, by, bz, cx, cy, cz, 0)
    end
  end)
  applySurfaces(g)
  eachTri(models, function(ax, ay, az, bx, by, bz, cx, cy, cz, fl)
    if band(fl, 1) == 0 or nz(ax, ay, az, bx, by, bz, cx, cy, cz) >= R.COS then return end
    split(function(...) wallPiece(g, ...) end, ax, ay, az, bx, by, bz, cx, cy, cz, 0)
  end)
end

-- Schwimmen begrenzen: Abstand (Fasen-Distanztransformation 3-4) zur nächsten Zelle, an der man
-- an Land gehen kann; Wasser weiter als R.SHORE davon wird gesperrtes Meer.
function R.limitSwim(g)
  local w, h, n = g.w, g.h, g.n
  local INF = 1e9
  local d = alloc("float", n, INF)
  for k = 0, n - 1 do
    if band(g.flag[k], R.WALK) ~= 0 then d[k] = 0 end
  end
  local d1, d2 = U, U * sqrt(2)
  for j = 0, h - 1 do
    for i = 0, w - 1 do
      local k = j * w + i
      local v = d[k]
      if v > 0 then
        if i > 0 and d[k - 1] + d1 < v then v = d[k - 1] + d1 end
        if j > 0 then
          local u = k - w
          if d[u] + d1 < v then v = d[u] + d1 end
          if i > 0 and d[u - 1] + d2 < v then v = d[u - 1] + d2 end
          if i < w - 1 and d[u + 1] + d2 < v then v = d[u + 1] + d2 end
        end
        d[k] = v
      end
    end
  end
  for j = h - 1, 0, -1 do
    for i = w - 1, 0, -1 do
      local k = j * w + i
      local v = d[k]
      if v > 0 then
        if i < w - 1 and d[k + 1] + d1 < v then v = d[k + 1] + d1 end
        if j < h - 1 then
          local u = k + w
          if d[u] + d1 < v then v = d[u] + d1 end
          if i < w - 1 and d[u + 1] + d2 < v then v = d[u + 1] + d2 end
          if i > 0 and d[u - 1] + d2 < v then v = d[u - 1] + d2 end
        end
        d[k] = v
      end
    end
  end
  local sea = 0
  for k = 0, n - 1 do
    local f = g.flag[k]
    if band(f, R.SWIM) ~= 0 and d[k] > R.SHORE then
      g.flag[k] = bor(band(f, bnot(R.SWIM)), R.SEA)
      sea = sea + 1
    end
  end
  return sea
end

-- Kommandozeile ---------------------------------------------------------------------------------

ffi.cdef [[
typedef struct __attribute__((packed)) {
  int16_t col, row; uint8_t ix, iy; uint32_t area; uint32_t holesLo, holesHi;
  float px, py; float h[145]; uint8_t water;
} ntr_chunk;
typedef struct __attribute__((packed)) {
  uint32_t maskLo, maskHi, deepLo, deepHi; uint16_t type; float level[81];
} ntr_water;
typedef struct __attribute__((packed)) {
  uint8_t kind; uint32_t fdid, uid; float m[9]; float t[3];
} nmd_place;
]]

local function readAll(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

local function u32(p, o) return ffi.cast("const uint32_t*", p + o)[0] end

-- terrain.bin durchlaufen: fn(chunkPtr, waterPtr|nil)
local function eachChunk(s, fn)
  local p = ffi.cast("const uint8_t*", s)
  assert(s:sub(1, 4) == "NTR1", "terrain.bin: falsches Format")
  local n, o = u32(p, 4), 8
  local CS, WS = ffi.sizeof("ntr_chunk"), ffi.sizeof("ntr_water")
  for _ = 1, n do
    local c = ffi.cast("const ntr_chunk*", p + o)
    o = o + CS
    local w
    if c.water ~= 0 then w = ffi.cast("const ntr_water*", p + o); o = o + WS end
    fn(c, w)
  end
end

local meshCache = {}
local function mesh(dir, fdid)
  local m = meshCache[fdid]
  if m ~= nil then return m end
  local f = io.open(dir .. "/mesh/" .. fdid .. ".bin", "rb")
  if not f then meshCache[fdid] = false; return false end
  local s = f:read("*a"); f:close()
  local p = ffi.cast("const uint8_t*", s)
  local nv = u32(p, 4)
  local v = ffi.cast("const float*", p + 8)
  local nt = u32(p, 8 + nv * 12)
  local t = ffi.cast("const uint32_t*", p + 12 + nv * 12)
  local fl = p + 12 + nv * 12 + nt * 12
  m = { s = s, nv = nv, v = v, nt = nt, t = t, fl = fl }
  meshCache[fdid] = m
  return m
end

-- alle platzierten Dreiecke in Weltkoordinaten; flip: Umlaufsinn umkehren (Normale nach oben)
local function placedTris(dir, places, count, g, flip)
  local wv = {}
  return function(fn)
    for q = 0, count - 1 do
      local pl = places[q]
      local m = mesh(dir, pl.fdid)
      if m then
        local M, T = pl.m, pl.t
        local nv = m.nv
        -- Ecken umrechnen
        local any = false
        for a = 0, nv - 1 do
          local x, y, z = m.v[a * 3], m.v[a * 3 + 1], m.v[a * 3 + 2]
          local wx = M[0] * x + M[1] * y + M[2] * z + T[0]
          local wy = M[3] * x + M[4] * y + M[5] * z + T[1]
          local wz = M[6] * x + M[7] * y + M[8] * z + T[2]
          wv[a * 3 + 1], wv[a * 3 + 2], wv[a * 3 + 3] = wx, wy, wz
          if not any and wx >= g.x0 and wy >= g.y0 and wx < g.x0 + g.w * U and wy < g.y0 + g.h * U then any = true end
        end
        if any then
          for t = 0, m.nt - 1 do
            local a, b, c = m.t[t * 3], m.t[t * 3 + 1], m.t[t * 3 + 2]
            if flip then b, c = c, b end
            fn(wv[a * 3 + 1], wv[a * 3 + 2], wv[a * 3 + 3], wv[b * 3 + 1], wv[b * 3 + 2], wv[b * 3 + 3],
               wv[c * 3 + 1], wv[c * 3 + 2], wv[c * 3 + 3], m.fl[t])
          end
        end
      end
    end
  end
end

-- Umlaufsinn der Daten bestimmen: Vorzeichen des Volumens geschlossener M2-Netze im HBD-Raum
local function detectFlip(dir, places, count)
  local pos, neg = 0, 0
  for q = 0, math.min(count, 4000) - 1 do
    local pl = places[q]
    local m = pl.kind == 0 and mesh(dir, pl.fdid)
    if m then
      local M = pl.m
      local det = M[0] * (M[4] * M[8] - M[5] * M[7]) - M[1] * (M[3] * M[8] - M[5] * M[6]) + M[2] * (M[3] * M[7] - M[4] * M[6])
      local vol = 0
      for t = 0, m.nt - 1 do
        local a, b, c = m.t[t * 3] * 3, m.t[t * 3 + 1] * 3, m.t[t * 3 + 2] * 3
        local V = m.v
        vol = vol + V[a] * (V[b + 1] * V[c + 2] - V[b + 2] * V[c + 1])
                  - V[a + 1] * (V[b] * V[c + 2] - V[b + 2] * V[c])
                  + V[a + 2] * (V[b] * V[c + 1] - V[b + 1] * V[c])
      end
      local s = vol * det
      if s > 0 then pos = pos + 1 elseif s < 0 then neg = neg + 1 end
    end
  end
  return neg > pos, pos, neg
end

function R.main(inst)
  local here = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
  local dir = here .. "/out/" .. inst
  local t0 = os.clock()
  local terrain = readAll(dir .. "/terrain.bin")
  local cmin, cmax, rmin, rmax = 64, -1, 64, -1
  eachChunk(terrain, function(c)
    if c.col < cmin then cmin = c.col end
    if c.col > cmax then cmax = c.col end
    if c.row < rmin then rmin = c.row end
    if c.row > rmax then rmax = c.row end
  end)
  local x0 = R.ORIGIN - (cmax + 1) * R.TILE
  local y0 = R.ORIGIN - (rmax + 1) * R.TILE
  local w, h = (cmax - cmin + 1) * 128, (rmax - rmin + 1) * 128
  print(string.format("Raster %d x %d (%.1f Mio. Zellen), Kacheln Spalte %d-%d, Zeile %d-%d", w, h, w * h / 1e6, cmin, cmax, rmin, rmax))
  local g = R.newGrid(x0, y0, w, h)
  local heights, levels = {}, {}
  local rec = { heights = heights }
  local water = { levels = levels }
  local chunks = 0
  eachChunk(terrain, function(c, wp)
    for k = 0, 144 do heights[k + 1] = c.h[k] end
    rec.px, rec.py, rec.area, rec.holesLo, rec.holesHi = c.px, c.py, c.area, c.holesLo, c.holesHi
    if wp then
      for k = 0, 80 do levels[k + 1] = wp.level[k] end
      water.maskLo, water.maskHi, water.type = wp.maskLo, wp.maskHi, wp.type
      rec.water = water
    else
      rec.water = nil
    end
    R.ingestChunk(g, rec)
    chunks = chunks + 1
  end)
  terrain = nil
  collectgarbage()
  print(string.format("Gelände: %d Chunks, %.0f s", chunks, os.clock() - t0))

  local ms = readAll(dir .. "/models.bin")
  assert(ms:sub(1, 4) == "NMD1", "models.bin: falsches Format")
  local mp = ffi.cast("const uint8_t*", ms)
  local count = u32(mp, 4)
  local places = ffi.cast("const nmd_place*", mp + 8)
  local flip, pos, neg = detectFlip(dir, places, count)
  print(string.format("Umlaufsinn: %d außen, %d innen -> %s", pos, neg, flip and "umkehren" or "so lassen"))
  R.rasterModels(g, placedTris(dir, places, count, g, flip))
  print(string.format("Modelle: %d Platzierungen, %.0f s", count, os.clock() - t0))
  local sea = R.limitSwim(g)
  print(string.format("Offenes Meer: %d Zellen, %.0f s", sea, os.clock() - t0))

  local counts = { walk = 0, swim = 0, sea = 0, city = 0, model = 0, data = 0 }
  for k = 0, g.n - 1 do
    local f = g.flag[k]
    if band(f, R.WALK) ~= 0 then counts.walk = counts.walk + 1 end
    if band(f, R.SWIM) ~= 0 then counts.swim = counts.swim + 1 end
    if band(f, R.SEA) ~= 0 then counts.sea = counts.sea + 1 end
    if band(f, R.CITY) ~= 0 then counts.city = counts.city + 1 end
    if band(f, R.MODEL) ~= 0 then counts.model = counts.model + 1 end
    if band(f, R.DATA) ~= 0 then counts.data = counts.data + 1 end
  end
  local out = assert(io.open(dir .. "/grid.bin", "wb"))
  local head = ffi.new("uint8_t[32]")
  ffi.copy(head, "NGR1", 4)
  ffi.cast("uint32_t*", head + 4)[0] = w
  ffi.cast("uint32_t*", head + 8)[0] = h
  ffi.cast("double*", head + 16)[0] = x0
  ffi.cast("double*", head + 24)[0] = y0
  out:write(ffi.string(head, 32))
  out:write(ffi.string(g.flag, g.n))
  out:write(ffi.string(g.area, g.n * 2))
  out:write(ffi.string(g.z, g.n * 4))
  out:close()
  local build = readAll(dir .. "/build.txt")
  local j = assert(io.open(dir .. "/grid.json", "w"))
  j:write(string.format('{"build": "%s", "x0": %.6f, "y0": %.6f, "w": %d, "h": %d, "unit": %.9f, ' ..
    '"walk": %d, "swim": %d, "sea": %d, "city": %d, "model": %d, "data": %d}\n',
    build, x0, y0, w, h, U, counts.walk, counts.swim, counts.sea, counts.city, counts.model, counts.data))
  j:close()
  print(string.format("fertig: begehbar %d, schwimmen %d, Meer %d, Stadt %d, Modellflächen %d, %.0f s",
    counts.walk, counts.swim, counts.sea, counts.city, counts.model, os.clock() - t0))
end

if arg and arg[0] and arg[0]:match("raster%.lua$") and arg[1] then
  R.main(tonumber(arg[1]))
end
return R
