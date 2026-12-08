local ADDON, ns = ...

-- EINZIGES Modul mit Zugriff auf Questie/QuestieDB (optional).
-- Daten über die öffentliche API `LibQuestieDB` (Punkt-Aufrufe!), Zonen über Questies ZoneDB.
local Q = {}
ns.QuestieData = Q

Q.MAX_POINTS = 80
local AREA_KINDS = { kill = true, complete = true, collect = true }

local function db() return _G.LibQuestieDB end

local function get(entity, id, key)
  local d = db()
  local e = d and d[entity]
  if not (e and e.Get and id) then return nil end
  local ok, v = pcall(e.Get, id, key)
  return ok and v or nil
end

function Q:IsAvailable()
  return db() ~= nil
end

-- AreaId (Questie) → UiMapID (Karte)
local zoneDB, areaMap
local function uiMapOf(areaId)
  if zoneDB == nil and _G.QuestieLoader then
    local ok, m = pcall(_G.QuestieLoader.ImportModule, _G.QuestieLoader, "ZoneDB")
    zoneDB = (ok and type(m) == "table" and m.GetUiMapIdByAreaId) and m or false
  end
  if zoneDB then
    local ok, id = pcall(zoneDB.GetUiMapIdByAreaId, zoneDB, areaId)
    if ok and id then return id end
  end
  -- Rückfall ohne Questie: Rohdaten aus LibQuestieDB
  if areaMap == nil then
    areaMap = false
    local d = db()
    local ok, support = pcall(function() return d.Support.Get("ZoneDB").private.areaIdToUiMapId end)
    if ok and type(support) == "string" and loadstring then
      local fn = loadstring(support)
      local okLoad, tbl = pcall(fn or function() end)
      if okLoad and type(tbl) == "table" then areaMap = tbl end
    end
  end
  return areaMap and areaMap[areaId] or nil
end

local function addSpawns(out, spawns, uiMapID)
  if type(spawns) ~= "table" then return end
  for areaId, list in pairs(spawns) do
    if uiMapOf(areaId) == uiMapID and type(list) == "table" then
      for _, p in ipairs(list) do
        local x, y = p[1], p[2]
        if type(x) == "number" and x >= 0 and y >= 0 then
          out[#out + 1] = { x = x / 100, y = y / 100 }
        end
      end
    end
  end
end

-- Fundorte einer Töten/Sammeln/Erledigen-Aufgabe auf einer Karte (0–1)
-- Aufgabe mit Fundgebieten (Töten/Erledigen/Sammeln)
function Q:IsAreaTask(task)
  return task ~= nil and AREA_KINDS[task.kind] == true and task.questId ~= nil
end

-- Questies Daten ändern sich nicht: Ergebnis je Quest und Karte behalten (Fenster und Karte fragen bei jeder
-- Aktualisierung). Aufrufer lesen die Punkte nur.
local areaCache = {}
local readAreaPoints -- unten

function Q:GetAreaPoints(task, uiMapID)
  if not (self:IsAvailable() and task and AREA_KINDS[task.kind] and task.questId) then return {} end
  local key = task.questId .. ":" .. tostring(uiMapID)
  local out = areaCache[key]
  if not out then
    out = readAreaPoints(task.questId, uiMapID)
    areaCache[key] = out
  end
  return out
end

function readAreaPoints(questId, uiMapID)
  local out = {}
  local objectives = get("Quest", questId, "objectives")
  if type(objectives) ~= "table" then return out end
  for _, o in ipairs(objectives[1] or {}) do addSpawns(out, get("Npc", o[1], "spawns"), uiMapID) end
  for _, o in ipairs(objectives[2] or {}) do addSpawns(out, get("Object", o[1], "spawns"), uiMapID) end
  for _, o in ipairs(objectives[3] or {}) do
    for _, npc in ipairs(get("Item", o[1], "npcDrops") or {}) do addSpawns(out, get("Npc", npc, "spawns"), uiMapID) end
    for _, obj in ipairs(get("Item", o[1], "objectDrops") or {}) do addSpawns(out, get("Object", obj, "spawns"), uiMapID) end
  end
  for _, o in ipairs(objectives[5] or {}) do
    for _, npc in ipairs(type(o[1]) == "table" and o[1] or {}) do addSpawns(out, get("Npc", npc, "spawns"), uiMapID) end
  end
  if #out > Q.MAX_POINTS then
    local thinned, step = {}, #out / Q.MAX_POINTS
    for i = 1, Q.MAX_POINTS do thinned[i] = out[math.floor((i - 1) * step) + 1] end
    out = thinned
  end
  return out
end

-- Erster brauchbarer Fundort (Areas aufsteigend sortiert → stabil), nil bei Instanz/fehlend
local function firstSpawn(spawns)
  if type(spawns) ~= "table" then return nil end
  local areas = {}
  for area in pairs(spawns) do areas[#areas + 1] = area end
  table.sort(areas, function(a, b) return tonumber(a) < tonumber(b) end)
  for _, area in ipairs(areas) do
    for _, p in ipairs(spawns[area] or {}) do
      if type(p[1]) == "number" and p[1] >= 0 and p[2] >= 0 then
        local map = uiMapOf(area)
        if map then return map, p[1] / 100, p[2] / 100 end
      end
    end
  end
  return nil
end

function Q:GetQuestXP(id)
  local d = db()
  if not (d and d.Support and d.Support.Get and id) then return nil end
  local ok, xp = pcall(function() return d.Support.Get("QuestXP").db[id][2] end)
  return ok and type(xp) == "number" and xp or nil
end

-- Leichte Abfrage für Ketten/Abhängige: nur Vorquests und XP (ohne Spawn-Kopien)
function Q:GetPrereqs(id)
  if not self:IsAvailable() then return nil end
  if not get("Quest", id, "name") then return nil end
  return {
    id = id, xp = self:GetQuestXP(id),
    preSingle = get("Quest", id, "preQuestSingle") or {}, preGroup = get("Quest", id, "preQuestGroup") or {},
    breadcrumbFor = get("Quest", id, "breadcrumbForQuestId"),
  }
end

-- Questgeber bzw. Abnehmer aus startedBy/finishedBy ({ NPCs, Objekte, Gegenstände }) mit erstem Fundort
local function places(by)
  local out = {}
  by = type(by) == "table" and by or {}
  for _, npc in ipairs(by[1] or {}) do
    local map, x, y = firstSpawn(get("Npc", npc, "spawns"))
    out[#out + 1] = { kind = "npc", id = npc, name = get("Npc", npc, "name"), uiMap = map, x = x, y = y }
  end
  for _, obj in ipairs(by[2] or {}) do
    local map, x, y = firstSpawn(get("Object", obj, "spawns"))
    out[#out + 1] = { kind = "object", id = obj, name = get("Object", obj, "name"), uiMap = map, x = x, y = y }
  end
  for _, item in ipairs(by[3] or {}) do
    out[#out + 1] = { kind = "item", id = item, name = get("Item", item, "name") }
  end
  return out
end

-- Questdaten für den Quest-Check: Name, Stufe, XP, Vorquests, Questgeber und Abnehmer mit Ort
function Q:GetQuest(id)
  if not self:IsAvailable() then return nil end
  local name = get("Quest", id, "name")
  if not name then return nil end
  local starters = places(get("Quest", id, "startedBy"))
  -- Anzahl der Questziele (Gegner, Objekte, Gegenstände, Kill-Credit, Zauber); 0 = nur überbringen
  local objectives, nObj = get("Quest", id, "objectives"), 0
  for _, k in ipairs({ 1, 2, 3, 5, 6 }) do
    local list = type(objectives) == "table" and objectives[k]
    if type(list) == "table" then nObj = nObj + #list end
  end
  return {
    id = id, name = name, level = get("Quest", id, "questLevel"), xp = self:GetQuestXP(id),
    preSingle = get("Quest", id, "preQuestSingle") or {}, preGroup = get("Quest", id, "preQuestGroup") or {},
    starters = starters, objectives = nObj,
    -- wo man sie abgibt (Wartekarte: „erst abgeben bei …“)
    finishers = places(get("Quest", id, "finishedBy")),
    -- optionale Hinweis-Quest („Brotkrumen“): führt nur zu einer anderen Quest hin
    breadcrumbFor = get("Quest", id, "breadcrumbForQuestId"),
    -- Masken der Völker/Klassen, die sie bekommen (0/nil = alle)
    races = get("Quest", id, "requiredRaces"), classes = get("Quest", id, "requiredClasses"),
    -- Ruf: Ziel zum Abgeben { Fraktion, Wert } und Voraussetzung zum Annehmen (ns.RepCheck)
    repObjective = type(objectives) == "table" and type(objectives[4]) == "table" and objectives[4] or nil,
    minRep = get("Quest", id, "requiredMinRep"),
    maxRep = get("Quest", id, "requiredMaxRep"),
  }
end

-- Masken des eigenen Charakters, wie Questie sie verwendet: Volk über QuestieDBs Tabelle (Forever-Völker
-- haben eigene Bits), Klasse = 2^(Klassen-ID − 1). nil, wenn unbekannt (dann wird nicht gefiltert).
function Q:PlayerMasks()
  local out = {}
  local raceId, classId
  if UnitRace then raceId = select(3, UnitRace("player")) end  -- „a and f()“ kürzt auf einen Wert
  local enum = db() and db().Enum
  local byId = enum and enum.raceMaskById
  if raceId then
    out.race = (type(byId) == "table" and byId[raceId]) or (raceId <= 31 and 2 ^ (raceId - 1)) or nil
  end
  if UnitClass then classId = select(3, UnitClass("player")) end
  if classId then out.class = 2 ^ (classId - 1) end
  return out
end

-- NPC zu einer Aufgabe: Annahme → Questgeber, Abgabe → Abnehmer, Erledigen/Töten → erster Ziel-Gegner
local npcCache = {}
function Q:GetTaskNpc(task)
  if not (self:IsAvailable() and task and task.questId) then return nil end
  local key = tostring(task.kind) .. ":" .. task.questId
  local cached = npcCache[key]
  if cached ~= nil then
    if cached then return cached[1], cached[2] end
    return nil
  end
  local id
  if task.kind == "accept" then
    local s = get("Quest", task.questId, "startedBy")
    id = s and s[1] and s[1][1]
  elseif task.kind == "turnin" or task.kind == "talk" then
    local f = get("Quest", task.questId, "finishedBy")
    id = f and f[1] and f[1][1]
  elseif task.kind == "complete" or task.kind == "kill" then
    local o = get("Quest", task.questId, "objectives")
    id = o and o[1] and o[1][1] and o[1][1][1]
  end
  -- Fehlschlag nicht merken (Questie-Datenbank evtl. noch nicht geladen)
  if not id then return nil end
  local name = self:GetNpcName(id)
  npcCache[key] = { id, name }
  return id, name
end

-- Gegner-Ziele einer Quest (Nummer + Name): damit bekommt der Totenkopf die Nummer des Gegners
function Q:GetQuestCreatures(questId)
  local out = {}
  if not (self:IsAvailable() and questId) then return out end
  local o = get("Quest", questId, "objectives")
  for _, c in ipairs(type(o) == "table" and type(o[1]) == "table" and o[1] or {}) do
    local id = type(c) == "table" and tonumber(c[1])
    if id then out[#out + 1] = { id = id, name = self:GetNpcName(id) } end
  end
  return out
end

-- Namenssuche (QuestieDB: Npc.IdsByName, englische Namen wie in den Guides): für NPCs ohne Quest im
-- Schritt (Flugmeister, Händler) und wenn RestedXPs Übersetzung nicht zu Forever passt. Der Index wird
-- in Häppchen über mehrere Frames gebaut (synchron gäbe es einen Ruckler); bis dahin nil.
-- Erst NPCs, dann Gegenstände und Objekte (Namen im Guide-Text in Spielsprache); onReady je Verzeichnis.
local nameStates, nameStarted = {}, false
local NAME_ENTITIES = { "Npc", "Item", "Object" }
function Q:StartNameIndex(onReady)
  local d = db()
  if nameStarted or not d or not (C_Timer and C_Timer.After) then return end
  local list = {}
  for _, k in ipairs(NAME_ENTITIES) do
    local e = d[k]
    if e and e.BuildNameIndexAsync and e.IdsByName then list[#list + 1] = k end
  end
  if #list == 0 then return end
  nameStarted = true
  local i = 1
  local function run()
    local k = list[i]
    if not k then return end
    nameStates[k] = "building"
    local co = coroutine.create(function() d[k].BuildNameIndexAsync(500) end)
    local function step()
      local ok = coroutine.resume(co)
      if ok and coroutine.status(co) ~= "dead" then C_Timer.After(0, step); return end
      nameStates[k] = ok and "ready" or "failed"
      if ok and onReady then pcall(onReady, k) end
      i = i + 1
      C_Timer.After(0, run)
    end
    C_Timer.After(0, step)
  end
  run()
end

-- Nummer zum englischen Namen; zweiter Wert: Antwort endgültig (Verzeichnis fertig oder nicht vorhanden)
function Q:IdByName(entity, name)
  local d = db()
  local e = d and d[entity]
  if not (e and e.IdsByName and e.BuildNameIndexAsync) or type(name) ~= "string" then return nil, true end
  local st = nameStates[entity]
  if st ~= "ready" then return nil, st == "failed" end
  local ok, ids = pcall(e.IdsByName, name)
  return (ok and type(ids) == "table" and tonumber(ids[1])) or nil, true
end

-- Name in Spielsprache (QuestieDB übersetzt beim Lesen)
function Q:LocalName(entity, id)
  local n = get(entity, id, "name")
  return type(n) == "string" and n or nil
end

function Q:NpcIdByName(name)
  return (self:IdByName("Npc", name))
end

function Q:GetNpcName(id)
  local name = get("Npc", id, "name")
  return type(name) == "string" and name or nil
end

-- Titel unter dem NPC-Namen (z. B. „Gastwirt“, „Flugmeister“)
function Q:GetNpcSubName(id)
  local sub = get("Npc", id, "subName")
  return (type(sub) == "string" and sub ~= "") and sub or nil
end

-- Händler, Reparatur, Gastwirte, Lehrer („Bevor du gehst“). Verzeichnis einmal in Häppchen über mehrere
-- Frames (alle NPCs durchgehen, nur die Kennung lesen); danach je Karte mit Fundorten.
local SERVICE_BITS = { 4, 16, 128, 16384 } -- Händler, Lehrer, Gastwirt, Reparatur
local SERVICE_CHUNK = 400
local serviceState, serviceList

local function hasBit(flags, b) return math.floor(flags / b) % 2 == 1 end

local function raw(npc, id, key)
  local f = npc.GetRaw or npc.Get
  local ok, v = pcall(f, id, key)
  return ok and v or nil
end

function Q:StartServiceIndex()
  local d = db()
  local npc = d and d.Npc
  if serviceState or not (npc and npc.GetAllIds and C_Timer and C_Timer.After) then return end
  local okIds, ids = pcall(npc.GetAllIds)
  if not (okIds and type(ids) == "table") then return end
  serviceState = "building"
  local list, i = {}, 1
  local function step()
    local last = math.min(#ids, i + SERVICE_CHUNK - 1)
    for k = i, last do
      local id = ids[k]
      local fl = tonumber(raw(npc, id, "npcFlags")) or 0
      for _, b in ipairs(SERVICE_BITS) do
        if hasBit(fl, b) then list[#list + 1] = { id = id, flags = fl }; break end
      end
    end
    i = last + 1
    if i > #ids then
      serviceList, serviceState = list, "ready"
    else
      C_Timer.After(0, step)
    end
  end
  C_Timer.After(0, step)
end

-- Läuft der NPC herum? Spieltest Desolace: „Superverkaufomat 680“ zieht durchs Gebiet, „Hin“ führte zu
-- seinem Startpunkt, dort stand niemand. Wegpunkte (je Zone Pfade aus {x, y}, Kartenprozent) mit mehr als
-- WANDER_MAX Ausdehnung: kein fester Platz. Kleines Hin und Her (Wachen, Wirte) zählt nicht.
Q.WANDER_MAX = 2
function Q.Wanders(waypoints)
  if type(waypoints) ~= "table" then return false end
  local minX, maxX, minY, maxY
  local function walk(t, depth)
    if depth > 4 then return end
    if type(t[1]) == "number" and type(t[2]) == "number" then
      local x, y = t[1], t[2]
      minX, maxX = math.min(minX or x, x), math.max(maxX or x, x)
      minY, maxY = math.min(minY or y, y), math.max(maxY or y, y)
      return
    end
    for _, v in pairs(t) do if type(v) == "table" then walk(v, depth + 1) end end
  end
  walk(waypoints, 0)
  if not minX then return false end
  return (maxX - minX > Q.WANDER_MAX or maxY - minY > Q.WANDER_MAX) and true or false
end

-- Laufweg eines herumlaufenden NPCs in Weltkoordinaten: { id, instance, closed, points = { {wx, wy}, … } },
-- der längste Pfad; nil, wenn er fest steht. toWorld(uiMapID, x, y) → {wx, wy, instance} (Standard: HereBeDragons)
local routeCache = {}
local function hbdWorld(uiMapID, x, y)
  local h = LibStub and LibStub("HereBeDragons-2.0", true)
  return h and ns.Geo and ns.Geo.ZonePoint(h, uiMapID, x, y) or nil
end
function Q:NpcRoute(id, toWorld)
  if not id then return nil end
  if not toWorld and routeCache[id] ~= nil then return routeCache[id] or nil end
  local wp = get("Npc", id, "waypoints")
  if not Q.Wanders(wp) then
    if not toWorld and wp ~= nil then routeCache[id] = false end
    return nil
  end
  toWorld = toWorld or hbdWorld
  local best, bestMap
  for areaId, paths in pairs(wp) do
    local map = uiMapOf(areaId)
    if map and type(paths) == "table" then
      -- Pfade je Zone; manche Daten führen die Punkte direkt unter der Zone
      if type(paths[1]) == "table" and type(paths[1][1]) == "number" then paths = { paths } end
      for _, path in ipairs(paths) do
        if type(path) == "table" and (not best or #path > #best) then best, bestMap = path, map end
      end
    end
  end
  if not best then return nil end
  local route = { id = id, points = {}, closed = false }
  for _, p in ipairs(best) do
    if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" then
      local w = toWorld(bestMap, p[1] / 100, p[2] / 100)
      if w and w.wx then
        route.instance = route.instance or w.instance
        if w.instance == route.instance then route.points[#route.points + 1] = { wx = w.wx, wy = w.wy } end
      end
    end
  end
  local pts = route.points
  if #pts < 2 then return nil end
  local a, b = pts[1], pts[#pts]
  local dx, dy = a.wx - b.wx, a.wy - b.wy
  route.closed = (dx * dx + dy * dy) <= 15 * 15
  if not toWorld or toWorld == hbdWorld then routeCache[id] = route end
  return route
end

-- { id, name, flags, faction ("A"/"H"/"AH"), sub (englischer Titel, z. B. „Warrior Trainer“), x, y (0–1),
--   wanders (läuft herum: Laufweg über NpcRoute) }
-- je Fundort auf der Karte; nil, solange das Verzeichnis noch gebaut wird
function Q:ServiceNpcs(uiMapID)
  if serviceState ~= "ready" then return nil end
  local npc = db().Npc
  local out = {}
  for _, e in ipairs(serviceList) do
    local spawns = get("Npc", e.id, "spawns")
    local wanders = Q.Wanders(get("Npc", e.id, "waypoints")) or nil
    if type(spawns) == "table" then
      for areaId, pts in pairs(spawns) do
        if type(pts) == "table" and uiMapOf(areaId) == uiMapID then
          for _, p in ipairs(pts) do
            local x, y = p[1], p[2]
            if type(x) == "number" and type(y) == "number" and x >= 0 and y >= 0 then
              local sub = raw(npc, e.id, "subName")
              out[#out + 1] = { id = e.id, name = self:GetNpcName(e.id), flags = e.flags,
                faction = get("Npc", e.id, "friendlyToFaction"), sub = type(sub) == "string" and sub or nil,
                x = x / 100, y = y / 100, wanders = wanders }
            end
          end
        end
      end
    end
  end
  return out
end
