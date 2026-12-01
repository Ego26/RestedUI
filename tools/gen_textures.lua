-- Erzeugt weiße, kantengeglättete Formen als 64x64-TGA (Typ 2, 32 Bit BGRA).
-- Aufruf aus dem Repo-Root:  luajit tools/gen_textures.lua
local SIZE = 64
local SS = 4 -- Supersampling pro Achse

local function roundedRectInside(px, py, r)
  -- Abstand zum nächstgelegenen Eckmittelpunkt, wenn im Eckbereich
  local cx = (px < r) and r or ((px > SIZE - r) and (SIZE - r) or px)
  local cy = (py < r) and r or ((py > SIZE - r) and (SIZE - r) or py)
  local dx, dy = px - cx, py - cy
  return dx * dx + dy * dy <= r * r
end

local function circleInside(px, py)
  local c = SIZE / 2
  local dx, dy = px - c, py - c
  return dx * dx + dy * dy <= c * c
end

local function coverage(inside, x, y)
  local hits = 0
  for sy = 0, SS - 1 do
    for sx = 0, SS - 1 do
      local px = x + (sx + 0.5) / SS
      local py = y + (sy + 0.5) / SS
      if inside(px, py) then hits = hits + 1 end
    end
  end
  return math.floor(hits / (SS * SS) * 255 + 0.5)
end

-- inside(px, py) → Form mit Kantenglättung; alternativ alphaAt(x, y) → 0..255 direkt
local function writeTGA(path, inside, alphaAt)
  local header = string.char(
    0, 0, 2,                 -- idLen, colorMapType, imageType=2
    0, 0, 0, 0, 0,           -- color map spec
    0, 0, 0, 0,              -- x/y origin
    SIZE % 256, math.floor(SIZE / 256),
    SIZE % 256, math.floor(SIZE / 256),
    32,                      -- bpp
    0x08                     -- 8 Alpha-Bits, Ursprung unten links
  )
  local parts = { header }
  -- Zeilen von unten nach oben; die Formen sind symmetrisch, Reihenfolge ist egal,
  -- wird aber korrekt geschrieben (Zeile 0 = unterste Bildzeile).
  for row = 0, SIZE - 1 do
    local y = SIZE - 1 - row
    local line = {}
    for x = 0, SIZE - 1 do
      local a = alphaAt and alphaAt(x, y) or coverage(inside, x, y)
      line[#line + 1] = string.char(255, 255, 255, a)
    end
    parts[#parts + 1] = table.concat(line)
  end
  local f = assert(io.open(path, "wb"))
  f:write(table.concat(parts))
  f:close()
  print("wrote " .. path)
end

local dir = "RestedUI/Media/Textures/"
os.execute('mkdir "RestedUI\\Media\\Textures" 2>nul')
for _, r in ipairs({ 14, 10, 9 }) do
  writeTGA(dir .. "r" .. r .. ".tga", function(px, py) return roundedRectInside(px, py, r) end)
end
writeTGA(dir .. "circle.tga", circleInside)

-- Navigationspfeil: Spitze oben, Kerbe unten (Bildkoordinaten, y nach unten)
local ARROW = { { 32, 4 }, { 56, 58 }, { 32, 44 }, { 8, 58 } }
local function polygonInside(poly)
  return function(px, py)
    local inside, j = false, #poly
    for i = 1, #poly do
      local xi, yi, xj, yj = poly[i][1], poly[i][2], poly[j][1], poly[j][2]
      if ((yi > py) ~= (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi) + xi) then
        inside = not inside
      end
      j = i
    end
    return inside
  end
end
writeTGA(dir .. "arrow.tga", polygonInside(ARROW))

-- Zielring für die Karte (Innenradius 20, Außenradius 30)
writeTGA(dir .. "ring.tga", function(px, py)
  local dx, dy = px - SIZE / 2, py - SIZE / 2
  local d2 = dx * dx + dy * dy
  return d2 <= 30 * 30 and d2 >= 20 * 20
end)

-- Weicher Punkt (Weg-„Ameisen“, Gebiete): Deckkraft fällt zum Rand weich ab
writeTGA(dir .. "dot.tga", nil, function(x, y)
  local dx, dy = x + 0.5 - SIZE / 2, y + 0.5 - SIZE / 2
  local d = math.sqrt(dx * dx + dy * dy) / (SIZE / 2)
  if d >= 1 then return 0 end
  local a = 1 - d * d
  return math.floor(math.min(1, a * 1.25) * 255 + 0.5)
end)
