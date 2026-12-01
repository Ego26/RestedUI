local ADDON, ns = ...

-- Questgeber und Ort aus RestedXPs geparsten Guide-Schritten (Teil 7: ohne Questie voll nutzbar).
-- RestedXP parst alle Guides selbst (inkl. Fraktions-/Klassenfilter) in Schritte mit Elementen:
-- accept { questId, text }, target { targets = { Name | "Nummer" } }, goto { zone, x, y, wx, wy, instance }.
-- Je accept: das nächste target/goto bis zum nächsten accept, sonst das letzte davor. Rein.
local GQ = {}
ns.GuideQuests = GQ

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local function plain(t)
  return (t:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c[%w_]+", ""):gsub("|r", ""))
end

-- Questname aus dem accept-Text (Rückfall; der Spiel-Titel hat Vorrang, siehe QuestData)
local function questName(text)
  if type(text) ~= "string" then return nil end
  local t = trim(plain(text:gsub("^>>", "")))
  for _, p in ipairs({ "^[Aa]ccept%s+", "^[Aa]nnehmen:?%s+", "^[Aa]nnehmt%s+", "^[Nn]ehmt%s+" }) do
    t = trim((t:gsub(p, "")))
  end
  if t == "" or t:find("%*quest%*") then return nil end
  return t
end

local function giverOf(el)
  local v = el and el.targets and el.targets[1]
  if v == nil then return nil, nil end
  local id = tonumber(v)
  if id then return nil, id end
  local name = trim((tostring(v):gsub("^%+", ""):gsub("::%d+$", "")))
  return name ~= "" and name or nil, nil
end

local function locOf(el)
  if not el then return nil end
  local loc = { uiMap = el.zone }
  if el.x and el.y then loc.x, loc.y = el.x / 100, el.y / 100 end
  if el.wx and el.wy then loc.world = { wx = el.wx, wy = el.wy, instance = el.instance } end
  return loc
end

local function sameStarter(a, b)
  local aw, bw = a.world, b.world
  return a.name == b.name and a.npcId == b.npcId and a.uiMap == b.uiMap
    and (aw and aw.wx) == (bw and bw.wx) and (aw and aw.wy) == (bw and bw.wy)
end

local function add(index, id, name, starter)
  local q = index[id]
  if not q then
    q = { id = id, starters = {} }
    index[id] = q
  end
  q.name = q.name or name
  for _, o in ipairs(q.starters) do if sameStarter(o, starter) then return end end
  q.starters[#q.starters + 1] = starter
end

local function scanStep(index, elements)
  local lastTarget, lastGoto
  local n = #elements
  for i = 1, n do
    local el = elements[i]
    if type(el) == "table" then
      if el.tag == "target" then
        lastTarget = el
      elseif el.tag == "goto" then
        lastGoto = el
      elseif el.tag == "complete" and el.questId and el.obj then
        -- Questziele zählen (für die Zeitschätzung ohne Questie)
        local q = index[el.questId] or { id = el.questId, starters = {} }
        q.objs = q.objs or {}
        q.objs[el.obj] = true
        index[el.questId] = q
      elseif el.tag == "accept" and el.questId then
        -- eigenes target/goto bis zum nächsten accept, sonst das letzte davor
        local tgt, loc
        for j = i + 1, n do
          local e = elements[j]
          if type(e) == "table" then
            if e.tag == "accept" then break end
            if e.tag == "target" and not tgt then tgt = e end
            if e.tag == "goto" and not loc then loc = e end
          end
        end
        tgt, loc = tgt or lastTarget, loc or lastGoto
        local name, npcId = giverOf(tgt)
        local l = locOf(loc) or {}
        add(index, el.questId, questName(el.text), {
          kind = "npc", name = name, npcId = npcId, uiMap = l.uiMap, x = l.x, y = l.y, world = l.world,
        })
      end
    end
  end
end

-- guides: Liste von RestedXP-Guides mit .steps → { [questId] = { id, name, starters } }
function GQ.FromGuides(guides)
  local index = {}
  for _, g in ipairs(guides or {}) do
    if type(g) == "table" and type(g.steps) == "table" then
      for _, step in ipairs(g.steps) do
        if type(step) == "table" and type(step.elements) == "table" then scanStep(index, step.elements) end
      end
    end
  end
  -- Anzahl der Questziele (0 = nur abgeben/sprechen)
  for _, q in pairs(index) do
    local n = 0
    for _ in pairs(q.objs or {}) do n = n + 1 end
    q.objectives, q.objs = n, nil
  end
  return index
end
