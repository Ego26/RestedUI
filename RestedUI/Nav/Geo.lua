local ADDON, ns = ...

-- Reine Geometrie und Formate für die Navigation (Weltkoordinaten in Yards).
local Geo = {}
ns.Geo = Geo

local YARD_TO_M = 0.9144

function Geo.Distance(ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  return math.sqrt(dx * dx + dy * dy)
end

-- Geheime Werte (Forever-Client, z. B. GetUnitSpeed im Kampf) darf ein Addon weder vergleichen
-- noch verrechnen – sonst bricht der Aufruf ab. Lesbar → Wert, geheim → nil.
function Geo.Readable(v)
  if v ~= nil and issecretvalue and issecretvalue(v) then return nil end
  return v
end

-- Punkte aus HereBeDragons, immer mit allen drei Werten (nie „hbd and hbd:…()“ –
-- das kürzt auf einen Rückgabewert)
-- Im Kampf macht Forever die Position geheim: dann gilt die letzte lesbare (stale = true), damit Pfeil,
-- Linie und Ringe nicht verschwinden. Gar keine Position (Instanz o. Ä.) bleibt „keine“.
local lastPoint
function Geo.PlayerPoint(hbd)
  if not hbd then return nil end
  local x, y, inst = hbd:GetPlayerWorldPosition()
  local secret = issecretvalue and ((x ~= nil and issecretvalue(x)) or (y ~= nil and issecretvalue(y))
    or (inst ~= nil and issecretvalue(inst)))
  if secret then
    if not lastPoint then return nil end
    return { wx = lastPoint.wx, wy = lastPoint.wy, instance = lastPoint.instance, stale = true }
  end
  if x and y then
    lastPoint = { wx = x, wy = y, instance = inst }
    return { wx = x, wy = y, instance = inst }
  end
end

-- Laufgeschwindigkeit (Yards/s); geheim → letzte lesbare
local lastSpeed
function Geo.PlayerSpeed()
  local _, run = GetUnitSpeed("player")
  run = Geo.Readable(run)
  if run then lastSpeed = run end
  return lastSpeed
end

-- Blickrichtung; geheim oder unbekannt → nil
function Geo.PlayerFacing()
  return GetPlayerFacing and Geo.Readable(GetPlayerFacing()) or nil
end

function Geo.ZonePoint(hbd, map, x, y)
  if not (hbd and map and x and y) then return nil end
  local wx, wy, inst = hbd:GetWorldCoordinatesFromZone(x, y, map)
  if wx and wy then return { wx = wx, wy = wy, instance = inst } end
end

function Geo.ETA(yards, speed)
  if not (speed and speed > 0) then return nil end
  return yards / speed
end

-- Entfernungseinheit nach Spielsprache: deutsches Spiel in Metern, sonst Yards
function Geo.Unit()
  return (GetLocale and GetLocale() == "deDE") and "m" or "yd"
end

function Geo.FormatDistance(yards, unit)
  if unit == "m" then
    return string.format("%d m", math.floor(yards * YARD_TO_M + 0.5))
  end
  return string.format("%d yd", math.floor(yards + 0.5))
end

function Geo.FormatTime(sec)
  if not sec then return nil end
  sec = math.floor(sec + 0.5)
  if sec < 60 then return sec .. " s" end
  local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
  return string.format("%d:%02d", m, s)
end

function Geo.PointSegmentDistance(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local len2 = dx * dx + dy * dy
  if len2 == 0 then return Geo.Distance(px, py, ax, ay) end
  local t = math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2))
  return Geo.Distance(px, py, ax + t * dx, ay + t * dy)
end

-- Punkt im Vieleck (Strahlverfahren); poly = { {x, y}, ... }
function Geo.InPolygon(x, y, poly)
  local inside, n = false, #poly
  local j = n
  for i = 1, n do
    local xi, yi, xj, yj = poly[i][1], poly[i][2], poly[j][1], poly[j][2]
    if (yi > y) ~= (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi then inside = not inside end
    j = i
  end
  return inside
end

-- Weltpunkt → Versatz zur Minimap-Mitte in Pixeln (gleiche Rechnung wie HereBeDragons-Pins:
-- Abstand Spieler−Punkt, bei drehender Minimap um die Blickrichtung gedreht, durch den Radius)
function Geo.MinimapOffset(px, py, wx, wy, radius, halfW, halfH, rotate, facing)
  local xd, yd = px - wx, py - wy
  if rotate then
    local s, c = math.sin(facing or 0), math.cos(facing or 0)
    xd, yd = xd * c - yd * s, xd * s + yd * c
  end
  return xd / radius * halfW, -(yd / radius) * halfH
end

-- Strecke A–B auf den Kreis (Mitte c, Radius r) kürzen; nil, wenn sie ihn nicht berührt
function Geo.ClipSegment(ax, ay, bx, by, cx, cy, r)
  local dx, dy = bx - ax, by - ay
  local fx, fy = ax - cx, ay - cy
  local a = dx * dx + dy * dy
  local c = fx * fx + fy * fy - r * r
  if a == 0 then
    if c <= 0 then return ax, ay, bx, by end
    return nil
  end
  local b = 2 * (fx * dx + fy * dy)
  local disc = b * b - 4 * a * c
  if disc < 0 then return nil end
  local s = math.sqrt(disc)
  local t1, t2 = (-b - s) / (2 * a), (-b + s) / (2 * a)
  local lo, hi = math.max(0, t1), math.min(1, t2)
  if lo > hi then return nil end
  return ax + dx * lo, ay + dy * lo, ax + dx * hi, ay + dy * hi
end

-- Gleichmäßige Punkte von A nach B (ohne A, mit B)
function Geo.Dots(ax, ay, bx, by, spacing)
  local len = Geo.Distance(ax, ay, bx, by)
  local out = {}
  if len <= 0 or spacing <= 0 then return out end
  local n = math.max(1, math.floor(len / spacing + 0.5))
  for i = 1, n do
    local t = i / n
    out[#out + 1] = { x = ax + (bx - ax) * t, y = ay + (by - ay) * t }
  end
  return out
end

function Geo.Nearest(points, px, py)
  local best, bestD
  for _, p in ipairs(points) do
    local d = Geo.Distance(px, py, p.x, p.y)
    if not bestD or d < bestD then best, bestD = p, d end
  end
  return best, bestD
end

-- Lage des Ziels zum Spieler: "ok", "otherContinent" oder "none"
function Geo.Relative(target, player)
  if not (target and player and target.wx and player.wx) then return "none" end
  if target.instance ~= player.instance then return "otherContinent" end
  return "ok"
end
