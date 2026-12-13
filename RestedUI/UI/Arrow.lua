local ADDON, ns = ...

-- RestedUI-Pfeil: Richtung, Entfernung, Ankunftszeit, Routenhinweis.
local Arrow = {}
ns.Arrow = Arrow

local W, Theme = ns.W, ns.Theme
local TICK = 0.05 -- höchstens 20 Aktualisierungen pro Sekunde
-- Ruhestein-Symbol: das Bild aus dem Spiel (wie in der Tasche), Rand etwas beschnitten
local HEARTH_ICON = "Interface\\Icons\\INV_Misc_Rune_01"
local TRANSIT_ICON = { ship = "ship", zeppelin = "zeppelin", tram = "tram" }
local HBD

local function unit() return ns.Geo.Unit() end

-- Der Flug, in dem wir gerade sitzen, laut RestedXP – nicht ein alter Eintrag eines früheren Flugs
-- (RestedXP vergisst lastFlightDest nie): Flugzeit + 30 s Spielraum, ohne Flugzeit höchstens 30 min
local function currentFlight()
  local fi = ns.Adapter:GetFlightInfo()
  if not fi then return nil end
  local age = GetTime() - fi.started
  if age < 0 or age > (fi.sec and fi.sec + 30 or 1800) then return nil end
  return fi
end

-- Flugpunkte von RestedXP, höchstens alle 30 s neu gelesen (nach dem Lernen sofort: Arrow.resetNodes)
local nodes, nodesAt = {}, -100
local function flightNodes()
  local now = GetTime()
  if now - nodesAt > 30 then nodes, nodesAt = ns.Adapter:GetFlightNodes(), now end
  return nodes
end

-- eigenes Ziel statt RestedXPs: „Hin“ aus „Bevor du gehst“ (kurz, im Ort), dann gelenkter Vorschritt
local function ownTarget()
  return (ns.Departure and ns.Departure:GetNavTarget())
    or (ns.QuestService and ns.QuestService.deps and ns.QuestService:GetNavTarget())
end

-- … vor RestedXPs Ziel, Fundgebiet als Rückfall
local function navTarget()
  return ownTarget() or Arrow:GuideTarget() or Arrow:DetourTarget()
    or (ns.MapOverlay and ns.MapOverlay:GetAreaTarget())
end

-- im Flug: tatsächlich gewählter Landeplatz (von der Flugkarte), für Linie und „Im Flug nach …“.
-- RestedXP merkt sich jeden Flug (Ziel, Start, Flugzeit); eigener Haken auf TakeTaxiNode als Rückfall
local function taxiDest()
  local fi = currentFlight()
  local id = (fi and fi.dest) or (ns.TaxiHint and ns.TaxiHint:DestId())
  local list = flightNodes()
  if id then
    for _, n in ipairs(list) do if n.id == id then return n end end
  end
  -- Rückfall: Ziel des gerade abgehakten Flug-Schritts („Fliegt nach Westfall“)
  local okL, loc = pcall(ns.Adapter.GetRecentFlyLocation, ns.Adapter)
  return okL and ns.Route.FlyNode(loc, list) or nil
end

-- Restflugzeit: RestedXPs Flugzeit, selbst gemessene oder geschätzte (dann „ca.“)
local function taxiLeft()
  local cur = ns.FlightTimes and ns.FlightTimes:Current()
  if cur and cur.left then return cur.left, cur.approx end
  local fi = currentFlight()
  if not (fi and fi.sec) then return nil end
  return math.max(0, fi.sec - (GetTime() - fi.started))
end

-- Schiffe/Zeppeline/Tram und Portal-Inseln (Teldrassils Krone mit Darnassus), einmal in Weltkoordinaten
local edgesCache, islandsCache
local function zonePoint(map, x, y) return ns.Geo.ZonePoint(HBD, map, x, y) end
local function edges()
  if not edgesCache and ns.Transports and HBD then
    edgesCache = ns.Transports.Edges(UnitFactionGroup and UnitFactionGroup("player"), zonePoint)
  end
  return edgesCache
end
local function islands()
  if not islandsCache and ns.Transports and HBD then islandsCache = ns.Transports.Islands(zonePoint) end
  return islandsCache
end

-- Flugpunkt gelernt oder Flugkarte offen (RestedXP trägt bekannte Flugpunkte dabei ein): Liste neu lesen
-- und sofort neu planen (Spieltest Gadgetzan: Pfeil zeigte nach dem Lernen weiter den Fußweg)
function Arrow:WatchTaxiMap()
  self.resetNodes = function() nodesAt = -100 end
  if not CreateFrame or self.taxiWatch then return end
  local w = CreateFrame("Frame")
  w:RegisterEvent("TAXIMAP_OPENED")
  w:RegisterEvent("UI_INFO_MESSAGE")
  w:SetScript("OnEvent", function(_, event, a1, a2)
    local msg = a2 or a1 -- (Typ, Text); ältere Clients nur Text
    if event == "UI_INFO_MESSAGE" and not (msg == _G.ERR_NEWTAXIPATH or msg == _G.ERR_TAXINOPATHS) then return end
    -- RestedXP zuerst eintragen lassen
    C_Timer.After(0.3, function()
      if Arrow.resetNodes then Arrow.resetNodes() end
      ns.Navigator:Invalidate()
    end)
  end)
  self.taxiWatch = w
end

-- Navigator mit den echten WoW-Funktionen verbinden
function Arrow:ConnectNavigator()
  HBD = LibStub("HereBeDragons-2.0", true)
  nodes, nodesAt, edgesCache, islandsCache = {}, -100, nil, nil
  ns.Navigator:SetDeps({
    playerPos = function() return ns.Geo.PlayerPoint(HBD) end,
    target = navTarget,
    onTaxi = function() return UnitOnTaxi and UnitOnTaxi("player") end,
    nodes = flightNodes,
    flightTime = function(a, b) return ns.Adapter:GetFlightTime(a, b) end,
    taxiDest = taxiDest,
    taxiLeft = taxiLeft,
    edges = edges,
    islands = islands,
    speed = function() return ns.Geo.PlayerSpeed() end,
    -- Guide-Kette (.goto-Zwischenpunkte) nur, wenn der Pfeil RestedXPs Ziel folgt
    chain = function() return ownTarget() and {} or ns.Adapter:GetArrowChain() end,
    -- Guide-Punkte vor dem Ziel (der Weg dorthin, z. B. über einen Pass), nur wenn der Pfeil genau RestedXPs Ziel folgt
    via = function()
      if ownTarget() or not Arrow:GuideTarget() then return nil end
      return ns.Adapter:GetArrowVia()
    end,
    -- im Questgebiet des Schritts gilt das Ziel als erreicht (Fundorte aus Questie)
    inArea = function(player, target)
      return ns.MapOverlay and ns.QuestieData and ns.MapOverlay:InTargetArea(player, target) or false
    end,
    opts = function() return ns.db.nav end,
    -- Ruhestein (wie Zygor): bereit, Heimatort, sieht der Guide ihn gerade vor?
    hearth = function() return ns.Hearth and ns.Hearth.Info() or nil end,
    travel = function() if ns.Hearth then return ns.Hearth.Travel() end end,
  })
  if ns.Hearth then ns.Hearth:Start() end
  if ns.HearthButton then ns.HearthButton:Start() end
  self:WatchTaxiMap()
end

function Arrow:Create()
  if self.frame then return self.frame end
  local db = ns.db.nav
  local f = CreateFrame("Frame", "RestedUIArrow", UIParent)
  f:SetSize(160, 96)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(false) -- nur der Pfeil selbst ist greifbar (sonst blockiert die Fläche Mausklicks)
  local p = db.arrowPoint
  f:SetPoint(p[1], UIParent, p[3], p[4], p[5])
  f:SetScale(db.arrowScale or 1)

  f.hint = W.Text(f, 11, "semibold", "gold")
  f.hint:SetPoint("TOP", 0, 0)
  f.hint:SetJustifyH("CENTER")
  f.hint:SetWordWrap(false)

  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetTexture(Theme.TEX.arrow)
  f.tex:SetSize(48, 48)
  f.tex:SetPoint("TOP", 0, -16)
  f.tex:SetVertexColor(Theme.ArrowRGB(ns.db.nav.arrowColor))

  local function dragStart() if not ns.db.window.locked then f:StartMoving() end end
  local function dragStop()
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint(1)
    ns.db.nav.arrowPoint = { p, "UIParent", rp, x, y }
  end
  local grab = CreateFrame("Frame", nil, f)
  grab:SetAllPoints(f.tex)
  grab:EnableMouse(true)
  grab:RegisterForDrag("LeftButton")
  grab:SetScript("OnDragStart", dragStart)
  grab:SetScript("OnDragStop", dragStop)

  -- Ruhestein: Spiel-Icon im abgerundeten Rahmen; ein Klick darauf benutzt ihn (HearthButton)
  f.stone = W.Panel(f, 8, "card", "turnin")
  f.stone:SetSize(50, 50)
  -- am Fenster, nicht an der Pfeil-Grafik: der sichere Klick-Knopf darf nicht über eine Grafik verankert
  -- sein (Spieltest: „Cannot anchor protected frames to regions“); Mitte = Mitte des Pfeils (TOP -16, 48 hoch)
  f.stone:SetPoint("CENTER", f, "TOP", 0, -40)
  f.stone.icon = f.stone:CreateTexture(nil, "ARTWORK")
  f.stone.icon:SetTexture(HEARTH_ICON)
  f.stone.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.stone.icon:SetPoint("TOPLEFT", 4, -4)
  f.stone.icon:SetPoint("BOTTOMRIGHT", -4, 4)
  f.stone:Hide()
  if ns.HearthButton then
    ns.HearthButton.onDragStart, ns.HearthButton.onDragStop = dragStart, dragStop
  end

  -- was am Ziel zu tun ist (wie RestedXP/Zygor), darunter Entfernung · Zeit
  f.goal = W.Text(f, 12, "semibold", "text")
  f.goal:SetPoint("TOP", f.tex, "BOTTOM", 0, -4)
  f.goal:SetWidth(260)
  f.goal:SetJustifyH("CENTER")
  f.goal:SetShadowOffset(1, -1)
  f.info = W.Text(f, 11, "semibold", "muted")
  f.info:SetPoint("TOP", f.goal, "BOTTOM", 0, -3)
  f.info:SetJustifyH("CENTER")
  f.info:SetShadowOffset(1, -1)
  f.hint:SetShadowOffset(1, -1)

  -- „Bevor du gehst“: kurzer Hinweis unter dem Pfeil, Klick zeigt die Liste im Guide-Fenster
  local pill = CreateFrame("Button", nil, f)
  W.Decorate(pill, 13, "warnBg", "warn")
  pill:SetHeight(26)
  pill:SetPoint("TOP", f.info, "BOTTOM", 0, -8)
  pill.icon = pill:CreateTexture(nil, "ARTWORK")
  ns.W.SetIcon(pill.icon, Theme.Icon("leave"), 13)
  pill.icon:SetPoint("LEFT", 11, 0)
  pill.icon:SetVertexColor(Theme.RGBA("warn"))
  pill.text = W.Text(pill, 11, "semibold", "text")
  pill.text:SetPoint("LEFT", pill.icon, "RIGHT", 7, 0)
  pill.text:SetWordWrap(false)
  pill:SetScript("OnClick", function()
    if ns.GuideWindow and ns.GuideWindow.FocusDeparture then ns.GuideWindow:FocusDeparture() end
  end)
  pill:Hide()
  f.pill = pill
  f:Hide()
  self.frame = f

  -- eigener Taktgeber: läuft auch, wenn der Pfeil gerade versteckt ist
  local driver = CreateFrame("Frame")
  local acc = 0
  driver:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < TICK then return end
    acc = 0
    local ok, err = pcall(Arrow.Update, Arrow)
    if not ok then Arrow:Fail(err) end
  end)
  self.driver = driver
  return f
end

-- Ruhestein-Modus an/aus: Spiel-Icon mit Klick-Knopf statt Pfeil
function Arrow:ShowStone(on)
  local f = self.frame
  if on then f.tex:Hide() end
  f.stone:SetShown(on and true or false)
  if ns.HearthButton then pcall(ns.HearthButton.Set, ns.HearthButton, on and f.stone or nil) end
end

function Arrow:Update()
  local f = self.frame
  if not ns.NavShown() or not ns.Navigator.deps then self:ShowStone(false); f:Hide(); return end
  local s = ns.Navigator:Compute(GetTime())
  -- Pfeil aus, Weg auf der Karte an: weiter rechnen (Kartenlinie), aber keinen Pfeil zeigen
  if s.status == "none" or not ns.ArrowShown() then self:ShowStone(false); f:Hide(); return end
  f:Show()
  self:ShowStone(s.hearth and true or false)
  f.hint:SetText(s.hint or "")
  self:UpdateGoal()
  self:UpdatePill(s)

  -- im Flug: Flugsymbol statt Pfeil, darunter Entfernung zum Ziel und Restflugzeit
  if s.status == "taxi" and s.point then
    f.tex:SetTexture(Theme.Icon("fly"))
    f.tex:SetRotation(0)
    f.tex:SetVertexColor(Theme.RGBA("turnin"))
    f.tex:Show()
    local text = s.dist and ns.Geo.FormatDistance(s.dist, unit()) or ""
    local left = ns.Geo.FormatTime(s.flightLeft)
    if left and s.flightApprox then left = string.format(ns.L.APPROX_TIME, left) end
    if left then
      local landing = string.format(ns.L.NAV_LANDING_IN, left)
      text = text ~= "" and (text .. "  ·  " .. landing) or landing
    end
    f.info:SetText(text)
    self.flying = true
    return
  end
  -- unterwegs auf Schiff, Zeppelin oder Tram: Symbol der Fahrt statt Pfeil (Spieltest: Tiefenbahn leer)
  if s.status == "transit" and TRANSIT_ICON[s.kind] then
    f.tex:SetTexture(Theme.Icon(TRANSIT_ICON[s.kind]))
    f.tex:SetRotation(0)
    f.tex:SetVertexColor(Theme.RGBA(Theme.TravelColor(s.kind)))
    f.tex:Show()
    f.info:SetText("")
    self.flying = true
    return
  end
  -- Ruhestein: Spiel-Icon statt Pfeil (ShowStone), darunter Entfernung zum Ziel und Ankunftszeit
  if s.hearth then
    local text = s.dist and ns.Geo.FormatDistance(s.dist, unit()) or ""
    local eta = ns.Geo.FormatTime(s.eta)
    if eta then text = text ~= "" and (text .. "  ·  " .. eta) or eta end
    f.info:SetText(text)
    return
  end
  if self.flying then
    self.flying = false
    f.tex:SetTexture(Theme.TEX.arrow)
  end
  if s.status ~= "ok" then
    f.tex:Hide()
    f.info:SetText("")
    return
  end
  f.tex:Show()
  local text = ns.Geo.FormatDistance(s.dist or 0, unit())
  local eta = ns.Geo.FormatTime(s.eta)
  if eta then text = text .. "  ·  " .. eta end
  f.info:SetText(text)

  if s.arrived then
    f.tex:SetVertexColor(Theme.RGBA("turnin"))
  else
    f.tex:SetVertexColor(Theme.ArrowRGB(ns.db.nav.arrowColor))
  end
  if HBD and s.point then
    local pl = ns.Geo.PlayerPoint(HBD)
    local angle = pl and HBD:GetWorldVector(pl.instance, pl.wx, pl.wy, s.point.wx, s.point.wy)
    local facing = ns.Geo.PlayerFacing()
    if angle and facing then f.tex:SetRotation(angle - facing) end
  end
end

-- „Bevor du gehst“: Hinweis zeigen, solange die Liste offen ist (nicht im Flug, nicht während „Hin“)
function Arrow:UpdatePill(s)
  local pill = self.frame.pill
  local D = ns.Departure
  local st = D and D.state
  local show = st and st.visible and st.summary and not D.errand
    and s.status ~= "taxi" and s.status ~= "transit"
  if not show then pill:Hide(); return end
  if pill.summary ~= st.summary then
    pill.summary = st.summary
    -- Stichworte nach dem Punkt gedämpft (Mockup)
    local text = st.summary:gsub(" · (.*)$", " |c" .. Theme.Hex("muted") .. "· %1|r", 1)
    pill.text:SetText(text)
    pill:SetWidth(math.ceil(pill.text:GetStringWidth()) + 11 + 13 + 7 + 14)
  end
  pill:Show()
end

-- RestedXPs Ziel – außer du bist schon am Ziel eines Boot-/Zeppelin-Schritts und es liegt auf dem anderen
-- Kontinent (dann nicht zurück zum Anleger oder zum Flug dorthin; einmal pro Sekunde geprüft). Der Boot-Schritt
-- ist dann oft schon erledigt und nicht mehr aktiv: der aktuelle und die zwei Schritte davor zählen mit
function Arrow:GuideTarget()
  local t = ns.Adapter:GetArrowTarget()
  if not (t and ns.Hearth and ns.Hearth.StaleTarget) then return t end
  local now = GetTime()
  if not (self.arrivedAt and now - self.arrivedAt < 1) then
    self.arrivedAt = now
    local A = ns.Adapter
    local ok, steps = pcall(A.GetActiveSteps, A)
    steps = ok and steps or {}
    local cur = A:GetCurrentIndex()
    for i = (cur or 0) - 2, cur or 0 do
      local okS, s = pcall(A.GetStepAt, A, i)
      if okS and s then steps[#steps + 1] = s end
    end
    self.arrived = ns.Hearth.StaleTarget(steps, ns.Hearth.Zones(), t, ns.Geo.PlayerPoint(HBD))
  end
  if self.arrived then return nil end
  return t
end

-- Ruhestein-Schritt, aber der Ruhestein führt woanders hin: zum Ort des nächsten Schritts
-- (einmal pro Sekunde bestimmt, liest Schritte)
function Arrow:DetourTarget()
  if ns.db and ns.db.nav and ns.db.nav.hearthDetour == false then self.detour = nil; return nil end
  local now = GetTime()
  if not (self.detourAt and now - self.detourAt < 1) then
    self.detourAt = now
    local ok, t = pcall(ns.Hearth and ns.Hearth.DetourTarget or function() end, ns.Hearth)
    self.detour = ok and t or nil
  end
  return self.detour
end

-- Ziel-Zeile höchstens zweimal pro Sekunde neu bestimmen (liest Schritte und Vorschritte)
local GOAL_EVERY = 0.5
function Arrow:UpdateGoal()
  local now = GetTime()
  if self.goalAt and now - self.goalAt < GOAL_EVERY then return end
  self.goalAt = now
  -- „Hin“ läuft: „Reparieren: Christi Galvanis“ statt des Guide-Texts
  local errand = ns.Departure and ns.Departure:ErrandGoal()
  if errand then self.frame.goal:SetText(errand); return end
  local QS = ns.QuestService
  local ok, steps = pcall(ns.Adapter.GetActiveSteps, ns.Adapter)
  local nav = ns.Navigator and ns.Navigator:GetState()
  local step = ok and ns.ViewModel.TargetStep(steps, ns.NavGoalStep(nav),
    ns.Adapter:GetCurrentIndex()) or nil
  local title, tasks = ns.ViewModel.TargetInfo(QS and QS.presteps, step)
  -- Ziel aus einem Nebenbei-Schritt (RestedXP stellt sie vor den aktuellen): „Nebenbei:“ davor, in Gold
  local side = ok and ns.ViewModel.SideTarget(steps, ns.NavGoalStep(nav),
    ns.Adapter:GetCurrentIndex())
  local goal = ns.ViewModel.ArrowGoal(title, tasks, side ~= nil) or ""
  -- Pfeil führt am Ruhestein vorbei: sagen, wohin statt „Ruhestein nach …“
  local det = self.detour
  if det and nav and nav.point and nav.point.detour then
    local okU, up = pcall(ns.Adapter.GetUpcomingSteps, ns.Adapter, ns.Adapter:GetCurrentIndex() or 0, 5)
    local dstep
    for _, s in ipairs(okU and up or {}) do if s.index == det.stepIndex then dstep = s end end
    local dt, dtasks = ns.ViewModel.TargetInfo(nil, dstep)
    goal = string.format(ns.L.HEARTH_DETOUR_GOAL, ns.ViewModel.ArrowGoal(dt, dtasks, false) or det.detour)
  end
  -- Boot/Zeppelin/Flug zum Heimatort, Ruhestein bereit (wie Zygor): „Ruhestein nach Booty Bay (statt Boot)“
  local okT, trip = pcall(ns.Hearth and ns.Hearth.TripTask or function() end, ok and steps or nil)
  if okT and trip and not (nav and nav.status == "taxi") then
    local kind = ns.Hearth.TripKind(trip)
    local key = kind == "zeppelin" and "HEARTH_ZEPPELIN_GOAL" or kind == "fly" and "HEARTH_FLY_GOAL" or "HEARTH_BOAT_GOAL"
    goal = string.format(ns.L[key], ns.Hearth.Bind() or "?")
  end
  -- im Flug mit weiterer Reise nach der Landung (Schiff, Portal …): das kommt als Nächstes, nicht der Guide-Text
  if nav and nav.status == "taxi" and nav.nextHint then
    goal = string.format(ns.L.ARROW_THEN, nav.nextHint)
    side = true
  end
  if side then goal = (goal:gsub("^(.-:)", "|c" .. Theme.Hex("gold") .. "%1|r", 1)) end
  -- NPC des Schritts läuft herum (Questie-Laufweg): „· läuft herum“ / „· in Sichtweite“
  local hint = ns.Patrol and goal ~= "" and not side and ns.Patrol:GoalHint(step)
  if hint then goal = goal .. " · |c" .. Theme.Hex("muted") .. hint .. "|r" end
  -- Fokus-Modus: die Pille zeigt die Aufgabe schon
  if ns.FocusShown() then goal = ns.ViewModel.FocusGoal(goal, ns.FocusBar and ns.FocusBar.taskText) or "" end
  self.frame.goal:SetText(goal)
end

-- Dauerfehler: einmal melden, eigenen Pfeil stoppen, RestedXPs Pfeil zurückgeben
-- (sonst 20 Fehlermeldungen pro Sekunde und kein Pfeil).
function Arrow:Fail(err)
  if self.driver then self.driver:SetScript("OnUpdate", nil) end
  if self.frame then self.frame:Hide() end
  ns.navigationReady = false
  if ns.ReportError then ns.ReportError(err) end
  pcall(ns.Adapter.SetRXPNavigationVisible, ns.Adapter, true)
  if ns.MapOverlay then pcall(ns.MapOverlay.Disable, ns.MapOverlay) end
end

function Arrow:ApplyPosition()
  local f = self.frame
  local p = ns.db.nav.arrowPoint or ns.DEFAULTS.nav.arrowPoint
  if not (f and p) then return end
  f:ClearAllPoints()
  f:SetPoint(p[1], UIParent, p[3], p[4], p[5])
end

-- inPlace (Regler): Mitte bleibt stehen, der Pfeil wird an Ort und Stelle kleiner oder größer.
-- Ohne (Profilwechsel): die gespeicherte Lage gehört schon zur neuen Skalierung.
function Arrow:ApplyScale(inPlace)
  local f = self.frame
  if f then
    local db, new = ns.db.nav, ns.db.nav.arrowScale or 1
    if inPlace then
      db.arrowPoint = ns.ScaledPoint(db.arrowPoint or ns.DEFAULTS.nav.arrowPoint,
        f:GetWidth(), f:GetHeight(), f:GetScale(), new, "CENTER")
    end
    f:SetScale(new)
    self:ApplyPosition()
  end
  if W.FitBorders then W.FitBorders() end
end
