local ADDON, ns = ...

-- Navigationszustand: Ziel (von RestedXP), Route (Abschnitte: Laufen, Flug, Schiff, Zeppelin,
-- Tram) und aktueller Abschnitt. Rein über deps testbar:
-- playerPos, target, onTaxi, nodes, flightTime, speed, opts?, edges?, islands?
local Nav = { state = { status = "none" } }
ns.Navigator = Nav

Nav.FM_REACHED = 15     -- yd: Abschnittsziel (Flugmeister, Anlegestelle) erreicht
Nav.FM_LEFT = 50        -- yd: vom Flugmeister wieder weggegangen
Nav.BOARD_RADIUS = 30   -- yd: an der Anlegestelle
Nav.ARRIVE_RADIUS = 300 -- yd: am Zielhafen angekommen
Nav.REPLAN_SEC = 15     -- im ersten Abschnitt regelmäßig neu planen
Nav.TRANSIT_GRACE = 120 -- s über die Fahrtzeit hinaus, danach gilt das Schiff als verpasst
Nav.DEFAULT_RADIUS = 5
Nav.TRAM_INSTANCE = 369 -- Tiefenbahn: eigene Instanz zwischen Sturmwind und Eisenschmiede
Nav.TRAM_ENTRANCE = 150  -- yd: so nah an einer Station ist das Wegziel der Bahneingang selbst
Nav.TRAM_PLATFORM = 120  -- yd: so nah am Ausgang (in der Tiefenbahn) steht man am Bahnsteig der Station

local TRANSPORT_HINT = { ship = "NAV_SHIP_TO", zeppelin = "NAV_ZEPPELIN_TO", tram = "NAV_TRAM_TO",
  portal = "NAV_PORTAL_TO" }
-- ohne Fahrt in der Welt: unterwegs ist man hier nie im selben Gebiet wie der Einstieg (Schiff/Zeppelin schon)
local INSTANT = { tram = true, portal = true }

function Nav:SetDeps(deps)
  self.deps = deps
  self.route, self.leg, self.targetKey, self.lastKey, self.boarded = nil, 1, nil, nil, false
  self.after, self.afterKey = nil, nil
  self.trip, self.tripAt = nil, nil
end

local function shortName(node)
  local name = node and node.name or "?"
  return (name:match("^([^,]+)") or name)
end

local function key(t) return string.format("%.1f:%.1f:%s", t.wx, t.wy, tostring(t.instance)) end

local function dist(a, b) return ns.Geo.Distance(a.wx, a.wy, b.wx, b.wy) end

-- Weg von from zum Ziel; über den Zwischenpunkt des Guides, solange der noch vor einem liegt
function Nav:PlanFrom(from, target, nodes, speed, opts, edges, islands)
  local d = self.deps
  local via, path
  if d.via then via, path = ns.Route.Via(from, target, d.via()) end
  local r = ns.Route.Plan(from, via or target, nodes, d.flightTime, speed, opts, edges, islands)
  return via and ns.Route.Through(r, path, target, speed) or r
end

function Nav:Plan(player, target, now)
  local d = self.deps
  local opts = d.opts and d.opts() or nil
  local nodes, speed = d.nodes(), d.speed()
  local edges, islands = d.edges and d.edges() or nil, d.islands and d.islands() or nil
  self.route = self:PlanFrom(player, target, nodes, speed, opts, edges, islands)
  -- Boot-/Zeppelin-Schritt: Überfahrt gehört zum Weg (Linie übers Meer, wie OpenMap)
  if d.travel and edges then
    local place, kind = d.travel()
    if place then self.route = ns.Route.Crossing(self.route, target, edges, place, kind) end
  end
  -- Ruhestein, wenn der Guide ihn vorsieht oder er deutlich schneller ist (auch zum Hafen und weiter)
  if d.hearth then
    local planFrom = function(p) return ns.Route.Plan(p, target, nodes, d.flightTime, speed, opts, edges, islands) end
    self.route = ns.Route.Hearth(self.route, player, target, d.hearth(), speed, opts, planFrom)
  end
  self.leg, self.planned, self.boarded = 1, now, false
end

-- Flugpunkte haben sich geändert (gelernt, Flugkarte offen): beim nächsten Compute neu planen
function Nav:Invalidate()
  self.route = nil
end

function Nav:Compute(now)
  local d = self.deps
  local L = ns.L
  local state
  local player, target = d.playerPos(), d.target()

  if d.onTaxi() then
    self.wasOnTaxi = true
    state = self:DescribeTaxi(player, target)
  elseif not (player and target and player.wx and target.wx) then
    state = self:TripHome(player, now) or { status = "none" }
  elseif player.instance == Nav.TRAM_INSTANCE and target.instance ~= player.instance then
    state = self:DescribeTram(target)
  else
    local k = key(target)
    local landed = self.wasOnTaxi
    self.wasOnTaxi = false
    -- unterwegs auf Schiff/Zeppelin/Tram nicht vom offenen Meer aus neu planen
    if (k ~= self.targetKey and not self.inTransit) or landed or not self.route
      or (self.leg == 1 and not self.boarded and now - (self.planned or 0) > Nav.REPLAN_SEC) then
      self.targetKey = k
      self:Plan(player, target, now)
    end
    if self.route.mode ~= "transport" and self.route.mode ~= "hearth" and target.instance ~= player.instance then
      state = { status = "otherContinent", hint = L.NAV_OTHER_CONTINENT, point = target }
    else
      state = self:Describe(player, target, false, now)
      -- im Questgebiet des Schritts: nur ein Hinweis; Linie und Pfeil führen weiter zum Guide-Punkt
      -- (Spieltest: der ist oft sinnvoll, weil der nächste Schritt dort in der Nähe liegt)
      if state.status == "ok" and not state.hint and d.inArea and d.inArea(player, target) then
        state.inArea, state.hint = true, L.NAV_IN_AREA
      end
      -- Guide-Kette (.goto-Zwischenpunkte nach dem Ziel): für die Kartenlinie und die Restzeit
      if state.status == "ok" and d.chain then
        local chain, prev, len = {}, target, 0
        for _, p in ipairs(d.chain() or {}) do
          if not (p.wx and p.instance == target.instance) then break end
          len = len + dist(prev, p)
          chain[#chain + 1] = p
          prev = p
        end
        if #chain > 0 then
          state.chain = chain
          local speed = d.speed() or 0
          if state.eta and speed > 0 then state.eta = state.eta + len / speed end
        end
      end
    end
  end

  -- Ziel des Schritts, auch wenn der Pfeil auf einen Zwischenpunkt zeigt (Flugmeister, Anleger): Wegkette, Ziel-Zeile,
  -- „Nebenbei“-Hervorhebung und nummerierte Kartenpunkte lesen es hier (Spieltest Booty Bay → Nesingwary)
  if target and target.wx and state.status ~= "none" then state.goal = target end
  self.state = state
  local changeKey = state.status .. "|" .. (state.point and key(state.point) or "") .. "|" .. (state.hint or "")
  if changeKey ~= self.lastKey then
    self.lastKey = changeKey
    ns.Fire(ns.E.NAV_CHANGED)
  end
  return state
end

-- Reise zum Heimatort ohne Wegpunkt (RestedXPs „.fly“-Schritte haben keinen; Spieltest: „Fliegt nach Booty
-- Bay“, Ruhestein in Booty Bay): Ruhestein-Symbol mit Hinweis statt gar keinem Pfeil. Entfernung zum
-- gelernten Heimatort, wenn bekannt. Höchstens einmal pro Sekunde nachgefragt (liest Guide-Schritte)
function Nav:TripHome(player, now)
  local d = self.deps
  if not (player and player.wx and d.hearth) then return nil end
  if not (self.tripAt and now - self.tripAt < 1) then
    self.tripAt = now
    local h = d.hearth()
    self.trip = h and h.ready and h.trip and h or nil
  end
  local h = self.trip
  if not h then return nil end
  local p, opts = h.point, d.opts and d.opts() or nil
  return { status = "hearth", hearth = true, point = p, hint = string.format(ns.L.NAV_HEARTH, h.name or "?"),
           dist = p and p.wx and p.instance == player.instance and dist(player, p) or nil,
           eta = (opts and opts.hearthSec) or ns.Route.DEFAULTS.hearthSec }
end

-- In der Tiefenbahn: von dort aus gibt es keinen planbaren Weg (eigene Instanz). Tram-Symbol und die
-- Station, zu der man fahren soll; nach dem Aussteigen wird neu geplant. Richtung, in dieser Reihenfolge:
-- 1. Zielzone des Schritts („.zone Ironforge >> Geh zur Tiefeneisenbahn …“)
-- 2. Wegziel ist ein Bahneingang (man ist schon drin) → die Station am anderen Ende
-- 3. sonst die Station, von der aus das Ziel am schnellsten erreichbar ist
function Nav:DescribeTram(target)
  local d, L = self.deps, ns.L
  self.route, self.inTransit = nil, false
  local state = { status = "transit", kind = "tram", point = target, hint = L.NAV_IN_TRAM }
  local edges = d.edges and d.edges() or {}
  local trams = {}
  for _, e in ipairs(edges) do
    if e.kind == "tram" and e.from and e.from.wx and e.to and e.to.wx then trams[#trams + 1] = e end
  end
  local best
  if target.goalMap then
    for _, e in ipairs(trams) do
      if e.to.map == target.goalMap then best = e.to; break end
    end
  end
  if not best then
    for _, e in ipairs(trams) do
      if e.from.instance == target.instance and dist(e.from, target) <= Nav.TRAM_ENTRANCE then best = e.to; break end
    end
  end
  if not best then
    -- Wegsuche je Station ist teuer und Compute läuft bei jedem Pfeil-Takt → einmal je Ziel
    local key = string.format("%.0f:%.0f:%s", target.wx, target.wy, tostring(target.instance))
    if self.tramKey == key then
      best = self.tramBest
    else
      local speed = d.speed() or 0
      local opts = d.opts and d.opts() or nil
      local islands = d.islands and d.islands() or nil
      local bestCost
      for _, e in ipairs(trams) do
        local r = ns.Route.Plan(e.to, target, d.nodes(), d.flightTime, speed, opts, edges, islands)
        local cost = r and r.total
        if not cost and e.to.instance == target.instance then cost = dist(e.to, target) end
        if cost and (not bestCost or cost < bestCost) then best, bestCost = e.to, cost end
      end
      self.tramKey, self.tramBest = key, best
    end
  end
  if not best then return state end
  -- am Bahnsteig der Zielstation (Ausgang aus der Spiel-Messung bekannt): Pfeil zum Ausgang
  local exit, player = best.inside, d.playerPos()
  if exit and player and exit.instance == player.instance and dist(player, exit) <= Nav.TRAM_PLATFORM then
    return { status = "ok", point = exit, dist = dist(player, exit),
      hint = string.format(L.NAV_TRAM_EXIT, shortName(best)) }
  end
  state.hint = string.format(L.NAV_TRAM_TO, shortName(best))
  return state
end

-- Erster Reise-Hinweis eines Wegs (Flug, Schiff, Portal …); reine Fußwege: nil
local function firstTravelHint(legs)
  local L = ns.L
  for _, l in ipairs(legs or {}) do
    if l.kind == "fly" then return string.format(L.NAV_FLY_TO, shortName(l.to)) end
    if TRANSPORT_HINT[l.kind] then return string.format(L[TRANSPORT_HINT[l.kind]], shortName(l.to)) end
  end
  return nil
end

-- Im Flug: kein Pfeil, aber das Ziel bleibt (Linie und Zielring auf den Karten).
-- Landeplatz: tatsächliches Flugziel (taxiDest), sonst der Flug-Abschnitt der geplanten Route.
-- Weg ab dem Landeplatz (after) und dessen erster Reise-Hinweis (nextHint), z. B. das Schiff im Zielhafen.
function Nav:DescribeTaxi(player, target)
  local L, d = ns.L, self.deps
  local state = { status = "taxi", hint = L.NAV_ON_TAXI }
  if not (target and target.wx) then return state end
  state.point = target
  local landing = d.taxiDest and d.taxiDest()
  if not landing and self.route then
    local legs = self.route.legs or {}
    for i = self.leg or 1, #legs do
      if legs[i].kind == "fly" then landing = legs[i].to; break end
    end
  end
  if landing and landing.wx then
    state.landing = landing
    state.hint = string.format(L.NAV_ON_TAXI_TO, shortName(landing))
    -- einmal je Landeplatz und Ziel planen, nicht in jedem Takt
    local k = key(landing) .. ">" .. key(target)
    if k ~= self.afterKey then
      local speed = d.speed() or 0
      self.afterKey = k
      self.after = speed > 0 and self:PlanFrom(landing, target, d.nodes(), speed,
        d.opts and d.opts() or nil, d.edges and d.edges() or nil, d.islands and d.islands() or nil) or nil
    end
    if self.after then
      state.after = self.after.legs
      state.nextHint = firstTravelHint(self.after.legs)
    end
  end
  if player and player.wx and player.instance == target.instance then state.dist = dist(player, target) end
  if self.deps.taxiLeft then state.flightLeft, state.flightApprox = self.deps.taxiLeft() end
  return state
end

-- Dauer eines späteren Abschnitts
local function legTime(l, speed)
  if l.kind == "walk" then
    return (l.from and l.from.instance == l.to.instance and speed > 0) and dist(l.from, l.to) / speed or 0
  elseif l.kind == "fly" then
    return ns.Route.DEFAULTS.flyOverheadSec + (l.sec or 0)
  end
  return l.sec or 0
end

-- Restzeit der Abschnitte nach dem aktuellen
local function restTime(legs, current, speed)
  local eta = 0
  for i = current + 1, #legs do eta = eta + legTime(legs[i], speed) end
  return eta
end

-- Erledigte Abschnitte überspringen (self.leg zählt weiter). true: die Route passt nicht mehr → neu planen.
-- replanned: eben neu geplant, dann nicht gleich wieder
function Nav:SkipDoneLegs(player, replanned, now)
  local legs = self.route.legs
  while self.leg <= #legs do
    local leg, last = legs[self.leg], self.leg == #legs
    local nextLeg = legs[self.leg + 1]
    if leg.kind == "walk" then
      local toDock = nextLeg and TRANSPORT_HINT[nextLeg.kind]
      -- Anlegestellen großzügiger erkennen (Koordinaten aus eigener Tabelle, nicht exakt)
      local radius = toDock and Nav.BOARD_RADIUS or Nav.FM_REACHED
      if not last and player.instance == leg.to.instance and dist(player, leg.to) <= radius then
        self.leg = self.leg + 1
      elseif toDock and player.instance ~= leg.to.instance then
        -- Kontinent/Instanz gewechselt auf dem Weg zur Anlegestelle: schon eingestiegen
        self.leg, self.boarded, self.boardedAt = self.leg + 1, true, now
      else
        return false
      end
    elseif leg.kind == "hearth" then
      -- gereist (Ruhestein klingt ab) oder nicht mehr bereit: von hier aus neu planen
      local h = self.deps.hearth and self.deps.hearth()
      return not replanned and not (h and h.ready)
    elseif leg.kind == "fly" then
      -- nicht geflogen, sondern weggegangen: neu planen
      return not replanned and player.instance == leg.from.instance and dist(player, leg.from) > Nav.FM_LEFT
    elseif player.instance == leg.to.instance and dist(player, leg.to) <= Nav.ARRIVE_RADIUS then
      self.leg, self.boarded = self.leg + 1, false
    elseif INSTANT[leg.kind] and player.instance == leg.from.instance and dist(player, leg.from) > Nav.BOARD_RADIUS then
      -- Tram (eigene Instanz) und Portal (Sprung ans Ziel): wer daneben weitergeht, ist nicht eingestiegen
      -- (Spieltest Sturmwind: „Unterwegs nach Ironforge“). Weggegangen: neu planen wie beim Flugmeister
      self.boarded = false
      return not replanned and dist(player, leg.from) > Nav.FM_LEFT
    else
      if player.instance == leg.from.instance and dist(player, leg.from) <= Nav.BOARD_RADIUS then
        -- an der Anlegestelle (wartet ggf. auf das Schiff): Zeit ab hier zählen
        self.boarded, self.boardedAt = true, now
        return false
      end
      -- Schiff verpasst oder weggegangen: neu planen
      return self.boarded and not replanned and now - (self.boardedAt or now) > (leg.sec or 0) + Nav.TRANSIT_GRACE
        or false
    end
  end
  return false
end

-- Ruhestein-Abschnitt: kein Weg zu laufen, Ruhestein-Symbol statt Pfeil, Entfernung zum Ziel (gleicher Kontinent)
function Nav:HearthState(state, leg, player, target, speed)
  state.hearth, state.point = true, target
  state.hint = string.format(ns.L.NAV_HEARTH, leg.name or "?")
  state.dist = player.instance == target.instance and dist(player, target) or nil
  state.eta = leg.to ~= nil and (leg.sec or 0) + restTime(self.route.legs, self.leg, speed) or nil
  return state
end

-- Punkt und Hinweis des aktuellen Abschnitts. Auf dem Schiff (eingestiegen, Anlegestelle verlassen): der
-- Unterwegs-Zustand als Rückgabe, sonst nil
function Nav:LegTarget(state, leg, nextLeg, player)
  local r, L = self.route, ns.L
  if leg.kind == "walk" then
    state.point = leg.to
    if leg.node then
      state.hint = string.format(L.NAV_TO_FLIGHTMASTER, shortName(leg.node))
    elseif nextLeg and TRANSPORT_HINT[nextLeg.kind] then
      state.hint = string.format(L[TRANSPORT_HINT[nextLeg.kind]], shortName(nextLeg.to))
    end
    if r.learn and self.leg == 1 then
      local learn = string.format(L.NAV_LEARN_FP, shortName(r.learn))
      state.hint = state.hint and (state.hint .. " · " .. learn) or learn
    end
  elseif leg.kind == "fly" then
    state.point = leg.from
    state.hint = string.format(L.NAV_FLY_TO, shortName(leg.to))
  else
    if self.boarded and (player.instance ~= leg.from.instance or dist(player, leg.from) > Nav.BOARD_RADIUS) then
      self.inTransit = true
      return { status = "transit", kind = leg.kind, hint = string.format(L.NAV_TRANSIT, shortName(leg.to)), route = r }
    end
    state.point = leg.from
    state.hint = string.format(L[TRANSPORT_HINT[leg.kind]], shortName(leg.to))
  end
  return nil
end

-- Aktueller Abschnitt → Punkt, Entfernung, Restzeit, Hinweis
function Nav:Describe(player, target, replanned, now)
  local r, speed = self.route, self.deps.speed() or 0
  local legs = r.legs
  now = now or 0
  self.inTransit = false
  if self:SkipDoneLegs(player, replanned, now) then
    self:Plan(player, target, now)
    return self:Describe(player, target, true, now)
  end

  local leg = legs[math.min(self.leg, #legs)]
  local state = { status = "ok", route = r }
  if leg.kind == "hearth" then return self:HearthState(state, leg, player, target, speed) end
  local transit = self:LegTarget(state, leg, legs[self.leg + 1], player)
  if transit then return transit end

  state.dist = dist(player, state.point)
  local eta = speed > 0 and state.dist / speed or 0
  if leg.kind == "fly" then eta = eta + ns.Route.DEFAULTS.flyOverheadSec + (leg.sec or 0)
  elseif TRANSPORT_HINT[leg.kind] then eta = eta + (leg.sec or 0) end
  eta = eta + restTime(legs, self.leg, speed)
  state.eta = (#legs == 1 and speed <= 0) and nil or eta
  if self.leg == #legs then
    state.arrived = state.dist <= (target.radius or Nav.DEFAULT_RADIUS)
  end
  return state
end

function Nav:GetState() return self.state end
