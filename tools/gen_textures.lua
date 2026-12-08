-- Erzeugt weiße, kantengeglättete Formen als 64x64-TGA (Typ 2, 32 Bit BGRA).
-- Aufruf aus dem Repo-Root:  luajit tools/gen_textures.lua
local SIZE = 64
local SS = 4 -- Supersampling pro Achse
-- Symbole in festen Pixelgrößen (W.ICON_PX, W.SetIcon zeigt sie 1:1), jeweils eigens gerastert statt verkleinert
local ICON_SIZES = { { 64, 4, "" }, { 32, 8, "_32" }, { 24, 8, "_24" }, { 20, 12, "_20" }, { 16, 16, "_16" },
  { 14, 16, "_14" }, { 12, 16, "_12" } }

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
for _, r in ipairs({ 14, 12, 10, 9 }) do
  writeTGA(dir .. "r" .. r .. ".tga", function(px, py) return roundedRectInside(px, py, r) end)
end
-- Umrisslinie zu r10 (Karten): nur der runde Rand, 2 Texel breit. Liegt unter der Füllung, die 1 Pixel einrückt –
-- bei voller Deckkraft wie bisher, bei durchsichtiger Karte bleibt eine klare Linie (Spieltest Deckkraft 40 %)
local OUTLINE = 2
local function insetInside(px, py, r, d)
  local x, y = px - d, py - d
  if x < 0 or y < 0 or x > SIZE - 2 * d or y > SIZE - 2 * d then return false end
  local rr, s = r - d, SIZE - 2 * d
  local cx = (x < rr) and rr or ((x > s - rr) and (s - rr) or x)
  local cy = (y < rr) and rr or ((y > s - rr) and (s - rr) or y)
  local dx, dy = x - cx, y - cy
  return dx * dx + dy * dy <= rr * rr
end
writeTGA(dir .. "r10o.tga", function(px, py)
  return roundedRectInside(px, py, 10) and not insetInside(px, py, 10, OUTLINE)
end)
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

-- Aufgaben- und Aktions-Symbole (Spieltest: „vernünftige Icons, keine billig wirkenden“): Phosphor Icons,
-- gefüllte Variante (MIT-Lizenz, tools/icons/phosphor/LICENSE), weiß gerastert und im Spiel eingefärbt.
-- Kleiner SVG-Pfad-Rasterer: M/m, L/l, H/h, V/v, C/c, S/s, A/a (Bögen nach SVG-Spezifikation F.6.5), Z/z.

-- Bogen in Endpunkt-Schreibweise → Punkte (SVG 1.1, Anhang F.6.5/F.6.6)
local function arcPoints(x1, y1, rx, ry, phi, fa, fs, x2, y2)
  if rx == 0 or ry == 0 then return { { x2, y2 } } end
  rx, ry = math.abs(rx), math.abs(ry)
  local cp, sp = math.cos(math.rad(phi)), math.sin(math.rad(phi))
  local dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
  local x1p, y1p = cp * dx + sp * dy, -sp * dx + cp * dy
  local lam = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
  if lam > 1 then local s = math.sqrt(lam); rx, ry = rx * s, ry * s end
  local num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
  local den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
  local co = math.sqrt(math.max(0, num / den)) * ((fa == fs) and -1 or 1)
  local cxp, cyp = co * rx * y1p / ry, -co * ry * x1p / rx
  local cx, cy = cp * cxp - sp * cyp + (x1 + x2) / 2, sp * cxp + cp * cyp + (y1 + y2) / 2
  local function ang(ux, uy, vx, vy)
    local a = math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
    return a
  end
  local t1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
  local dt = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
  if fs == 0 and dt > 0 then dt = dt - 2 * math.pi elseif fs == 1 and dt < 0 then dt = dt + 2 * math.pi end
  local n = math.max(4, math.ceil(math.abs(dt) / (math.pi / 24)))
  local pts = {}
  for i = 1, n do
    local t = t1 + dt * i / n
    local ex, ey = rx * math.cos(t), ry * math.sin(t)
    pts[i] = { cp * ex - sp * ey + cx, sp * ex + cp * ey + cy }
  end
  return pts
end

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
  local lcx, lcy -- letzter Kontrollpunkt einer Kurve (für S)
  local function lineTo(x, y) poly[#poly + 1] = { x, y }; cx, cy = x, y end
  local function cubic(x1, y1, x2, y2, x, y)
    local x0, y0 = cx, cy
    for i = 1, 16 do
      local t = i / 16; local u = 1 - t
      lineTo(u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x,
             u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y)
    end
    lcx, lcy = x2, y2
  end
  local cmd
  while true do
    skip()
    if pos > n then break end
    local c = d:sub(pos, pos)
    if c:match("%a") then cmd = c; pos = pos + 1 end
    local rel = cmd == cmd:lower()
    local C = cmd:upper()
    local ox, oy = rel and cx or 0, rel and cy or 0
    if C ~= "C" and C ~= "S" then lcx, lcy = nil, nil end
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
      cubic(x1, y1, x2, y2, num() + ox, num() + oy)
    elseif C == "S" then
      local x1, y1 = cx, cy
      if lcx then x1, y1 = 2 * cx - lcx, 2 * cy - lcy end
      local x2, y2 = num() + ox, num() + oy
      cubic(x1, y1, x2, y2, num() + ox, num() + oy)
    elseif C == "A" then
      local rx, ry, phi, fa, fs = num(), num(), num(), flag(), flag()
      local x, y = num() + ox, num() + oy
      for _, p in ipairs(arcPoints(cx, cy, rx, ry, phi, fa, fs, x, y)) do lineTo(p[1], p[2]) end
      cx, cy = x, y
    elseif C == "Z" then
      cx, cy = sx, sy
    else
      error("SVG-Befehl nicht unterstützt: " .. tostring(cmd))
    end
  end
  return polys
end

-- rule: "evenodd" (Discord: Augen sind Löcher) oder "nonzero" (SVG-Standard, Phosphor)
-- outerOnly: nur der erste Umriss (gefüllte Silhouette ohne innere Linien – z. B. Schwert, das bei
-- 12–14 px sonst mit seiner Rille verschwimmt)
local function svgShape(d, viewSize, pad, rule, outerOnly)
  local polys = svgPolys(d)
  if outerOnly then polys = { polys[1] } end
  local scale = (SIZE - 2 * pad) / viewSize
  for _, p in ipairs(polys) do
    for _, v in ipairs(p) do v[1], v[2] = pad + v[1] * scale, pad + v[2] * scale end
  end
  return function(px, py)
    local wind, inside = 0, false
    for _, poly in ipairs(polys) do
      local j = #poly
      for i = 1, #poly do
        local xi, yi, xj, yj = poly[i][1], poly[i][2], poly[j][1], poly[j][2]
        if ((yi > py) ~= (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi) + xi) then
          inside = not inside
          wind = wind + ((yj > yi) and 1 or -1)
        end
        j = i
      end
    end
    if rule == "nonzero" then return wind ~= 0 end
    return inside
  end
end

-- Kleine Symbole schärfen wie Spielschriften (Spieltest: 1:1 wirkten sie noch weich; im Bildvergleich gewählt:
-- 16 px mit harten Kanten): Kantenpixel, die fast voll oder fast leer sind, ganz voll bzw. leer; nur echte
-- Halbtöne bleiben. Ab 32 px unverändert.
local function crisp(inside)
  return function(x, y)
    local a = coverage(inside, x, y)
    if SIZE >= 32 then return a end
    local c = (a / 255 - 0.5) * 2.2 + 0.5 -- Vergleich „E“: harte Kanten
    return math.floor(math.max(0, math.min(1, c)) * 255 + 0.5)
  end
end

local ICONS = {
  talk = "chat-circle-dots", kill = "sword:outer", collect = "backpack", fly = "bird", hearth = "house",
  ["goto"] = "map-pin", vendor = "coins", train = "book-open", xp = "star", interact = "hand-pointing",
  done = "check-fat",
  -- Pfeil unterwegs und Weg-Hinweise im Kartentooltip (Zeppelin: Phosphor hat kein Luftschiff)
  tram = "train", ship = "boat", zeppelin = "airplane",
  -- Aktionskacheln im Optionsfenster
  community = "users-three", import = "download-simple", feedback = "pencil-simple",
  sliders = "sliders-horizontal", gear = "gear-six",
  -- „Bevor du gehst“: Reparieren, Essen und Trinken, Munition, Aufbruch
  repair = "hammer", food = "fork-knife", ammo = "crosshair-simple", leave = "sign-out",
}
for name, spec in pairs(ICONS) do
  local file, mode = spec:match("^([^:]+):?(.*)$")
  local f = assert(io.open("tools/icons/phosphor/" .. file .. "-fill.svg", "rb"))
  local svg = f:read("*a"); f:close()
  local d = assert(svg:match('<path d="([^"]+)"'), file)
  for _, v in ipairs(ICON_SIZES) do
    SIZE, SS = v[1], v[2]
    writeTGA(dir .. "icon_" .. name .. v[3] .. ".tga", nil,
      crisp(svgShape(d, 256, 3 * SIZE / 64, "nonzero", mode == "outer")))
  end
end
SIZE, SS = 64, 4

-- Winkel ▾ hinter dem Fenstertitel (Guide-Auswahl, Nutzer-Kommentar): kräftiges „V“, Spitze unten
local function caretInside(px, py)
  local k = SIZE / 64
  local w = 3.6 * k
  local function seg(ax, ay, bx, by)
    ax, ay, bx, by = ax * k, ay * k, bx * k, by * k
    local dx, dy = bx - ax, by - ay
    local t = math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    local cx, cy = ax + t * dx - px, ay + t * dy - py
    return cx * cx + cy * cy <= w * w
  end
  return seg(16, 22, 32, 38) or seg(32, 38, 48, 22)
end
for _, v in ipairs(ICON_SIZES) do
  SIZE, SS = v[1], v[2]
  writeTGA(dir .. "icon_caret" .. v[3] .. ".tga", nil, crisp(caretInside))
end
SIZE, SS = 64, 4

-- Kreis für Kartennadeln (Schrittnummern) in festen Pixelgrößen (Spieltest: der verkleinerte 64er-Kreis
-- war auf der Weltkarte pixelig)
-- halber Pixel Luft zum Rand, damit die Kante in jeder Größe geglättet ist
local function discInside(px, py)
  local c, r = SIZE / 2, SIZE / 2 - 0.5
  local dx, dy = px - c, py - c
  return dx * dx + dy * dy <= r * r
end
for _, v in ipairs(ICON_SIZES) do
  SIZE, SS = v[1], v[2]
  writeTGA(dir .. "icon_disc" .. v[3] .. ".tga", discInside)
end
SIZE, SS = 64, 4

-- Offizielles Discord-Symbol (Discord-Markenrichtlinien: unverändert, nur in Blurple/Schwarz/Weiß;
-- erlaubt, um auf einen Discord-Server hinzuweisen). Pfad aus dem offiziellen SVG (24×24, Quelle:
-- Simple Icons, discord.svg); gefüllt nach gerade/ungerade (Augen sind Löcher).
local DISCORD = "M20.317 4.3698a19.7913 19.7913 0 00-4.8851-1.5152.0741.0741 0 00-.0785.0371c-.211.3753-.4447.8648-.6083 1.2495-1.8447-.2762-3.68-.2762-5.4868 0-.1636-.3933-.4058-.8742-.6177-1.2495a.077.077 0 00-.0785-.037 19.7363 19.7363 0 00-4.8852 1.515.0699.0699 0 00-.0321.0277C.5334 9.0458-.319 13.5799.0992 18.0578a.0824.0824 0 00.0312.0561c2.0528 1.5076 4.0413 2.4228 5.9929 3.0294a.0777.0777 0 00.0842-.0276c.4616-.6304.8731-1.2952 1.226-1.9942a.076.076 0 00-.0416-.1057c-.6528-.2476-1.2743-.5495-1.8722-.8923a.077.077 0 01-.0076-.1277c.1258-.0943.2517-.1923.3718-.2914a.0743.0743 0 01.0776-.0105c3.9278 1.7933 8.18 1.7933 12.0614 0a.0739.0739 0 01.0785.0095c.1202.099.246.1981.3728.2924a.077.077 0 01-.0066.1276 12.2986 12.2986 0 01-1.873.8914.0766.0766 0 00-.0407.1067c.3604.698.7719 1.3628 1.225 1.9932a.076.076 0 00.0842.0286c1.961-.6067 3.9495-1.5219 6.0023-3.0294a.077.077 0 00.0313-.0552c.5004-5.177-.8382-9.6739-3.5485-13.6604a.061.061 0 00-.0312-.0286zM8.02 15.3312c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9555-2.4189 2.157-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.9555 2.4189-2.1569 2.4189zm7.9748 0c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9554-2.4189 2.1569-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.946 2.4189-2.1568 2.4189Z"
for _, v in ipairs(ICON_SIZES) do
  SIZE, SS = v[1], v[2]
  writeTGA(dir .. "icon_discord" .. v[3] .. ".tga", svgShape(DISCORD, 24, 2 * SIZE / 64, "evenodd"))
end
SIZE, SS = 64, 4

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

-- Routenlinie (Karten): quer weich auslaufend, längs gleichmäßig. Linien legen die Textur waagrecht
-- auf die Strecke (Länge = x, Dicke = y); deckender Kern ≈ 1/1.6 der Breite (LINE_SOFT in MapOverlay).
writeTGA(dir .. "line.tga", nil, function(_, y)
  local d = math.abs((y + 0.5) / SIZE - 0.5) -- 0 Mitte … 0.5 Rand
  local inner, outer = 0.2, 0.5
  if d <= inner then return 255 end
  local t = (outer - d) / (outer - inner)
  return math.floor(t * t * (3 - 2 * t) * 255 + 0.5)
end)
