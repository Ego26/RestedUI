local ADDON, ns = ...

-- Flugkarte (Spieltest: „wenn ich fliegen muss, zeig mir wo ich hinfliegen muss“, wie Zygor):
-- das Ziel auf der Flugkarte mit pulsierendem Goldring und „Flieg nach <Ort>“ markieren.
-- Ziel: eigene Route (Flug-Abschnitt) vor „.fly Ort“ des aktiven Schritts (ViewModel.TaxiDestination).
local TaxiHint = {}
ns.TaxiHint = TaxiHint

local W, Theme = ns.W, ns.Theme
local PULSE_SEC = 1.1

-- Knoten der offenen Flugkarte: Platz, Knotennummer, Spielname, erreichbar
local function taxiNodes()
  local out, ids = {}, {}
  local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if mapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
    local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
    for _, v in ipairs(ok and list or {}) do
      if v.slotIndex then ids[v.slotIndex] = v.nodeID end
    end
  end
  for i = 1, (NumTaxiNodes and NumTaxiNodes() or 0) do
    out[#out + 1] = { slot = i, id = ids[i], name = TaxiNodeName(i),
                      reachable = TaxiNodeGetType(i) == "REACHABLE" }
  end
  return out
end

-- Flug-Abschnitt der eigenen Route (Navigator) → Zielknoten
local function routeNodeId()
  local s = ns.Navigator and ns.Navigator:GetState()
  for _, leg in ipairs(s and s.route and s.route.legs or {}) do
    if leg.kind == "fly" and leg.to and leg.to.id then return leg.to.id end
  end
  return nil
end

-- Ziel des Flug-Schritts noch nicht gelernt: erster Flug der eigenen Planung dorthin (Flugpunkt-Netz wie der Pfeil)
local function plannedNodeId(location)
  local N, R = ns.Navigator, ns.Route
  local d = N and N.deps
  if not (location and d and d.playerPos and R and R.FlyNode and R.Plan and ns.Adapter.GetFlightNodes) then return nil end
  local dest = R.FlyNode(location, ns.Adapter:GetFlightNodes())
  local player = d.playerPos()
  if not (dest and dest.wx and player and player.wx) then return nil end
  local speed = d.speed and d.speed() or 0
  local r = R.Plan(player, dest, d.nodes(), d.flightTime, speed > 0 and speed or 7, d.opts and d.opts() or nil,
    d.edges and d.edges() or nil, d.islands and d.islands() or nil)
  for _, leg in ipairs(r and r.legs or {}) do
    if leg.kind == "fly" and leg.to and leg.to.id then return leg.to.id end
  end
  return nil
end

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(40, 40)
  f.ring = f:CreateTexture(nil, "OVERLAY")
  f.ring:SetTexture(Theme.TEX.ring)
  f.ring:SetPoint("CENTER")
  f.ring:SetVertexColor(Theme.RGBA("gold"))
  -- Schild mit „Flieg nach …“ über dem Knoten (Text auf demselben Rahmen wie die Fläche)
  f.chip = CreateFrame("Frame", nil, f)
  W.Decorate(f.chip, 8, "bg", "gold", 0.95)
  f.chip.text = W.Text(f.chip, 12, "semibold", "text")
  f.chip.text:SetPoint("CENTER")
  f.chip.text:SetWordWrap(false)
  f.chip:SetPoint("BOTTOM", f, "TOP", 0, 2)
  local t = 0
  f:SetScript("OnUpdate", function(self, dt)
    t = (t + dt) % PULSE_SEC
    local k = 0.5 + 0.5 * math.cos(t / PULSE_SEC * 2 * math.pi)
    self.ring:SetAlpha(0.45 + 0.55 * k)
    local s = 34 + 10 * k
    self.ring:SetSize(s, s)
  end)
  return f
end

function TaxiHint:Show()
  local frame = _G.TaxiFrame
  if not frame then return end
  local location, hint = ns.Adapter:GetFlyLocation()
  local want = { nodeId = routeNodeId(), location = location, hint = hint }
  if not (want.nodeId or want.location) then return self:Hide() end
  -- Ersatz, falls das Ziel des Guides nicht auf der Karte steht (Spieltest Feathermoon → Thalanaar)
  if location and not want.nodeId then
    local ok, id = pcall(plannedNodeId, location)
    want.planned = ok and id or nil
  end
  local slot, label = ns.ViewModel.TaxiDestination(taxiNodes(), want, ns.Adapter:GetFlightNames())
  local button = slot and _G["TaxiButton" .. slot]
  if not button then return self:Hide() end
  local f = self.frame or create(frame)
  self.frame = f
  f:SetParent(frame)
  f:SetFrameLevel(button:GetFrameLevel() + 5)
  f:ClearAllPoints()
  f:SetPoint("CENTER", button, "CENTER")
  f.chip.text:SetText(label or "")
  f.chip:SetSize(f.chip.text:GetStringWidth() + 20, f.chip.text:GetStringHeight() + 10)
  f:Show()
end

function TaxiHint:Hide()
  if self.frame then self.frame:Hide() end
end

-- tatsächliches Flugziel (Knotennummer) für Linie und Hinweis im Flug; nach der Landung vergessen
function TaxiHint:DestId() return self.destId end

function TaxiHint:Start()
  if hooksecurefunc and _G.TakeTaxiNode then
    hooksecurefunc("TakeTaxiNode", function(slot)
      TaxiHint.destId = nil
      local ok, list = pcall(taxiNodes)
      for _, n in ipairs(ok and list or {}) do
        if n.slot == slot then TaxiHint.destId = n.id end
      end
    end)
  end
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("TAXIMAP_OPENED")
  ev:RegisterEvent("TAXIMAP_CLOSED")
  ev:RegisterEvent("PLAYER_CONTROL_GAINED")
  local function show()
    if not TaxiHint.open then return end
    local ok, err = pcall(TaxiHint.Show, TaxiHint)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
  ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_CONTROL_GAINED" then TaxiHint.destId = nil; return end
    if event == "TAXIMAP_CLOSED" then TaxiHint.open = false; return TaxiHint:Hide() end
    TaxiHint.open = true
    -- erst nach Blizzards Aufbau der Knoten-Knöpfe (gleiches Ereignis)
    if C_Timer and C_Timer.After then C_Timer.After(0, show) else show() end
  end)
  -- Spieltest Theramore: beim Öffnen trägt RestedXP die Flugpunkte erst ein, danach plant RestedUI neu
  -- („Flieg nach Gadgetzan“) → bei offener Flugkarte mit der neuen Route neu markieren
  if ns.On and ns.E then ns.On(ns.E.NAV_CHANGED, show) end
end
