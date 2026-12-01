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

-- Teil 6: einfarbige Aufgaben-Symbole (weiß, im Spiel eingefärbt) ---------------
local function anyOf(...)
  local fs = { ... }
  return function(px, py)
    for _, f in ipairs(fs) do if f(px, py) then return true end end
    return false
  end
end
local function minus(a, b) return function(px, py) return a(px, py) and not b(px, py) end end
local function disc(cx, cy, r) return function(px, py) local dx, dy = px - cx, py - cy return dx * dx + dy * dy <= r * r end end
local function ringShape(cx, cy, r1, r2)
  return function(px, py) local dx, dy = px - cx, py - cy local d = dx * dx + dy * dy return d <= r2 * r2 and d >= r1 * r1 end
end
local function rect(x1, y1, x2, y2) return function(px, py) return px >= x1 and px <= x2 and py >= y1 and py <= y2 end end
local function rrect(x1, y1, x2, y2, r)
  return function(px, py)
    if px < x1 or px > x2 or py < y1 or py > y2 then return false end
    local cx = math.max(x1 + r, math.min(x2 - r, px))
    local cy = math.max(y1 + r, math.min(y2 - r, py))
    local dx, dy = px - cx, py - cy
    return dx * dx + dy * dy <= r * r
  end
end
local function segDist(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local t = math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
  local qx, qy = ax + t * dx - px, ay + t * dy - py
  return math.sqrt(qx * qx + qy * qy)
end
local function stroke(points, w)
  return function(px, py)
    for i = 1, #points - 1 do
      local a, b = points[i], points[i + 1]
      if segDist(px, py, a[1], a[2], b[1], b[2]) <= w / 2 then return true end
    end
    return false
  end
end
local function star(cx, cy, r1, r2)
  local pts = {}
  for i = 0, 9 do
    local ang = -math.pi / 2 + i * math.pi / 5
    local r = (i % 2 == 0) and r1 or r2
    pts[#pts + 1] = { cx + r * math.cos(ang), cy + r * math.sin(ang) }
  end
  return polygonInside(pts)
end

local ICONS = {
  -- Sprechblase
  talk = anyOf(rrect(8, 10, 56, 44, 11), polygonInside({ { 16, 40 }, { 32, 40 }, { 13, 56 } })),
  -- Fadenkreuz (Töten/Erledigen)
  kill = anyOf(ringShape(32, 32, 15, 21), disc(32, 32, 5),
               stroke({ { 32, 3 }, { 32, 16 } }, 6), stroke({ { 32, 48 }, { 32, 61 } }, 6),
               stroke({ { 3, 32 }, { 16, 32 } }, 6), stroke({ { 48, 32 }, { 61, 32 } }, 6)),
  -- Tasche mit Henkel (Sammeln/Kaufen)
  collect = anyOf(polygonInside({ { 14, 20 }, { 50, 20 }, { 57, 59 }, { 7, 59 } }),
                  stroke({ { 23, 27 }, { 23, 13 }, { 27, 7 }, { 37, 7 }, { 41, 13 }, { 41, 27 } }, 3.5)),
  -- Papierflieger (Flug)
  fly = polygonInside({ { 6, 30 }, { 58, 8 }, { 38, 58 }, { 29, 37 } }),
  -- Haus (Ruhestein/Gasthaus)
  hearth = minus(anyOf(polygonInside({ { 32, 6 }, { 60, 32 }, { 4, 32 } }), rect(13, 30, 51, 57)), rect(27, 40, 37, 58)),
  -- Kartennadel (Ort)
  ["goto"] = minus(anyOf(disc(32, 24, 17), polygonInside({ { 17, 30 }, { 47, 30 }, { 32, 59 } })), disc(32, 24, 7)),
  -- Münze mit Rand und Prägestrich (Händler)
  vendor = minus(disc(32, 32, 26), anyOf(ringShape(32, 32, 18, 21), stroke({ { 32, 22 }, { 32, 42 } }, 6))),
  -- Buch (Lehrer)
  train = anyOf(polygonInside({ { 6, 14 }, { 30, 19 }, { 30, 55 }, { 6, 50 } }),
                polygonInside({ { 34, 19 }, { 58, 14 }, { 58, 50 }, { 34, 55 } })),
  -- Stern (Erfahrung)
  xp = star(32, 33, 27, 12),
  -- Mauszeiger (Anklicken/Interagieren)
  interact = polygonInside({ { 15, 5 }, { 15, 50 }, { 26, 40 }, { 34, 58 }, { 42, 54 }, { 34, 37 }, { 49, 37 } }),
  -- Haken (erledigt)
  done = stroke({ { 12, 33 }, { 26, 47 }, { 53, 17 } }, 9),
  -- Aktionskacheln im Optionsfenster (RestedXP-Aktionen)
  -- zwei Sprechblasen (Community – bewusst kein Markenlogo)
  community = anyOf(
    minus(anyOf(rrect(4, 8, 40, 34, 9), polygonInside({ { 10, 31 }, { 22, 31 }, { 8, 43 } })), rrect(26, 22, 62, 50, 10)),
    rrect(28, 24, 60, 48, 8), polygonInside({ { 46, 46 }, { 56, 46 }, { 58, 57 } })),
  -- Ablage mit Pfeil nach unten (Import)
  import = anyOf(stroke({ { 32, 4 }, { 32, 34 } }, 7), polygonInside({ { 18, 26 }, { 46, 26 }, { 32, 42 } }),
    stroke({ { 7, 38 }, { 7, 56 }, { 57, 56 }, { 57, 38 } }, 7)),
  -- Stift (Feedback)
  feedback = anyOf(polygonInside({ { 44, 6 }, { 58, 20 }, { 22, 56 }, { 8, 42 } }),
    polygonInside({ { 8, 46 }, { 18, 56 }, { 4, 60 } })),
  -- Schieberegler (Einrichtung)
  sliders = anyOf(stroke({ { 6, 14 }, { 58, 14 } }, 4), disc(22, 14, 7),
    stroke({ { 6, 32 }, { 58, 32 } }, 4), disc(44, 32, 7),
    stroke({ { 6, 50 }, { 58, 50 } }, 4), disc(16, 50, 7)),
  -- Zahnrad (Rückfall für andere Aktionen)
  gear = function(px, py)
    local dx, dy = px - 32, py - 32
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 9 then return false end
    if d <= 20 then return true end
    local a = math.atan2(dy, dx)
    local tooth = (math.cos(a * 8) > 0.35)
    return tooth and d <= 28
  end,
}
for name, shape in pairs(ICONS) do writeTGA(dir .. "icon_" .. name .. ".tga", shape) end

-- Weicher Schatten für 9-Slice (Ecken 24 px): innen gleichmäßig, zum Rand ausklingend
writeTGA(dir .. "shadow.tga", nil, function(x, y)
  local inset = 24
  local px, py = x + 0.5, y + 0.5
  local dx = math.max(inset - px, 0, px - (SIZE - inset))
  local dy = math.max(inset - py, 0, py - (SIZE - inset))
  local d = math.sqrt(dx * dx + dy * dy) / inset
  if d >= 1 then return 0 end
  local a = (1 - d) * (1 - d)
  return math.floor(a * 255 + 0.5)
end)

-- Verlauf für Ausblendkanten: oben deckend, unten durchsichtig (weich, kein Knick)
writeTGA(dir .. "fade.tga", nil, function(_, y)
  local t = (y + 0.5) / SIZE
  local a = (1 - t) * (1 - t) * (3 - 2 * (1 - t)) -- smoothstep
  return math.floor(a * 255 + 0.5)
end)

-- Eckmaske (Routenkarte): deckend außerhalb eines Viertelkreises → runde Ecken auf Kacheln
writeTGA(dir .. "corner.tga", function(px, py)
  local dx, dy = px - SIZE, py - SIZE
  return dx * dx + dy * dy > SIZE * SIZE
end)
