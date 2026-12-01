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
function Q:GetAreaPoints(task, uiMapID)
  local out = {}
  if not (self:IsAvailable() and task and AREA_KINDS[task.kind] and task.questId) then return out end
  local objectives = get("Quest", task.questId, "objectives")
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

function Q:GetNpcName(id)
  local name = get("Npc", id, "name")
  return type(name) == "string" and name or nil
end
