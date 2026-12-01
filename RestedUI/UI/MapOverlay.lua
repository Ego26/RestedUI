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

-- Linien (Teil 6): dünne durchgehende Linien zwischen unsichtbaren Ankerpunkten. Die Anker
-- sind normale Pins – HereBeDragons schiebt sie bei Zoom, Verschieben und Minimap-Drehung mit,
-- die Linien folgen ihnen von selbst.
local lineHosts = {}
local linePools = { world = { items = {}, used = 0 }, mini = { items = {}, used = 0 } }

local function lineHost(kind)
  if lineHosts[kind] ~= nil then return lineHosts[kind] or nil end
  local parent
  if kind == "world" then
    local wm = _G.WorldMapFrame
    parent = wm and ((wm.ScrollContainer and wm.ScrollContainer.Child) or (wm.GetCanvas and wm:GetCanvas()))
  else
    parent = _G.Minimap
  end
  if not (parent and CreateFrame) then return nil end
  local h = CreateFrame("Frame", nil, parent)
  if not h.CreateLine then lineHosts[kind] = false; return nil end
  h:SetAllPoints(parent)
  h:SetFrameLevel(parent:GetFrameLevel() + 2)
  lineHosts[kind] = h
  return h
end

-- Weltkarte: Linien direkt unter den Pins (AREA_POI), über Karte und Erkundungsgrafik
local function placeWorldLines()
  local h = lineHosts.world
  local wm = _G.WorldMapFrame
  if not (h and wm and wm.GetPinFrameLevelsManager) then return end
  local ok, lvl = pcall(function()
    return wm:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_AREA_POI")
  end)
  if ok and lvl then h:SetFrameLevel(math.max(h:GetParent():GetFrameLevel() + 1, lvl - 1)) end
end

local function releaseLines(kind)
  local p = linePools[kind]
  for i = 1, p.used do p.items[i]:Hide() end
  p.used = 0
end

local function drawLine(kind, a, b, r, g, bl, alpha, thick)
  local host = lineHost(kind)
  if not host then return end
  local p = linePools[kind]
  p.used = p.used + 1
  local l = p.items[p.used]
  if not l then
    l = host:CreateLine(nil, "ARTWORK")
    p.items[p.used] = l
  end
  l:SetColorTexture(r, g, bl, alpha)
  l:SetThickness(thick)
  l:ClearAllPoints()
  l:SetStartPoint("CENTER", a, 0, 0)
  l:SetEndPoint("CENTER", b, 0, 0)
  l:Show()
end

local function release(kind)
  local p = pools[kind]
  for i = 1, p.used do p.items[i]:Hide() end
  p.used = 0
  releaseLines(kind)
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

-- Linienstück A→B in der Farbe der Reiseart: dezente dunkle Kante + dünne Farblinie
local function routeLine(kind, inst, ax, ay, bx, by, token, alpha, thick)
  if not lineHost(kind) then return false end
  local function addPin(x, y)
    local f = acquire(kind, Theme.TEX.dot, 1, 0, 0, 0, 0)
    if kind == "world" then
      Pins:AddWorldMapIconWorld(MO.world, f, inst, x, y, SHOW())
    else
      Pins:AddMinimapIconWorld(MO.mini, f, inst, x, y, false)
    end
    return f
  end
  local a, b = addPin(ax, ay), addPin(bx, by)
  local r, g, bl = Theme.RGBA(token)
  drawLine(kind, a, b, 0, 0, 0, 0.22 * alpha, thick + 2)
  drawLine(kind, a, b, r, g, bl, alpha, thick)
  return true
end

-- sichtbarer Radius der Minimap in Yards (Werte wie HereBeDragons-Pins)
local MINI_SIZE = {
  indoor = { [0] = 300, 240, 180, 120, 80, 50 },
  outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 6, 200, 133 + 1 / 3 },
}
local function miniRadius()
  if C_Minimap and C_Minimap.GetViewRadius then
    local ok, r = pcall(C_Minimap.GetViewRadius)
    if ok and r then return r end
  end
  local mm = _G.Minimap
  local zoom = mm and mm:GetZoom() or 0
  local indoors = (GetCVar and tonumber(GetCVar("minimapZoom")) == zoom) and "outdoor" or "indoor"
  return (MINI_SIZE[indoors][zoom] or 400) / 2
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
          if prev and prev.instance == inst
             and not routeLine("world", inst, prev.wx, prev.wy, cur.wx, cur.wy, "gold", 0.55, 2) then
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
        -- dünne durchgehende Linie, gefärbt nach Reiseart (Rückfall ohne Linien-API: Punkte)
        if not routeLine("world", fromInst, leg.from.wx, leg.from.wy, leg.to.wx, leg.to.wy, token, 0.95, 2.5) then
          for _, d in ipairs(dotsBetween(leg.from, leg.to, 25, WORLD_MAX_DOTS)) do
            worldPin(Theme.TEX.dot, 9, token, 0.85, fromInst, d.x, d.y)
          end
        end
      end
      if leg.kind ~= "walk" then
        -- Flugmeister und Anlegestellen als kleine Ringe in der Farbe der Reiseart
        worldPin(Theme.TEX.ring, 12, token, 1, fromInst, leg.from.wx, leg.from.wy)
        worldPin(Theme.TEX.ring, 12, token, 1, leg.to.instance or fromInst, leg.to.wx, leg.to.wy)
      end
    end
  end

  placeWorldLines()
  if state and state.point and state.point.wx then
    worldPin(Theme.TEX.ring, 17, "gold", 1, state.point.instance, state.point.wx, state.point.wy)
  end
  -- bei mehrteiliger Route zeigt der Pfeil auf einen Zwischenpunkt: Endziel zusätzlich markieren
  local legs = state and state.route and state.route.legs
  local final = legs and legs[#legs] and legs[#legs].to
  if legs and #legs > 1 and final and final.wx then
    worldPin(Theme.TEX.ring, 17, "turnin", 1, final.instance or state.point.instance, final.wx, final.wy)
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
      if lineHost("mini") then
        -- Rand mit Abstand, damit die Enden beim Laufen (Neuberechnung alle 10 yd) im Kreis bleiben
        local r = miniRadius()
        r = math.max(10, math.min(r * 0.92, r - MOVE_REFRESH - 2))
        local x1, y1, x2, y2 = ns.Geo.ClipSegment(leg.from.wx, leg.from.wy, leg.to.wx, leg.to.wy, pl.wx, pl.wy, r)
        if x1 then
          routeLine("mini", inst, x1, y1, x2, y2, token, 0.95, 2)
          any = true
        end
      else
        for _, d in ipairs(dotsBetween(leg.from, leg.to, MINI_SPACING, 200)) do
          if ns.Geo.Distance(pl.wx, pl.wy, d.x, d.y) <= MINI_RADIUS then
            miniPin(Theme.TEX.dot, 6, token, 0.9, inst, d.x, d.y)
            any = true
          end
        end
      end
      if not any then break end
    end
  end

  if state and state.point and state.point.wx then
    miniPin(Theme.TEX.ring, 13, "gold", 1, state.point.instance, state.point.wx, state.point.wy, true)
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
    local zoom = _G.Minimap and _G.Minimap:GetZoom()
    if pl and (not last or last.instance ~= pl.instance or zoom ~= MO.lastZoom
      or ns.Geo.Distance(pl.wx, pl.wy, last.wx, last.wy) > MOVE_REFRESH) then
      MO.lastZoom = zoom
      local ok, err = pcall(MO.RefreshMini, MO)
      if not ok and ns.ReportError then ns.ReportError(err) end
    end
  end)
  self:Schedule()
  return true
end
