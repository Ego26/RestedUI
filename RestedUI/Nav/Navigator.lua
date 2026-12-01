local ADDON, ns = ...

-- Navigationszustand: Ziel (von RestedXP), Route (Laufen/Fliegen), aktueller Abschnitt.
-- Rein über deps testbar: playerPos, target, onTaxi, nodes, flightTime, speed, opts?
local Nav = { state = { status = "none" } }
ns.Navigator = Nav

Nav.FM_REACHED = 15     -- yd: am Flugmeister angekommen
Nav.FM_LEFT = 50        -- yd: vom Flugmeister wieder weggegangen
Nav.REPLAN_SEC = 15     -- im ersten Abschnitt regelmäßig neu planen
Nav.DEFAULT_RADIUS = 5

function Nav:SetDeps(deps)
  self.deps = deps
  self.route, self.leg, self.targetKey, self.lastKey = nil, 1, nil, nil
end

local function shortName(node)
  local name = node and node.name or "?"
  return (name:match("^([^,]+)") or name)
end

local function key(t) return string.format("%.1f:%.1f:%s", t.wx, t.wy, tostring(t.instance)) end

function Nav:Plan(player, target, now)
  local d = self.deps
  self.route = ns.Route.Plan(player, target, d.nodes(), d.flightTime, d.speed(), d.opts and d.opts() or nil)
  self.leg, self.planned = 1, now
end

function Nav:Compute(now)
  local d = self.deps
  local L = ns.L
  local state
  local onTaxi = d.onTaxi()
  local player, target = d.playerPos(), d.target()

  if onTaxi then
    self.wasOnTaxi = true
    state = { status = "taxi", hint = L.NAV_ON_TAXI }
  else
    local rel = ns.Geo.Relative(target, player)
    if rel == "none" then
      state = { status = "none" }
    elseif rel == "otherContinent" then
      state = { status = "otherContinent", hint = L.NAV_OTHER_CONTINENT, point = target }
    else
      local k = key(target)
      local landed = self.wasOnTaxi
      self.wasOnTaxi = false
      if k ~= self.targetKey or landed or not self.route
        or (self.leg == 1 and now - (self.planned or 0) > Nav.REPLAN_SEC) then
        self.targetKey = k
        self:Plan(player, target, now)
      end
      state = self:Describe(player, target)
    end
  end

  self.state = state
  local changeKey = state.status .. "|" .. (state.point and key(state.point) or "") .. "|" .. (state.hint or "")
  if changeKey ~= self.lastKey then
    self.lastKey = changeKey
    ns.Fire(ns.E.NAV_CHANGED)
  end
  return state
end

-- Aktueller Abschnitt → Punkt, Entfernung, Restzeit, Hinweis
function Nav:Describe(player, target)
  local r, speed, L = self.route, self.deps.speed(), ns.L
  local overhead = ns.Route.DEFAULTS.flyOverheadSec
  local state = { status = "ok", route = r }

  if r.mode == "fly" then
    local origin, fly, dest = r.legs[1].node, r.legs[2], r.legs[2].to
    local toOrigin = ns.Geo.Distance(player.wx, player.wy, origin.wx, origin.wy)
    if self.leg == 1 and toOrigin <= Nav.FM_REACHED then
      self.leg = 2
    elseif self.leg == 2 and toOrigin > Nav.FM_LEFT then
      -- nicht geflogen, sondern weggegangen: neu planen
      self:Plan(player, target, self.planned or 0)
      return self:Describe(player, target)
    end
    local rest = speed > 0 and ns.Geo.Distance(dest.wx, dest.wy, target.wx, target.wy) / speed or 0
    if self.leg == 1 then
      state.point = origin
      state.hint = string.format(L.NAV_TO_FLIGHTMASTER, shortName(origin))
      if r.learn then
        state.hint = state.hint .. " · " .. string.format(L.NAV_LEARN_FP, shortName(r.learn))
      end
    else
      state.point = origin
      state.hint = string.format(L.NAV_FLY_TO, shortName(dest))
    end
    state.dist = ns.Geo.Distance(player.wx, player.wy, state.point.wx, state.point.wy)
    state.eta = (speed > 0 and state.dist / speed or 0) + overhead + fly.sec + rest
    return state
  end

  state.point = target
  state.dist = ns.Geo.Distance(player.wx, player.wy, target.wx, target.wy)
  state.eta = ns.Geo.ETA(state.dist, speed)
  state.arrived = state.dist <= (target.radius or Nav.DEFAULT_RADIUS)
  if r.learn then state.hint = string.format(L.NAV_LEARN_FP, shortName(r.learn)) end
  return state
end

function Nav:GetState() return self.state end
