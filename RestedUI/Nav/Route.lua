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
}

local function opt(opts, key)
  return (opts and opts[key]) or Route.DEFAULTS[key]
end

local function dist(a, b) return ns.Geo.Distance(a.wx, a.wy, b.wx, b.wy) end

local function walkOnly(player, target, speed)
  local d = (player and target) and dist(player, target) or 0
  local sec = (speed and speed > 0) and d / speed or nil
  return { mode = "walk", total = sec, direct = sec, legs = { { kind = "walk", to = target } } }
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

function Route.Plan(player, target, nodes, flightTime, speed, opts)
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

  local best
  if origin then
    for _, n in ipairs(nodes) do
      if n.known and n ~= origin and n.instance == target.instance then
        local fly = flightTime(origin.id, n.id)
        if fly then
          local total = originD / speed + opt(opts, "flyOverheadSec") + fly + dist(n, target) / speed
          if not best or total < best.total then best = { node = n, fly = fly, total = total } end
        end
      end
    end
  end

  local saved = best and (direct - best.total) or 0
  if best and saved >= opt(opts, "minSaveSec") and saved >= direct * opt(opts, "minSaveFactor") then
    return {
      mode = "fly", total = best.total, direct = direct,
      legs = {
        { kind = "walk", to = origin, node = origin },
        { kind = "fly", from = origin, to = best.node, sec = best.fly },
        { kind = "walk", to = target },
      },
      learn = findLearn(player, origin, nodes, speed, opts),
    }
  end

  local r = walkOnly(player, target, speed)
  r.learn = findLearn(player, target, nodes, speed, opts)
  return r
end
