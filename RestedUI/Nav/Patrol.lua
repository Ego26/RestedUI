local ADDON, ns = ...

-- Laufwege herumlaufender NPCs (Nutzerwunsch, Spieltest Desolace: „Superverkaufomat 680“ stand nicht am Fundort).
-- Daten aus Questie (Adapter/Questie: NpcRoute). Ein Laufweg: { id, instance, closed, points = { {wx, wy}, … } }.
-- Wo der NPC gerade ist, verrät das Spiel nicht – nur dass er zu sehen ist (Ziel, Maus, Namensplakette).
local P = {}
ns.Patrol = P

P.STEP = 12 -- yd: an einem Wegpunkt angekommen → der Pfeil zeigt zum nächsten
local NPC_KINDS = { accept = true, turnin = true, talk = true }

local function dist(a, b) return ns.Geo.Distance(a.wx, a.wy, b.wx, b.wy) end

-- nächster Wegpunkt zum Spieler: Index, Entfernung (nil: andere Welt)
function P.Nearest(route, pt)
  if not (route and route.points and pt and pt.wx and pt.instance == route.instance) then return nil end
  local best, bd
  for i, p in ipairs(route.points) do
    local d = dist(p, pt)
    if not bd or d < bd then best, bd = i, d end
  end
  return best, bd
end

-- kürzester Abstand zum Weg (zu einem Abschnitt, nicht nur zu den Punkten)
function P.Dist(route, pt)
  if not (route and route.points and route.points[1] and pt and pt.wx and pt.instance == route.instance) then
    return nil
  end
  local pts, best = route.points, math.huge
  local n = #pts
  local last = route.closed and n or n - 1
  if n == 1 then return dist(pts[1], pt) end
  for i = 1, last do
    local a, b = pts[i], pts[i % n + 1]
    local dx, dy = b.wx - a.wx, b.wy - a.wy
    local len = dx * dx + dy * dy
    local t = len > 0 and math.max(0, math.min(1, ((pt.wx - a.wx) * dx + (pt.wy - a.wy) * dy) / len)) or 0
    local d = ns.Geo.Distance(pt.wx, pt.wy, a.wx + t * dx, a.wy + t * dy)
    if d < best then best = d end
  end
  return best
end

-- nächster Wegpunkt in Laufrichtung dir (1/-1): Runde läuft rum, offener Weg kehrt am Ende um
function P.Next(route, idx, dir)
  local n = #route.points
  if route.closed then return (idx - 1 + dir) % n + 1, dir end
  local nx = idx + dir
  if nx < 1 or nx > n then dir = -dir; nx = idx + dir end
  return nx, dir
end

-- Abschnitte für die Karte
function P.Segments(route)
  local out = {}
  local pts = route and route.points
  if not pts then return out end
  local n = #pts
  for i = 1, (route.closed and n or n - 1) do
    local a, b = pts[i], pts[i % n + 1]
    if a ~= b then out[#out + 1] = { inst = route.instance, ax = a.wx, ay = a.wy, bx = b.wx, by = b.wy } end
  end
  return out
end

function P.IdFromGUID(guid)
  if type(guid) ~= "string" then return nil end
  -- „Creature-0-5250-1-27-11059-0000ABCDEF“: Art, vier Felder, NPC-Nummer
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

-- ist der NPC zu sehen? unitGUID: Funktion wie UnitGUID
local UNITS = { "target", "mouseover", "npc", "focus" }
for i = 1, 40 do UNITS[#UNITS + 1] = "nameplate" .. i end
function P.Sighted(id, unitGUID)
  if not (id and unitGUID) then return false end
  for _, u in ipairs(UNITS) do
    local ok, g = pcall(unitGUID, u)
    if ok and g and P.IdFromGUID(g) == id then return true end
  end
  return false
end

function P.Hint(wanders, sighted)
  if sighted then return ns.L.PATROL_SIGHTED end
  if wanders then return ns.L.PATROL_WANDERS end
  return nil
end

-- Laufwege der NPCs, mit denen man in den Schritten sprechen muss (je NPC einmal)
function P.StepRoutes(steps, npcOf, routeOf)
  local out, seen = {}, {}
  for _, s in ipairs(steps or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if NPC_KINDS[t.kind] and not (t.completed or t.skipped) then
        local id = npcOf(t)
        if id and not seen[id] then
          seen[id] = true
          local r = routeOf(id)
          if r then out[#out + 1] = r end
        end
      end
    end
  end
  return out
end

-- Spiel ----------------------------------------------------------------------------------------

function P.Enabled()
  return not (ns.db and ns.db.nav and ns.db.nav.patrols == false)
end

local function routeOf(id)
  local Q = ns.QuestieData
  return Q and Q.NpcRoute and Q:NpcRoute(id) or nil
end

local function npcOf(task)
  local Q = ns.QuestieData
  return Q and Q.GetTaskNpc and (Q:GetTaskNpc(task)) or nil
end

-- Laufwege der aktiven Schritte (für Karte und Pfeil)
function P:StepList()
  if not (P.Enabled() and ns.Adapter and ns.Adapter.GetActiveSteps) then return {} end
  local ok, steps = pcall(ns.Adapter.GetActiveSteps, ns.Adapter)
  if not ok then return {} end
  return P.StepRoutes(steps, npcOf, routeOf)
end

-- alle zu zeichnenden Laufwege: laufende Besorgung („Hin“) und NPCs der aktiven Schritte
function P:All()
  if not P.Enabled() then return {} end
  local out, seen = {}, {}
  local e = ns.Departure and ns.Departure.errand
  if e and e.route then out[1] = e.route; seen[e.route.id] = true end
  for _, r in ipairs(self:StepList()) do
    if not seen[r.id] then seen[r.id] = true; out[#out + 1] = r end
  end
  return out
end

function P:Signature()
  local parts = {}
  for _, r in ipairs(self:All()) do parts[#parts + 1] = tostring(r.id) end
  return table.concat(parts, ",")
end

-- Hinweis am Pfeil zum Schritt-Ziel: „läuft herum“ / „in Sichtweite“ (nur wenn der NPC dieses Schritts herumläuft)
function P:GoalHint(step)
  if not (step and P.Enabled()) then return nil end
  local list = P.StepRoutes({ step }, npcOf, routeOf)
  if not list[1] then return nil end
  for _, r in ipairs(list) do
    if P.Sighted(r.id, UnitGUID) then return P.Hint(true, true) end
  end
  return P.Hint(true, false)
end
