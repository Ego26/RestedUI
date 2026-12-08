local ADDON, ns = ...

-- Ruhestein (Reiseart wie bei Zygor). Das Spiel nennt nur den Namen des Heimatorts (GetBindLocation),
-- keine Koordinaten: RestedUI merkt sich den Ort je Charakter beim Setzen (am Gastwirt) und nach jeder
-- Ruhestein-Reise (Ankunft). Ob der Guide ihn gerade vorsieht, steht in RestedXPs „.hs“-Schritten.
local H = {}
ns.Hearth = H

H.ITEM, H.SPELL = 6948, 8690
H.ARRIVE_WINDOW = 90 -- s nach dem Zauber: Ankunft lernen

function H.Learn(store, name, point)
  if not (store and type(name) == "string" and name ~= "" and point and point.wx and not point.stale) then
    return false
  end
  store[name] = { wx = point.wx, wy = point.wy, instance = point.instance }
  return true
end

function H.Point(store, name)
  local p = store and name and store[name]
  if p and p.wx then return { wx = p.wx, wy = p.wy, instance = p.instance } end
  return nil
end

-- Ort aus dem Guide-Text „Ruhestein nach X“ / „Hearth to X“ (ohne Farbcodes und Satzende)
local TEXT_PLACE = { "[Rr]uhestein nach (.+)", "[Hh]earth back to (.+)", "[Hh]earth to (.+)" }
local function textPlace(text, patterns)
  if type(text) ~= "string" then return nil end
  local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub(">>", "")
  for _, pat in ipairs(patterns or TEXT_PLACE) do
    local p = plain:match(pat)
    if p then
      p = p:gsub("[%.!%(\n].*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
      if p ~= "" then return p end
    end
  end
  return nil
end

local function norm(s)
  s = s:lower():gsub("^%s+", ""):gsub("%s+$", "")
  for _, a in ipairs({ "der ", "die ", "das ", "the " }) do
    if s:sub(1, #a) == a then s = s:sub(#a + 1) end
  end
  return s
end

local function samePlace(a, b)
  a, b = norm(a), norm(b)
  return a ~= "" and b ~= "" and (a:find(b, 1, true) or b:find(a, 1, true)) and true or false
end

-- Ziel eines Boot-, Schiff- oder Zeppelin-Schritts („Nehmt das Boot nach Booty Bay“) oder nil
local TRAVEL_PLACE = { "[Bb]oot nach (.+)", "[Ss]chiff nach (.+)", "[Zz]eppelin nach (.+)",
                       "[Bb]oat to (.+)", "[Ss]hip to (.+)", "[Zz]eppelin to (.+)" }
function H.TravelPlace(text) return textPlace(text, TRAVEL_PLACE) end

-- offener Boot-/Zeppelin-Schritt: Ziel und Art ("ship"/"zeppelin") oder nil. Ohne active: aktive Schritte
function H.Travel(active)
  if not active then
    local A = ns.Adapter
    local ok, s = pcall(A.GetActiveSteps, A)
    if not ok then return nil end
    active = s
  end
  for _, s in ipairs(active or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if type(t) == "table" and not (t.info or t.completed or t.skipped) then
        local place = H.TravelPlace(t.text)
        if place then return place, tostring(t.text):find("[Zz]eppelin") and "zeppelin" or "ship" end
      end
    end
  end
  return nil
end

-- Schon am Ziel eines Boot-/Zeppelin-Schritts (Zonen-/Unterzonenname passt)? Dann ist sein Anleger kein Ziel
-- mehr (Spieltest: per Ruhestein in Booty Bay, der Schritt blieb stehen, der Pfeil schickte zurück nach Ratschet).
-- Auch erledigte Aufgaben zählen: RestedXP lässt den Wegpunkt am letzten Schritt eines Guides stehen.
function H.AtTravelDest(active, zones)
  for _, s in ipairs(active or {}) do
    for _, t in ipairs(s.tasks or {}) do
      local place = type(t) == "table" and not t.info and H.TravelPlace(t.text)
      if place then
        for _, z in ipairs(zones or {}) do
          if type(z) == "string" and samePlace(z, place) then return place end
        end
      end
    end
  end
  return nil
end

-- RestedXPs Ziel ist überholt: es liegt auf dem anderen Kontinent, und du bist schon am Ziel einer Überfahrt
-- aus diesen Schritten (Spieltest: in Booty Bay, übrig blieb „Fliegt nach Ratchet“ in Gadgetzan). Ziele auf
-- deinem Kontinent bleiben (Quests am Zielort). Gibt den Ort zurück oder nil
function H.StaleTarget(steps, zones, target, player)
  if not (target and player and target.instance and player.instance) then return nil end
  if target.instance == player.instance then return nil end
  return H.AtTravelDest(steps, zones)
end

function H.Zones()
  return { GetRealZoneText and GetRealZoneText(), GetSubZoneText and GetSubZoneText(),
           GetMinimapZoneText and GetMinimapZoneText() }
end

-- Spieltest: „Nehmt das Boot nach Booty Bay“, obwohl der Ruhestein in Booty Bay steht → wie Zygor: der
-- Ruhestein ist die Reise. Offene Boot-/Zeppelin-Aufgabe zum Heimatort in einem aktiven Schritt oder nil
function H.BoatHome(active, bind)
  if type(bind) ~= "string" or bind == "" then return nil end
  for _, s in ipairs(active or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if type(t) == "table" and not (t.info or t.completed or t.skipped) then
        local place = H.TravelPlace(t.text)
        if place and samePlace(place, bind) then return t end
      end
    end
  end
  return nil
end

-- Spieltest (Die Versunkene Stadt): „Fliegt nach Booty Bay“, obwohl der Ruhestein in Booty Bay steht und
-- bereit ist. Offene Flug-Aufgabe zum Heimatort in einem aktiven Schritt oder nil
local FLY_PLACE = { "[Ff]liegt nach (.+)", "[Ff]liege nach (.+)", "[Ff]ly to (.+)" }
function H.FlyHome(active, bind)
  if type(bind) ~= "string" or bind == "" then return nil end
  for _, s in ipairs(active or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if type(t) == "table" and not (t.info or t.completed or t.skipped) then
        local place = textPlace(t.text, FLY_PLACE)
        if place and samePlace(place, bind) then return t end
      end
    end
  end
  return nil
end

-- Art der Reise, die der Ruhestein ersetzt: "zeppelin", "ship" oder "fly"
function H.TripKind(task)
  local text = type(task) == "table" and tostring(task.text or "") or ""
  if H.TravelPlace(text) then return text:find("[Zz]eppelin") and "zeppelin" or "ship" end
  return "fly"
end

-- Spieltest: der Guide sagt „Ruhestein nach Die Nijelspitze“, der Heimatort ist aber Beutebucht (den
-- „Heimatort setzen“-Schritt übersprungen). Liefert den Ort aus dem Text, wenn er nicht zum Heimatort
-- passt; nil, wenn er passt oder sich nichts sicher sagen lässt.
function H.WrongBind(text, bind)
  if type(bind) ~= "string" or bind == "" then return nil end
  local place = textPlace(text)
  if not place then return nil end
  local a, b = norm(place), norm(bind)
  if a:find(b, 1, true) or b:find(a, 1, true) then return nil end
  return place
end

local function openHs(t)
  return t and t.kind == "hearth" and not t.info and t.ref and t.ref.tag == "hs" and not (t.completed or t.skipped)
end

-- Warnzeile unter der Aufgabe im Fenster („Dein Ruhestein führt nach Beutebucht.“) oder nil
function H.TaskWarning(task, bind, fmt)
  if not (openHs(task) and H.WrongBind(task.text, bind)) then return nil end
  return string.format(fmt, bind)
end

-- Ruhestein führt woanders hin (Spieltest: keine Linie beim Ruhestein-Schritt): Ziel ist der Ort des
-- nächsten Schritts mit Koordinaten – dorthin hätte der Ruhestein laut Guide gebracht. toWorld(map, x, y)
-- mit x, y in 0–1 → wx, wy, instance. nil, wenn der Ruhestein passt oder kein Ort bekannt ist.
function H.Detour(active, bind, upcoming, toWorld)
  local place
  for _, s in ipairs(active or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if openHs(t) then place = place or H.WrongBind(t.text, bind) end
    end
  end
  if not place then return nil end
  for _, s in ipairs(upcoming or {}) do
    local loc = s.location
    if loc and loc.mapID and loc.x and loc.y then
      local x, y = loc.x / 100, loc.y / 100
      local ok, wx, wy, inst = pcall(toWorld, loc.mapID, x, y)
      if ok and wx and wy then
        return { wx = wx, wy = wy, instance = inst, zone = loc.mapID, x = x, y = y, stepIndex = s.index,
                 detour = place }
      end
    end
  end
  return nil
end

-- Ruhestein führt woanders hin, du bist aber am Ort aus dem Guide angekommen (Zonen-/Unterzonenname passt oder
-- near = am Ziel des Pfeils): diese offene Ruhestein-Aufgabe gilt als erledigt (wie Zygor; Spieltest: der
-- Schritt blieb sonst hängen, weil man den Ruhestein nie benutzt). zones = Namen des aktuellen Orts.
function H.Arrived(active, bind, zones, near)
  -- Boot zum Heimatort (per Ruhestein oder doch mit dem Boot): angekommen, wenn der Ort passt
  local boat = H.BoatHome(active, bind) or H.FlyHome(active, bind)
  if boat then
    for _, z in ipairs(zones or {}) do
      if type(z) == "string" and samePlace(z, bind) then return boat end
    end
  end
  for _, s in ipairs(active or {}) do
    for _, t in ipairs(s.tasks or {}) do
      local place = openHs(t) and H.WrongBind(t.text, bind)
      if place then
        if near then return t end
        local want = norm(place)
        for _, z in ipairs(zones or {}) do
          local have = type(z) == "string" and norm(z) or ""
          if have ~= "" and (have:find(want, 1, true) or want:find(have, 1, true)) then return t end
        end
      end
    end
  end
  return nil
end

-- Spiel: angekommen? Dann die Ruhestein-Aufgabe in RestedXP abhaken (alle 2 s, abschaltbar mit dem
-- Schalter für den Weg statt Ruhestein)
H.ARRIVE_RADIUS = 40
function H:CheckArrival()
  if ns.db and ns.db.nav and ns.db.nav.hearthDetour == false then return end
  local A = ns.Adapter
  local bind = H.Bind()
  if not (A and bind) then return end
  local ok, active = pcall(A.GetActiveSteps, A)
  if not ok then return end
  local near = false
  local det = ns.Arrow and ns.Arrow.detour
  local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
  local pl = det and HBD and ns.Geo and ns.Geo.PlayerPoint(HBD)
  if pl and pl.wx and pl.instance == det.instance then
    near = ns.Geo.Distance(pl.wx, pl.wy, det.wx, det.wy) <= H.ARRIVE_RADIUS
  end
  local t = H.Arrived(active, bind, H.Zones(), near)
  if t then A:CompleteTask(t) end
end

-- Spiel: Ziel für den Pfeil (siehe H.Detour)
function H:DetourTarget()
  local A = ns.Adapter
  local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
  if not (A and HBD) then return nil end
  local bind = H.Bind()
  if not bind then return nil end
  local okS, active = pcall(A.GetActiveSteps, A)
  if not okS then return nil end
  local okC, cur = pcall(A.GetCurrentIndex, A)
  local okU, upcoming = pcall(A.GetUpcomingSteps, A, (okC and cur) or 0, 5)
  return H.Detour(active, bind, okU and upcoming or {}, function(map, x, y)
    return HBD:GetWorldCoordinatesFromZone(x, y, map)
  end)
end

-- offene „Ruhestein benutzen“-Aufgabe (RestedXP .hs) in einem aktiven Schritt; bind = Heimatort.
-- Will der Schritt an einen anderen Ort, zählt er nicht (der Ruhestein brächte dich woanders hin).
function H.GuideWants(steps, bind)
  for _, s in ipairs(steps or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if openHs(t) and not H.WrongBind(t.text, bind) then
        return true
      end
    end
  end
  return false
end

-- Heimatort des Ruhesteins (Name wie im Spiel), nil ohne
function H.Bind()
  local name = GetBindLocation and GetBindLocation()
  return (type(name) == "string" and name ~= "") and name or nil
end

-- Abklingzeit lesen: ok (API da und lesbar abgefragt), Restzeit in Sekunden (nil = bereit; die globale
-- Abklingzeit unter 1,5 s zählt nicht, geheime Werte im Kampf gelten als bereit)
local function cooldown()
  local getCD = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not getCD then return false end
  local ok, start, duration = pcall(getCD, H.ITEM)
  if not ok then return false end
  start, duration = ns.Geo.Readable(start), ns.Geo.Readable(duration)
  if start and duration and duration > 1.5 and start + duration > GetTime() then
    return true, start + duration - GetTime()
  end
  return true, nil
end

-- Restliche Abklingzeit in Sekunden, nil wenn bereit oder unbekannt
function H.CooldownLeft()
  local _, left = cooldown()
  return left
end

-- Ruhestein im Gepäck und nicht abklingend
function H.Ready()
  if GetItemCount and (GetItemCount(H.ITEM) or 0) == 0 then return false end
  local ok, left = cooldown()
  return ok and left == nil
end

local function bindName() return H.Bind() end

local function learnHere()
  local hbd = LibStub and LibStub("HereBeDragons-2.0", true)
  local p = hbd and ns.Geo.PlayerPoint(hbd)
  if ns.cdb and H.Learn(ns.cdb.hearth, bindName(), p) and ns.Navigator then ns.Navigator:Invalidate() end
end

-- Boot-, Zeppelin- oder Flug-Schritt zum Heimatort und Ruhestein bereit (Schalter „Ruhestein klug nutzen“):
-- diese Aufgabe, sonst nil. Einen Flug ersetzt er nur, wenn der Guide den Ruhestein nicht in den nächsten
-- Schritten selbst braucht (sonst fehlt er dort) und du nicht schon in der Luft bist
function H.TripTask(steps)
  if ns.db and ns.db.nav and ns.db.nav.hearthDetour == false then return nil end
  local name = bindName()
  if not (name and H.Ready()) then return nil end
  if not steps then
    local A = ns.Adapter
    local ok, s = pcall(A.GetActiveSteps, A)
    if not ok then return nil end
    steps = s
  end
  local boat = H.BoatHome(steps, name)
  if boat then return boat end
  local fly = H.FlyHome(steps, name)
  if not fly or (UnitOnTaxi and UnitOnTaxi("player")) then return nil end
  local A = ns.Adapter
  local okC, cur = pcall(A.GetCurrentIndex, A)
  local okU, up = pcall(A.FindUpcomingHearth, A, ((okC and cur) or 1) - 1, 9)
  if not okU or up ~= nil then return nil end
  return fly
end

-- Was der Navigator braucht: nil, wenn der Ruhestein nicht bereit ist
function H.Info()
  local name = bindName()
  if not (name and H.Ready()) then return nil end
  local A = ns.Adapter
  local okS, steps = pcall(A.GetActiveSteps, A)
  local guide = okS and H.GuideWants(steps, name) or false
  local reserved = false
  if not guide then
    local okC, cur = pcall(A.GetCurrentIndex, A)
    local okU, up = pcall(A.FindUpcomingHearth, A, ((okC and cur) or 1) - 1, 9)
    reserved = okU and up ~= nil
  end
  return { ready = true, name = name, guide = guide, reserved = reserved, trip = H.TripTask(okS and steps or nil) ~= nil,
           point = H.Point(ns.cdb and ns.cdb.hearth, name) }
end

function H:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  local f = CreateFrame("Frame")
  f:RegisterEvent("HEARTHSTONE_BOUND")
  f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "HEARTHSTONE_BOUND" then
      -- am Gastwirt gesetzt: hier ist der Heimatort
      C_Timer.After(0.5, function() pcall(learnHere) end)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
      if unit == "player" and spellID == H.SPELL then
        H.pending = GetTime()
        C_Timer.After(3, function() H.Arrive() end)
      end
    elseif event == "PLAYER_ENTERING_WORLD" and H.pending then
      -- Ruhestein auf einen anderen Kontinent: nach dem Ladebildschirm
      C_Timer.After(2, function() H.Arrive() end)
    end
  end)
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(2, function() pcall(H.CheckArrival, H) end)
  end
end

function H.Arrive()
  if not (H.pending and GetTime() - H.pending < H.ARRIVE_WINDOW) then return end
  H.pending = nil
  pcall(learnHere)
end
