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

-- Offizielles Discord-Symbol (Discord-Markenrichtlinien: unverändert, nur in Blurple/Schwarz/Weiß;
-- erlaubt, um auf einen Discord-Server hinzuweisen). Pfad aus dem offiziellen SVG (24×24, Quelle:
-- Simple Icons, discord.svg). Kleiner SVG-Pfad-Rasterer: M/m, L/l, H/h, V/v, C/c, A/a (Bögen hier nur
-- winzige Eckrundungen → als Gerade), Z/z; gefüllt nach gerade/ungerade (Augen sind Löcher).
local DISCORD = "M20.317 4.3698a19.7913 19.7913 0 00-4.8851-1.5152.0741.0741 0 00-.0785.0371c-.211.3753-.4447.8648-.6083 1.2495-1.8447-.2762-3.68-.2762-5.4868 0-.1636-.3933-.4058-.8742-.6177-1.2495a.077.077 0 00-.0785-.037 19.7363 19.7363 0 00-4.8852 1.515.0699.0699 0 00-.0321.0277C.5334 9.0458-.319 13.5799.0992 18.0578a.0824.0824 0 00.0312.0561c2.0528 1.5076 4.0413 2.4228 5.9929 3.0294a.0777.0777 0 00.0842-.0276c.4616-.6304.8731-1.2952 1.226-1.9942a.076.076 0 00-.0416-.1057c-.6528-.2476-1.2743-.5495-1.8722-.8923a.077.077 0 01-.0076-.1277c.1258-.0943.2517-.1923.3718-.2914a.0743.0743 0 01.0776-.0105c3.9278 1.7933 8.18 1.7933 12.0614 0a.0739.0739 0 01.0785.0095c.1202.099.246.1981.3728.2924a.077.077 0 01-.0066.1276 12.2986 12.2986 0 01-1.873.8914.0766.0766 0 00-.0407.1067c.3604.698.7719 1.3628 1.225 1.9932a.076.076 0 00.0842.0286c1.961-.6067 3.9495-1.5219 6.0023-3.0294a.077.077 0 00.0313-.0552c.5004-5.177-.8382-9.6739-3.5485-13.6604a.061.061 0 00-.0312-.0286zM8.02 15.3312c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9555-2.4189 2.157-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.9555 2.4189-2.1569 2.4189zm7.9748 0c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9554-2.4189 2.1569-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.946 2.4189-2.1568 2.4189Z"

local function svgPolys(d)
  -- Zahlen und Befehle lesen (kompakte Schreibweise: „-.0785.0371“, Bogen-Flags „00“)
  local pos, n = 1, #d
  local function skip() while pos <= n and d:sub(pos, pos):match("[%s,]") do pos = pos + 1 end end
  local function num()
    skip()
    local s, e = d:find("^[%+%-]?%d*%.?%d+", pos)
    if not s then s, e = d:find("^[%+%-]?%d+%.?", pos) end
    local v = tonumber(d:sub(s, e)); pos = e + 1
    return v
  end
  local function flag() skip(); local c = d:sub(pos, pos); pos = pos + 1; return tonumber(c) end
  local polys, poly = {}, nil
  local cx, cy, sx, sy = 0, 0, 0, 0
  local function lineTo(x, y) poly[#poly + 1] = { x, y }; cx, cy = x, y end
  local cmd
  while true do
    skip()
    if pos > n then break end
    local c = d:sub(pos, pos)
    if c:match("%a") then cmd = c; pos = pos + 1 end
    local rel = cmd == cmd:lower()
    local C = cmd:upper()
    local ox, oy = rel and cx or 0, rel and cy or 0
    if C == "M" then
      local x, y = num() + ox, num() + oy
      poly = { { x, y } }; polys[#polys + 1] = poly
      cx, cy, sx, sy = x, y, x, y
      cmd = rel and "l" or "L"
    elseif C == "L" then lineTo(num() + ox, num() + oy)
    elseif C == "H" then lineTo(num() + ox, cy)
    elseif C == "V" then lineTo(cx, num() + oy)
    elseif C == "C" then
      local x1, y1, x2, y2 = num() + ox, num() + oy, num() + ox, num() + oy
      local x, y = num() + ox, num() + oy
      local x0, y0 = cx, cy
      for i = 1, 16 do
        local t = i / 16; local u = 1 - t
        lineTo(u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x,
               u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y)
      end
    elseif C == "A" then
      num(); num(); num(); flag(); flag()
      lineTo(num() + ox, num() + oy)
    elseif C == "Z" then
      cx, cy = sx, sy
    else
      error("SVG-Befehl nicht unterstützt: " .. tostring(cmd))
    end
  end
  return polys
end

local function svgShape(d, viewSize, pad)
  local polys = svgPolys(d)
  local scale = (SIZE - 2 * pad) / viewSize
  for _, p in ipairs(polys) do
    for _, v in ipairs(p) do v[1], v[2] = pad + v[1] * scale, pad + v[2] * scale end
  end
  return function(px, py)
    local inside = false
    for _, poly in ipairs(polys) do
      local j = #poly
      for i = 1, #poly do
        local xi, yi, xj, yj = poly[i][1], poly[i][2], poly[j][1], poly[j][2]
        if ((yi > py) ~= (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi) + xi) then inside = not inside end
        j = i
      end
    end
    return inside
  end
end
writeTGA(dir .. "icon_discord.tga", svgShape(DISCORD, 24, 2))

-- Weicher Lichtschein für farbige Kacheln (wie dot, aber größer auslaufend)
writeTGA(dir .. "glow.tga", nil, function(x, y)
  local dx, dy = x + 0.5 - SIZE / 2, y + 0.5 - SIZE / 2
  local d = math.sqrt(dx * dx + dy * dy) / (SIZE / 2)
  if d >= 1 then return 0 end
  local a = (1 - d) * (1 - d)
  return math.floor(a * 255 + 0.5)
end)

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
