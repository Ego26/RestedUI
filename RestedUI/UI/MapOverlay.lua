local ADDON, ns = ...

-- Welt- und Minimap: Zielring, Wegpunkte aktiver Schritte, Weg als Punkte („Ameisen“),
-- Pfadlinien des Guides und eingefärbte Fundgebiete (Questie).
local MO = { world = {}, mini = {}, areaWorld = {} }
ns.MapOverlay = MO

local Theme = ns.Theme
local HBD, Pins
local MINI_RADIUS = 400     -- yd: Minimap-Punkte nur im Umkreis
local MINI_SPACING = 15     -- yd
local WORLD_MAX_DOTS = 60   -- je Abschnitt auf der Weltkarte
local MOVE_REFRESH = 10     -- yd Bewegung bis zur Minimap-Neuberechnung

-- Rahmen-Pools je Karte (world/mini), damit Entfernen und Neuanlegen billig bleibt
local pools = { world = { items = {}, used = 0 }, mini = { items = {}, used = 0 } }

local function acquire(kind, texPath, size, r, g, b, a)
  local p = pools[kind]
  p.used = p.used + 1
  local f = p.items[p.used]
  if not f then
    f = CreateFrame("Frame")
    f.tex = f:CreateTexture(nil, "OVERLAY")
    f.tex:SetAllPoints()
    p.items[p.used] = f
  end
  f:SetSize(size, size)
  f.tex:SetTexture(texPath)
  f.tex:SetVertexColor(r, g, b, a)
  f:Show()
  return f
end

local function release(kind)
  local p = pools[kind]
  for i = 1, p.used do p.items[i]:Hide() end
  p.used = 0
  if kind == "world" then Pins:RemoveAllWorldMapIcons(MO.world) else Pins:RemoveAllMinimapIcons(MO.mini) end
end

local function color(token, alpha)
  local r, g, b = Theme.RGBA(token)
  return r, g, b, alpha
end

local SHOW = function() return _G.HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2 end

local function worldPin(texPath, size, token, alpha, instance, wx, wy)
  local f = acquire("world", texPath, size, color(token, alpha))
  Pins:AddWorldMapIconWorld(MO.world, f, instance, wx, wy, SHOW())
end

local function miniPin(texPath, size, token, alpha, instance, wx, wy, floatOnEdge)
  local f = acquire("mini", texPath, size, color(token, alpha))
  Pins:AddMinimapIconWorld(MO.mini, f, instance, wx, wy, floatOnEdge and true or false)
end

local function player()
  local x, y, inst = HBD:GetPlayerWorldPosition()
  if x then return { wx = x, wy = y, instance = inst } end
end

-- Abschnitte der aktuellen Route als Liste {from, to, kind}
-- Noch offene Abschnitte der Route ab dem aktuellen; der erste beginnt beim Spieler
local function routeLegs(state, from)
  local legs = {}
  local r = state and state.route
  if not (r and from) then return legs end
  local cur = from
  for i = (ns.Navigator.leg or 1), #(r.legs or {}) do
    local leg = r.legs[i]
    local to = leg.to
    if to and to.wx then
      local start = (leg.kind == "walk") and cur or (leg.from or cur)
      legs[#legs + 1] = { from = start, to = to, kind = leg.kind }
      cur = to
    end
  end
  return legs
end

local function dotsBetween(a, b, spacing, maxDots)
  local len = ns.Geo.Distance(a.wx, a.wy, b.wx, b.wy)
  if maxDots and len / spacing > maxDots then spacing = len / maxDots end
  return ns.Geo.Dots(a.wx, a.wy, b.wx, b.wy, spacing)
end

-- Fundgebiete der aktiven Aufgaben (Weltkoordinaten), gecacht bis zum nächsten Refresh
function MO:CollectAreas()
  local out = {}
  if not (ns.db.nav.areas and ns.QuestieData and ns.QuestieData:IsAvailable()) then return out end
  local mapID = HBD:GetPlayerZone()
  if not mapID then return out end
  for _, step in ipairs(ns.Adapter:GetActiveSteps()) do
    for _, task in ipairs(step.tasks) do
      if not (task.completed or task.skipped) then
        for _, p in ipairs(ns.QuestieData:GetAreaPoints(task, mapID)) do
          local wx, wy, inst = HBD:GetWorldCoordinatesFromZone(p.x, p.y, mapID)
          if wx then out[#out + 1] = { wx = wx, wy = wy, instance = inst, x = wx, y = wy } end
        end
      end
    end
  end
  return out
end

-- Pfeilziel ohne RestedXP-Ziel: nächster Fundort
function MO:GetAreaTarget()
  local pl = HBD and player()
  if not (pl and self.areas and #self.areas > 0) then return nil end
  local best = ns.Geo.Nearest(self.areas, pl.wx, pl.wy)
  if best and best.instance == pl.instance then
    return { wx = best.wx, wy = best.wy, instance = best.instance, radius = 30 }
  end
end

-- Signatur dessen, was die Weltkarte zeigt: nur bei Änderung neu aufbauen
-- (TASKS_UPDATED kommt von RestedXP etwa alle 2 s, Anti-Ziel Ruckler).
local function worldSignature(state)
  local parts = { tostring(ns.db.nav.arrow), tostring(ns.db.nav.mapLine), tostring(ns.db.nav.areas),
    state and state.status or "", tostring(HBD:GetPlayerZone()) }
  local p = state and state.point
  if p and p.wx then parts[#parts + 1] = string.format("%.0f:%.0f", p.wx, p.wy) end
  local r = state and state.route
  if r then parts[#parts + 1] = r.mode .. #(r.legs or {}) .. ":" .. tostring(ns.Navigator.leg or 1) end
  for _, step in ipairs(ns.Adapter:GetActiveSteps()) do
    parts[#parts + 1] = tostring(step.index)
    for _, t in ipairs(step.tasks) do parts[#parts + 1] = (t.completed or t.skipped) and "1" or "0" end
  end
  for _, w in ipairs(ns.Adapter:GetMapWaypoints()) do
    parts[#parts + 1] = string.format("%.0f:%.0f", w.wx, w.wy)
  end
  return table.concat(parts, "|")
end

function MO:RefreshWorld()
  local db = ns.db.nav
  local state = ns.Navigator:GetState()
  local wm = _G.WorldMapFrame
  if wm and wm.IsShown and not wm:IsShown() then
    self.worldDirty = true -- beim Öffnen der Karte nachholen
    -- Gebiete trotzdem aktuell halten (Minimap und Pfeil-Rückfall brauchen sie)
    local sig = worldSignature(state)
    if sig ~= self.areaSig then self.areaSig, self.areas = sig, self:CollectAreas() end
    return
  end
  local sig = worldSignature(state)
  if sig == self.worldSig and not self.worldDirty then return end
  self.worldSig, self.worldDirty = sig, false
  release("world")
  if not db.arrow then return end
  if sig ~= self.areaSig then self.areaSig, self.areas = sig, self:CollectAreas() end

  for _, w in ipairs(ns.Adapter:GetMapWaypoints()) do
    if w.active and not w.isTarget then worldPin(Theme.TEX.dot, 12, "gold", 0.9, w.instance, w.wx, w.wy) end
  end

  for _, a in ipairs(self.areas or {}) do worldPin(Theme.TEX.dot, 36, "warn", 0.28, a.instance, a.wx, a.wy) end

  if db.mapLine then
    for _, line in ipairs(ns.Adapter:GetPathLines()) do
      local prev
      for _, p in ipairs(line.points) do
        local wx, wy, inst = HBD:GetWorldCoordinatesFromZone(p.x, p.y, line.zone)
        if wx then
          local cur = { wx = wx, wy = wy, instance = inst }
          if prev and prev.instance == inst then
            for _, d in ipairs(dotsBetween(prev, cur, 20, 80)) do
              worldPin(Theme.TEX.dot, 8, "gold", 0.45, inst, d.x, d.y)
            end
          end
          prev = cur
        end
      end
    end
    local pl = player()
    for _, leg in ipairs(routeLegs(state, pl)) do
      local token = Theme.TravelColor(leg.kind)
      local fromInst = leg.from.instance or pl.instance
      if fromInst == (leg.to.instance or fromInst) then
        -- durchgehende Punktlinie wie bei Zygor, gefärbt nach Reiseart
        for _, d in ipairs(dotsBetween(leg.from, leg.to, 25, WORLD_MAX_DOTS)) do
          worldPin(Theme.TEX.dot, 9, token, 0.85, fromInst, d.x, d.y)
        end
      end
      if leg.kind ~= "walk" then
        -- Flugmeister und Anlegestellen als Ringe in der Farbe der Reiseart
        worldPin(Theme.TEX.ring, 16, token, 1, fromInst, leg.from.wx, leg.from.wy)
        worldPin(Theme.TEX.ring, 16, token, 1, leg.to.instance or fromInst, leg.to.wx, leg.to.wy)
      end
    end
  end

  if state and state.point and state.point.wx then
    worldPin(Theme.TEX.ring, 22, "gold", 1, state.point.instance, state.point.wx, state.point.wy)
  end
  -- bei mehrteiliger Route zeigt der Pfeil auf einen Zwischenpunkt: Endziel zusätzlich markieren
  local legs = state and state.route and state.route.legs
  local final = legs and legs[#legs] and legs[#legs].to
  if legs and #legs > 1 and final and final.wx then
    worldPin(Theme.TEX.ring, 22, "turnin", 1, final.instance or state.point.instance, final.wx, final.wy)
  end
end

-- Bei Dauerfehler des Pfeils: eigene Karteneinträge entfernen und still bleiben
function MO:Disable()
  self.disabled = true
  if Pins then release("world"); release("mini") end
end

function MO:RefreshMini()
  release("mini")
  local db = ns.db.nav
  if not db.arrow then return end
  local pl = player()
  if not pl then return end
  self.lastMini = pl
  local state = ns.Navigator:GetState()

  for _, a in ipairs(self.areas or {}) do
    if ns.Geo.Distance(pl.wx, pl.wy, a.wx, a.wy) <= MINI_RADIUS + 100 then
      miniPin(Theme.TEX.dot, 22, "warn", 0.3, a.instance, a.wx, a.wy)
    end
  end

  if db.mapLine then
    -- aktuelle und folgende Abschnitte, soweit im Umkreis sichtbar (Farbe je Reiseart)
    for _, leg in ipairs(routeLegs(state, pl)) do
      local inst = leg.from.instance or pl.instance
      if inst ~= pl.instance or inst ~= (leg.to.instance or inst) then break end
      local token = Theme.TravelColor(leg.kind)
      local any = false
      for _, d in ipairs(dotsBetween(leg.from, leg.to, MINI_SPACING, 200)) do
        if ns.Geo.Distance(pl.wx, pl.wy, d.x, d.y) <= MINI_RADIUS then
          miniPin(Theme.TEX.dot, 6, token, 0.9, inst, d.x, d.y)
          any = true
        end
      end
      if not any then break end
    end
  end

  if state and state.point and state.point.wx then
    miniPin(Theme.TEX.ring, 16, "gold", 1, state.point.instance, state.point.wx, state.point.wy, true)
  end
end

function MO:Refresh()
  if not (HBD and Pins) or self.disabled then return end
  self:RefreshWorld()
  self:RefreshMini()
end

-- höchstens einmal pro Frame
function MO:Schedule()
  if self.scheduled then return end
  self.scheduled = true
  C_Timer.After(0, function()
    MO.scheduled = false
    local ok, err = pcall(MO.Refresh, MO)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end)
end

function MO:Start()
  HBD = LibStub("HereBeDragons-2.0", true)
  Pins = LibStub("HereBeDragons-Pins-2.0", true)
  if not (HBD and Pins) then return false end
  local function schedule() MO:Schedule() end
  for _, e in ipairs({ "NAV_CHANGED", "STEP_CHANGED", "GUIDE_CHANGED", "TASKS_UPDATED" }) do
    ns.On(ns.E[e], schedule)
  end
  -- Karte geöffnet: aufgeschobenen Neuaufbau nachholen
  local wm = _G.WorldMapFrame
  if wm and wm.HookScript then wm:HookScript("OnShow", schedule) end
  -- Minimap-Punkte folgen dem Spieler
  C_Timer.NewTicker(1, function()
    if MO.disabled then return end
    local pl = player()
    local last = MO.lastMini
    if pl and (not last or last.instance ~= pl.instance
      or ns.Geo.Distance(pl.wx, pl.wy, last.wx, last.wy) > MOVE_REFRESH) then
      local ok, err = pcall(MO.RefreshMini, MO)
      if not ok and ns.ReportError then ns.ReportError(err) end
    end
  end)
  self:Schedule()
  return true
end
