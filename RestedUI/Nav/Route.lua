local ADDON, ns = ...

-- Flugpunkt-Routing (rein): laufen oder über bekannte Flugpunkte fliegen,
-- plus Vorschlag „unbekannten Flugpunkt unterwegs lernen“.
local Route = {}
ns.Route = Route

Route.DEFAULTS = {
  minSaveSec = 60,       -- Fliegen muss mindestens so viel sparen …
  minSaveFactor = 0.25,  -- … und mindestens diesen Anteil der Laufzeit
  learnRadius = 150,     -- yd Abstand des unbekannten Flugpunkts zur Laufstrecke
  learnMaxDetourSec = 60,
  flyOverheadSec = 20,   -- Ansprechen, Aufsteigen, Landen
  walkFactor = 1.3,      -- Fußwege sind länger als die Luftlinie (Berge, Tore, Brücken)
  atFlightMasterRadius = 40, -- yd: steht schon am Flugmeister → jede Ersparnis zählt
  hearthSec = 20,        -- Ruhestein: 10 s Zauber + Ankommen
  hearthMinRoute = 120,  -- s: kürzere Wege nie per Ruhestein (der Guide-Schritt gilt dann später)
  hearthSaveFactor = 0.4, -- ohne Guide-Schritt: Ruhestein muss so viel der Reisezeit sparen …
  hearthMinSave = 120,    -- … und mindestens so viele Sekunden
}

local function opt(opts, key)
  return (opts and opts[key]) or Route.DEFAULTS[key]
end

local function dist(a, b) return ns.Geo.Distance(a.wx, a.wy, b.wx, b.wy) end

local function walkOnly(player, target, speed)
  local d = (player and target) and dist(player, target) or 0
  local sec = (speed and speed > 0) and d / speed or nil
  return { mode = "walk", total = sec, direct = sec, legs = { { kind = "walk", from = player, to = target } } }
end

-- Unbekannter Flugpunkt nahe der Strecke a→b mit kleinem Umweg
local function findLearn(a, b, nodes, speed, opts)
  local best, bestDetour
  for _, n in ipairs(nodes) do
    if not n.known and n.instance == a.instance then
      local off = ns.Geo.PointSegmentDistance(n.wx, n.wy, a.wx, a.wy, b.wx, b.wy)
      if off <= opt(opts, "learnRadius") then
        local detour = (dist(a, n) + dist(n, b) - dist(a, b)) / speed
        if detour <= opt(opts, "learnMaxDetourSec") and (not bestDetour or detour < bestDetour) then
          best, bestDetour = n, detour
        end
      end
    end
  end
  return best
end

-- Insel (z. B. Teldrassils Krone), auf der ein Punkt liegt
local function islandOf(p, islands)
  for _, isl in ipairs(islands or {}) do
    if isl.instance == p.instance and ns.Geo.InPolygon(p.wx, p.wy, isl.poly) then return isl end
  end
  return nil
end

-- Fußweg a→b: direkt, oder über das Portal, wenn nur einer der beiden Punkte auf einer Insel liegt.
-- Rückgabe: Abschnitte, Laufzeit (Luftlinie), feste Zeit (Portal); nil, wenn zu Fuß nicht erreichbar.
local function walkPath(a, b, speed, islands)
  local ia, ib = islandOf(a, islands), islandOf(b, islands)
  if ia == ib then return { { kind = "walk", from = a, to = b } }, dist(a, b) / speed, 0 end
  if ia and ib then return nil end
  local p = (ia or ib).portal
  local from, to = p.outside, p.inside
  if ia then from, to = p.inside, p.outside end
  return {
    { kind = "walk", from = a, to = from },
    { kind = p.kind, from = from, to = to, sec = p.sec, name = to.name },
    { kind = "walk", from = to, to = b },
  }, (dist(a, from) + dist(to, b)) / speed, p.sec
end

-- Laufen oder über bekannte Flugpunkte fliegen (gleicher Kontinent)
local function planLand(player, target, nodes, flightTime, speed, opts, islands)
  if not (player and target and speed and speed > 0) or player.instance ~= target.instance then
    return walkOnly(player, target, speed)
  end
  nodes = nodes or {}
  -- Vergleich mit geschätzten echten Fußwegen (Luftlinie × walkFactor); total bleibt die Luftlinien-Zeit
  local walkF, overhead = opt(opts, "walkFactor"), opt(opts, "flyOverheadSec")
  local directLegs, directWalk, directFixed = walkPath(player, target, speed, islands)
  local direct = directLegs and (directWalk + directFixed) or math.huge
  local walkCost = directLegs and (directWalk * walkF + directFixed) or math.huge

  -- Startflugpunkt: bekannter Flugpunkt mit dem kürzesten Fußweg (ggf. über ein Portal) – oder ein
  -- unbekannter, an dem man gerade steht: ansprechen lernt ihn, im selben Gespräch geht der Flug los
  local origin, toOrigin
  local atRadius = opt(opts, "atFlightMasterRadius")
  for _, n in ipairs(nodes) do
    if (n.known or dist(player, n) <= atRadius) and n.instance == player.instance then
      local legs, w, fixed = walkPath(player, n, speed, islands)
      if legs then
        local cost = w * walkF + fixed
        if not toOrigin or cost < toOrigin.cost then
          origin, toOrigin = n, { legs = legs, cost = cost, sec = w + fixed, fixed = fixed }
        end
      end
    end
  end

  local best
  if origin then
    for _, n in ipairs(nodes) do
      if n.known and n ~= origin and n.instance == target.instance then
        local fly = flightTime(origin.id, n.id)
        local legs, w, fixed
        if fly then legs, w, fixed = walkPath(n, target, speed, islands) end
        if legs then
          local cost = toOrigin.cost + overhead + fly + w * walkF + fixed
          if not best or cost < best.cost then
            best = { node = n, fly = fly, cost = cost, landing = legs,
                     total = toOrigin.sec + overhead + fly + w + fixed }
          end
        end
      end
    end
  end

  -- Schwellen gegen Umwege zum Flugmeister; wer schon dort steht, fliegt, sobald es schneller ist
  local saved = best and (walkCost - best.cost) or 0
  local atOrigin = origin and dist(player, origin) <= opt(opts, "atFlightMasterRadius")
  if best and saved > 0 and (atOrigin
      or (saved >= opt(opts, "minSaveSec") and saved >= walkCost * opt(opts, "minSaveFactor"))) then
    local legs = {}
    for _, l in ipairs(toOrigin.legs) do legs[#legs + 1] = l end
    legs[#legs].node = origin
    legs[#legs + 1] = { kind = "fly", from = origin, to = best.node, sec = best.fly }
    for _, l in ipairs(best.landing) do legs[#legs + 1] = l end
    return {
      mode = "fly", total = best.total, direct = direct, legs = legs,
      learn = toOrigin.fixed == 0 and findLearn(player, origin, nodes, speed, opts) or nil,
    }
  end

  -- über ein Portal laufen
  if directLegs and #directLegs > 1 then
    return { mode = "transport", total = direct, direct = direct, legs = directLegs }
  end
  local r = walkOnly(player, target, speed)
  r.learn = findLearn(player, target, nodes, speed, opts)
  return r
end

-- Gesamtplanung. edges (optional, aus ns.Transports.Edges): Schiffe/Zeppeline/Tram;
-- islands (optional, aus ns.Transports.Islands): Gebiete, die man zu Fuß nur per Portal verlässt.
-- Anderer Kontinent → beste Kombination Land + Verkehrsmittel + Land; gleicher Kontinent →
-- Verkehrsmittel nur, wenn es mindestens minSaveSec schneller ist.
function Route.Plan(player, target, nodes, flightTime, speed, opts, edges, islands)
  local base = planLand(player, target, nodes, flightTime, speed, opts, islands)
  if not (edges and player and target and speed and speed > 0) then return base end
  local sameContinent = player.instance == target.instance
  local best = sameContinent and base or nil
  for _, e in ipairs(edges) do
    if e.from.instance == player.instance and e.to.instance == target.instance then
      local a = planLand(player, e.from, nodes, flightTime, speed, opts, islands)
      local b = planLand(e.to, target, nodes, flightTime, speed, opts, islands)
      if a.total and b.total then
        local total = a.total + e.sec + b.total
        local margin = (best == base and sameContinent) and opt(opts, "minSaveSec") or 0
        if not best or total < best.total - margin then
          local legs = {}
          for _, l in ipairs(a.legs) do legs[#legs + 1] = l end
          legs[#legs + 1] = { kind = e.kind, from = e.from, to = e.to, sec = e.sec, name = e.to.name }
          for _, l in ipairs(b.legs) do legs[#legs + 1] = l end
          best = { mode = "transport", total = total, direct = base.direct, legs = legs, learn = a.learn }
        end
      end
    end
  end
  return best or base
end

-- Ruhestein (wie Zygors Reiseplanung). h = { ready, name, point?, guide?, reserved? }:
-- guide = ein offener Guide-Schritt sagt „Ruhestein nach …“; point = gelernter Heimatort;
-- reserved = der Guide braucht den Ruhestein in den nächsten Schritten selbst.
-- Mit Guide-Schritt: Ruhestein, außer der bekannte Heimatort bringt nichts (dann gilt der Schritt später).
-- Ohne: nur mit bekanntem Heimatort, deutlich schneller und nicht reserviert.
function Route.Hearth(route, player, target, h, speed, opts)
  if not (route and h and h.ready and player and target) then return route end
  local cross = player.instance ~= target.instance and route.mode == "walk"
  local cur = cross and math.huge or route.total
  if not cur or cur < opt(opts, "hearthMinRoute") then return route end
  local hs, p = opt(opts, "hearthSec"), h.point
  local total, legs
  if p then
    if p.instance ~= target.instance or not (speed and speed > 0) then return route end
    total = hs + dist(p, target) / speed
    legs = { { kind = "hearth", from = player, to = p, sec = hs, name = h.name },
             { kind = "walk", from = p, to = target } }
  elseif h.guide then
    legs = { { kind = "hearth", from = player, sec = hs, name = h.name } }
  else
    return route
  end
  local take
  if h.guide then
    take = not total or total < cur
  else
    local saved = cur - total
    take = not h.reserved and saved >= opt(opts, "hearthMinSave") and saved >= cur * opt(opts, "hearthSaveFactor")
  end
  if not take then return route end
  return { mode = "hearth", total = total, direct = route.direct, legs = legs }
end
