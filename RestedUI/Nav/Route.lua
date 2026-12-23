local ADDON, ns = ...

-- Flugpunkt-Routing (rein): laufen oder über bekannte Flugpunkte fliegen,
-- plus Vorschlag „unbekannten Flugpunkt unterwegs lernen“.
local Route = {}
ns.Route = Route

Route.DEFAULTS = {
  minSaveSec = 0,        -- Fliegen ab dieser Ersparnis (Nutzer: „Ersparnis ist Ersparnis“; einstellbar)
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

-- Knoten: Spieler, Ziel, nutzbare Flugmeister, Enden aller Verbindungen, Portalpunkte.
-- Abflug: bekannter Flugmeister oder ein unbekannter, an dem man steht (ansprechen lernt ihn,
-- im selben Gespräch geht der Flug los); Landung nur an bekannten.
-- Rückgabe: Knotenliste, Start, Ziel
local function buildGraph(player, target, nodes, edges, islands, atRadius)
  local list, index = {}, {}
  local function add(p, fm)
    local n = index[p]
    if not n then
      n = { p = p, isl = islandOf(p, islands), out = {} }
      index[p] = n
      list[#list + 1] = n
    end
    if fm then n.fm = true end
    return n
  end
  local function link(a, b, kind, sec)
    local na, nb = add(a), add(b)
    na.out[#na.out + 1] = { to = nb, sec = sec, leg = { kind = kind, from = a, to = b, sec = sec, name = b.name } }
  end
  local start, goal = add(player), add(target)
  for _, f in ipairs(nodes) do
    if f.known or (f.instance == player.instance and dist(player, f) <= atRadius) then add(f, true) end
  end
  for _, e in ipairs(edges or {}) do link(e.from, e.to, e.kind, e.sec) end
  for _, isl in ipairs(islands or {}) do
    local p = isl.portal
    if p then
      link(p.inside, p.outside, p.kind, p.sec)
      link(p.outside, p.inside, p.kind, p.sec)
    end
  end
  return list, start, goal
end

-- günstigster Knoten, der noch nicht fertig ist
local function cheapest(list, cost, done)
  local u, uc
  for _, n in ipairs(list) do
    local c = cost[n]
    if c and not done[n] and (not uc or c < uc) then u, uc = n, c end
  end
  return u, uc
end

-- Dijkstra bis zum Ziel. Laufkanten entstehen erst beim Ausdehnen eines Knotens (keine Tabelle aller Paare):
-- Laufen zwischen Punkten derselben Insel/Landmasse, Flüge zwischen Flugmeistern, feste Verbindungen.
-- Flüge hintereinander sind ein Flug (am Flugmeister wählt man das Endziel, das Spiel fliegt die Zwischenstopps
-- selbst; Spieltest Aerie Peak: „Flieg nach Menethil“): nach einer Landung geht es nur dorthin weiter, wohin
-- RestedXP vom ersten Flugmeister aus keine Flugzeit kennt – ohne zweites Ansprechen und Abheben.
-- Rückgabe: Kosten und Vorgänger je Knoten
local function shortest(list, start, goal, speed, walkF, overhead, flightTime)
  local cost, done, prev = { [start] = 0 }, {}, {}
  while true do
    local u, uc = cheapest(list, cost, done)
    if not u or u == goal then break end
    done[u] = true
    local function relax(v, c, sec, leg)
      if done[v] then return end
      local nc = uc + c
      if not cost[v] or nc < cost[v] then cost[v], prev[v] = nc, { from = u, sec = sec, leg = leg } end
    end
    for _, v in ipairs(list) do
      if v ~= u and v.p.instance == u.p.instance and v.isl == u.isl then
        local s = dist(u.p, v.p) / speed
        relax(v, s * walkF, s, { kind = "walk", from = u.p, to = v.p })
      end
    end
    for _, o in ipairs(u.out) do relax(o.to, o.sec, o.sec, o.leg) end
    if u.fm and flightTime then
      local into = prev[u] and prev[u].leg
      local origin = into and into.kind == "fly" and (into.origin or into.from) or nil
      for _, v in ipairs(list) do
        if v.fm and v ~= u and v.p.known and not done[v] then
          if not origin then
            local fly = flightTime(u.p.id, v.p.id)
            if fly then relax(v, overhead + fly, overhead + fly, { kind = "fly", from = u.p, to = v.p, sec = fly }) end
          elseif v.p ~= origin and not flightTime(origin.id, v.p.id) then
            local fly = flightTime(u.p.id, v.p.id)
            if fly then relax(v, fly, fly, { kind = "fly", from = u.p, to = v.p, sec = fly, origin = origin }) end
          end
        end
      end
    end
  end
  return cost, prev
end

-- Rückweg vom Ziel; aufeinanderfolgende Fußabschnitte zu einem zusammenfassen, Fußweg vor einem Flug
-- kennt dessen Flugmeister. Rückgabe: Abschnitte, Gesamtzeit, Fahrzeug benutzt?
local function collectLegs(prev, goal)
  local steps, n = {}, goal
  while prev[n] do
    table.insert(steps, 1, prev[n])
    n = prev[n].from
  end
  local legs, total, vehicle = {}, 0, false
  for _, s in ipairs(steps) do
    total = total + s.sec
    local last = legs[#legs]
    if s.leg.kind == "walk" and last and last.kind == "walk" then
      legs[#legs] = { kind = "walk", from = last.from, to = s.leg.to }
    elseif s.leg.kind == "fly" and last and last.kind == "fly" then
      -- Weiterflug nach einem Zwischenstopp: ein Flug zum Endziel
      legs[#legs] = { kind = "fly", from = last.from, to = s.leg.to, sec = (last.sec or 0) + (s.leg.sec or 0),
                      name = s.leg.name }
    else
      legs[#legs + 1] = s.leg
      if s.leg.kind ~= "walk" and s.leg.kind ~= "portal" then vehicle = true end
    end
  end
  for i, l in ipairs(legs) do
    if l.kind == "fly" and legs[i - 1] and legs[i - 1].kind == "walk" then legs[i - 1].node = l.from end
  end
  return legs, total, vehicle
end

-- Wegsuche über alle Verbindungen: Laufen, Flüge, Schiffe/Zeppeline/Tram, Portale – beliebig viele Wechsel.
-- Rückgabe: { legs, cost, total, vehicle } oder nil, wenn das Ziel unerreichbar ist.
local function search(player, target, nodes, flightTime, speed, opts, edges, islands)
  local list, start, goal = buildGraph(player, target, nodes, edges, islands, opt(opts, "atFlightMasterRadius"))
  local cost, prev = shortest(list, start, goal, speed, opt(opts, "walkFactor"), opt(opts, "flyOverheadSec"),
    flightTime)
  if not cost[goal] then return nil end
  local legs, total, vehicle = collectLegs(prev, goal)
  return { legs = legs, cost = cost[goal], total = total, vehicle = vehicle }
end

local TRANSPORT = { ship = true, zeppelin = true, tram = true }  -- Portal + Flug bleibt „fly“ (wie bisher)

-- Gesamtplanung. edges (optional, aus ns.Transports.Edges): Schiffe/Zeppeline/Tram;
-- islands (optional, aus ns.Transports.Islands): Gebiete, die man zu Fuß nur per Portal verlässt.
-- Sucht den schnellsten Weg über alle Verbindungen und nimmt ihn, sobald er schneller ist als der reine
-- Fußweg; wer erst ab einer Mindestersparnis fliegen will, stellt minSaveSec ein (gilt nicht, wenn man schon
-- am Flugmeister steht). Ohne jeden Weg (anderer Kontinent, keine Verbindung) → Luftlinie.
function Route.Plan(player, target, nodes, flightTime, speed, opts, edges, islands)
  if not (player and target and speed and speed > 0) then return walkOnly(player, target, speed) end
  nodes = nodes or {}
  local same = player.instance == target.instance
  local directLegs, w, fixed
  if same then directLegs, w, fixed = walkPath(player, target, speed, islands) end
  local direct = directLegs and (w + fixed) or nil
  local walkCost = directLegs and (w * opt(opts, "walkFactor") + fixed) or math.huge

  local best = search(player, target, nodes, flightTime, speed, opts, edges, islands)
  if best and best.vehicle then
    local saved = walkCost - best.cost
    local firstFly
    for _, l in ipairs(best.legs) do
      if l.kind ~= "walk" then firstFly = l.kind == "fly" and l or nil; break end
    end
    local atFM = firstFly and dist(player, firstFly.from) <= opt(opts, "atFlightMasterRadius")
    if not directLegs or (saved > 0 and (atFM or saved >= opt(opts, "minSaveSec"))) then
      local legs, mode = best.legs, "fly"
      for _, l in ipairs(legs) do
        if TRANSPORT[l.kind] then mode = "transport"; break end
      end
      local learn
      if legs[1].kind == "walk" and not (legs[2] and legs[2].kind == "portal") then
        learn = findLearn(player, legs[1].to, nodes, speed, opts)
      end
      return { mode = mode, total = best.total, direct = direct, legs = legs, learn = learn }
    end
  end

  -- über ein Portal laufen
  if directLegs and #directLegs > 1 then
    return { mode = "transport", total = direct, direct = direct, legs = directLegs }
  end
  local r = walkOnly(player, target, speed)
  if same then r.learn = findLearn(player, target, nodes, speed, opts) end
  return r
end

-- Boot-/Zeppelin-Schritt (Spieltest: „Nehmt das Boot nach Booty Bay“): der Guide führt nur zum Anleger, die
-- Linie endete dort. Liegt am Ziel ein Anleger (edges aus Transports) zu place, kommt die Überfahrt als letzter
-- Abschnitt dazu (Linie übers Meer). Passt kein Name (übersetzt), zählt der einzige Anleger dieser Art am Ziel.
-- Flugpunkt zum Ziel eines Flug-Schritts (RestedXP: Ort in Großbuchstaben, Teil des Knotennamens wie bei
-- seinem Auto-Flug); bekannte Punkte zuerst
function Route.FlyNode(location, nodes)
  if type(location) ~= "string" or location == "" then return nil end
  local found
  for _, n in ipairs(nodes or {}) do
    local function has(name) return type(name) == "string" and name:upper():find(location, 1, true) ~= nil end
    if has(n.enName) or has(n.name) then
      if n.known then return n end
      found = found or n
    end
  end
  return found
end

-- Zwischenpunkt des Guides vor dem Ziel (Spieltest „Reist zu den Sümpfen des Elends“: Punkt im Osten des
-- Dämmerwalds = der Weg über den Pass; per Luftlinie ging es von Seenhain aus über die Berge). Gilt, solange er
-- noch vor einem liegt (näher am Ziel als man selbst, nicht schon erreicht) und kein großer Umweg ist.
-- points: Guide-Punkte vor dem Ziel in Guide-Reihenfolge → der erste passende und der Weg ab ihm (er und alle
-- späteren, die dem Ziel jeweils näher liegen) oder nil
Route.VIA_REACHED = 40   -- yd
Route.VIA_DETOUR = 1.5   -- höchstens so viel länger als die Luftlinie zum Ziel
function Route.Via(from, target, points)
  if not (from and target and from.wx and target.wx and from.instance == target.instance) then return nil end
  local direct = dist(from, target)
  local list = points or {}
  for i, p in ipairs(list) do
    if p.wx and p.instance == target.instance then
      local toP, rest = dist(from, p), dist(p, target)
      if rest < direct and toP > Route.VIA_REACHED and toP + rest <= direct * Route.VIA_DETOUR then
        local path, last = { p }, rest
        for k = i + 1, #list do
          local q = list[k]
          if q.wx and q.instance == target.instance and dist(q, target) < last then
            path[#path + 1] = q
            last = dist(q, target)
          end
        end
        return p, path
      end
    end
  end
  return nil
end

-- Route zum ersten Zwischenpunkt, dann zu Fuß durch die weiteren (path) zum Ziel
function Route.Through(route, path, target, speed)
  if not (route and route.legs and path and target) then return route end
  if path.wx then path = { path } end
  local out, legs = {}, {}
  for k, v in pairs(route) do out[k] = v end
  for i, l in ipairs(route.legs) do legs[i] = l end
  local total = out.total
  for i, p in ipairs(path) do
    local to = path[i + 1] or target
    legs[#legs + 1] = { kind = "walk", from = p, to = to }
    if total and speed and speed > 0 then total = total + dist(p, to) / speed end
  end
  out.legs, out.total = legs, total
  return out
end

Route.DOCK_NEAR = 150
function Route.Crossing(route, target, edges, place, kind)
  if not (route and route.legs and target and target.wx and type(place) == "string" and place ~= "") then return route end
  local want, cands, best = place:lower(), {}, nil
  for _, e in ipairs(edges or {}) do
    local f = e.from
    if (not kind or e.kind == kind) and f and f.instance == target.instance and dist(f, target) <= Route.DOCK_NEAR then
      cands[#cands + 1] = e
    end
  end
  for _, e in ipairs(cands) do
    local name = ((e.to and e.to.name) or ""):lower()
    if name ~= "" and (name:find(want, 1, true) or want:find(name, 1, true)) then best = e break end
  end
  if not best and #cands == 1 then best = cands[1] end
  if not best then return route end
  local out, legs = {}, {}
  for k, v in pairs(route) do out[k] = v end
  for i, l in ipairs(route.legs) do legs[i] = l end
  legs[#legs + 1] = { kind = best.kind, from = best.from, to = best.to, sec = best.sec }
  out.legs, out.total = legs, (route.total or 0) + (best.sec or 0)
  return out
end

-- Ruhestein (wie Zygors Reiseplanung). h = { ready, name, point?, guide?, reserved? }:
-- guide = ein offener Guide-Schritt sagt „Ruhestein nach …“; point = gelernter Heimatort;
-- reserved = der Guide braucht den Ruhestein in den nächsten Schritten selbst.
-- Mit Guide-Schritt: Ruhestein, außer der bekannte Heimatort bringt nichts (dann gilt der Schritt später).
-- Ohne: nur mit bekanntem Heimatort, deutlich schneller und nicht reserviert.
-- planFrom(point) (optional): Weg vom Heimatort zum Ziel, wenn er auf einem anderen Kontinent liegt
-- (Ruhestein zum Hafen, dann Schiff/Zeppelin).
function Route.Hearth(route, player, target, h, speed, opts, planFrom)
  if not (route and h and h.ready and player and target) then return route end
  -- Boot/Zeppelin/Flug zum Heimatort (H.TripTask): der Ruhestein ist die ganze Reise
  if h.trip then
    -- alt: der normale Weg zum Boot bleibt als Kartenlinie (Spieltest: wer den Ruhestein nicht nutzen will)
    return { mode = "hearth", total = opt(opts, "hearthSec"), direct = route.direct, alt = route,
             legs = { { kind = "hearth", from = player, to = h.point, sec = opt(opts, "hearthSec"), name = h.name } } }
  end
  local cross = player.instance ~= target.instance and route.mode == "walk"
  local cur = cross and math.huge or route.total
  if not cur or cur < opt(opts, "hearthMinRoute") then return route end
  local hs, p = opt(opts, "hearthSec"), h.point
  local total, legs
  if p then
    local hearth = { kind = "hearth", from = player, to = p, sec = hs, name = h.name }
    if p.instance ~= target.instance then
      -- weiter über Verbindungen; ohne Weg (nur Luftlinie über das Meer) bringt der Ruhestein nichts
      local rest = planFrom and planFrom(p)
      if not (rest and rest.total and rest.mode ~= "walk") then return route end
      total = hs + rest.total
      legs = { hearth }
      for _, l in ipairs(rest.legs) do legs[#legs + 1] = l end
    else
      -- ab dem Heimatort der echte Weg (Spieltest Theramore → Gadgetzan: Flug, nicht zu Fuß); ohne planFrom laufen
      local rest = planFrom and planFrom(p)
      if rest and rest.total and rest.legs then
        total = hs + rest.total
        legs = { hearth }
        for _, l in ipairs(rest.legs) do legs[#legs + 1] = l end
      else
        if not (speed and speed > 0) then return route end
        total = hs + dist(p, target) / speed
        legs = { hearth, { kind = "walk", from = p, to = target } }
      end
    end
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
