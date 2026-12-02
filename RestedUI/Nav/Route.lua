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

-- Laufen oder über bekannte Flugpunkte fliegen (gleicher Kontinent)
local function planLand(player, target, nodes, flightTime, speed, opts)
  if not (player and target and speed and speed > 0) or player.instance ~= target.instance then
    return walkOnly(player, target, speed)
  end
  nodes = nodes or {}
  local direct = dist(player, target) / speed

  -- Startflugpunkt: nächster bekannter auf diesem Kontinent
  local origin, originD
  for _, n in ipairs(nodes) do
    if n.known and n.instance == player.instance then
      local d = dist(player, n)
      if not originD or d < originD then origin, originD = n, d end
    end
  end

  -- Vergleich mit geschätzten echten Fußwegen (Luftlinie × walkFactor); total bleibt die Luftlinien-Zeit
  local walkF = opt(opts, "walkFactor")
  local best
  if origin then
    for _, n in ipairs(nodes) do
      if n.known and n ~= origin and n.instance == target.instance then
        local fly = flightTime(origin.id, n.id)
        if fly then
          local walk = (originD + dist(n, target)) / speed
          local cost = walk * walkF + opt(opts, "flyOverheadSec") + fly
          if not best or cost < best.cost then
            best = { node = n, fly = fly, cost = cost, total = walk + opt(opts, "flyOverheadSec") + fly }
          end
        end
      end
    end
  end

  -- Schwellen gegen Umwege zum Flugmeister; wer schon dort steht, fliegt, sobald es schneller ist
  local walkCost = direct * walkF
  local saved = best and (walkCost - best.cost) or 0
  local atOrigin = origin and originD <= opt(opts, "atFlightMasterRadius")
  if best and saved > 0 and (atOrigin
      or (saved >= opt(opts, "minSaveSec") and saved >= walkCost * opt(opts, "minSaveFactor"))) then
    return {
      mode = "fly", total = best.total, direct = direct,
      legs = {
        { kind = "walk", from = player, to = origin, node = origin },
        { kind = "fly", from = origin, to = best.node, sec = best.fly },
        { kind = "walk", from = best.node, to = target },
      },
      learn = findLearn(player, origin, nodes, speed, opts),
    }
  end

  local r = walkOnly(player, target, speed)
  r.learn = findLearn(player, target, nodes, speed, opts)
  return r
end

-- Gesamtplanung. edges (optional, aus ns.Transports.Edges): Schiffe/Zeppeline/Tram.
-- Anderer Kontinent → beste Kombination Land + Verkehrsmittel + Land; gleicher Kontinent →
-- Verkehrsmittel nur, wenn es mindestens minSaveSec schneller ist.
function Route.Plan(player, target, nodes, flightTime, speed, opts, edges)
  local base = planLand(player, target, nodes, flightTime, speed, opts)
  if not (edges and player and target and speed and speed > 0) then return base end
  local sameContinent = player.instance == target.instance
  local best = sameContinent and base or nil
  for _, e in ipairs(edges) do
    if e.from.instance == player.instance and e.to.instance == target.instance then
      local a = planLand(player, e.from, nodes, flightTime, speed, opts)
      local b = planLand(e.to, target, nodes, flightTime, speed, opts)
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
