local ADDON, ns = ...

-- NPC-Namen wie im Spiel (Spieltest: der deutsche Guide – eine Gemini-Übersetzung – schreibt „Klobige
-- Berglöwe“ und „Hulking Mountain Lions“, das Spiel „Titanischer Berglöwe“).
-- ns.NpcNameVariants (Data/NpcNames.lua): Schreibweise im Guide → englischer Grundname.
-- Den Spielnamen zu einem englischen Namen lernt RestedUI hier: aus den Töten-Zielen im Questlog und
-- aus NPCs, die man gesehen hat (NpcBook). Ersetzt wird nur innerhalb farbiger NPC-Namen und nur, wenn
-- das Spiel den NPC anders nennt (englisches Spiel: nichts ändert sich).
local N = {}
ns.NpcNames = N

local known = {} -- englischer Grundname → Name im Spiel
local changes = 0

function N.Learn(en, client)
  if type(en) == "string" and type(client) == "string" and client ~= "" and client ~= en
     and known[en] ~= client then
    known[en] = client
    changes = changes + 1
  end
end

function N.Known(en) return known[en] end

-- Gelerntes dauerhaft (für alle Charaktere), getrennt je Spielsprache: saved[locale] = { en → Spielname }
function N.UseStore(saved, locale)
  if type(saved) ~= "table" or not locale then return end
  saved[locale] = saved[locale] or {}
  known = saved[locale]
end

-- Name aus einem Töten-Ziel („%s getötet: %d/%d“, QUEST_MONSTERS_KILLED) oder nil
function N.ObjectiveName(text, fmt)
  if type(text) ~= "string" or type(fmt) ~= "string" then return nil end
  -- nummerierte Platzhalter des deutschen Clients („%1$s getötet: %2$d/%3$d“) → einfache
  fmt = fmt:gsub("%%%d+%$", "%%")
  local pat = "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)"):gsub("%%d", "%%d+") .. "$"
  return text:match(pat)
end

-- Töten-Ziele einer Quest: Spieltexte (deps.objectives) der Reihe nach den Questie-NPCs (deps.killIds)
-- zuordnen, englischer Name über deps.enName(id)
function N.LearnQuest(questId, deps)
  local objs, ids = deps.objectives(questId), deps.killIds(questId)
  if type(objs) ~= "table" or type(ids) ~= "table" then return end
  local k = 0
  for _, o in ipairs(objs) do
    if o.type == "monster" then
      k = k + 1
      local id = ids[k]
      local client = N.ObjectiveName(o.text, deps.format)
      if id and client then N.Learn(deps.enName(id), client) end
    end
  end
end

-- Gesehene NPCs (NpcBook: Spielname → { id }): englischer Name über enName(id)
function N.LearnBook(store, enName)
  for name, e in pairs(store or {}) do
    if type(e) == "table" and e.id then N.Learn(enName(e.id), name) end
  end
end

-- Im Spiel lernen (Questie nötig für die englischen Namen): Töten-Ziele der Quests in den aktiven
-- Schritten und gesehene NPCs. true, wenn etwas Neues gelernt wurde
function N.Refresh()
  local Q = ns.QuestieData
  if not (Q and Q:IsAvailable() and ns.Adapter) then return false end
  local before = changes
  local deps = {
    objectives = function(id)
      if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
      local ok, l = pcall(C_QuestLog.GetQuestObjectives, id)
      return ok and l or nil
    end,
    killIds = function(id) return Q:GetKillNpcIds(id) end,
    enName = function(id) return Q:GetNpcName(id) end,
    format = QUEST_MONSTERS_KILLED or "%s slain: %d/%d",
  }
  local seen = {}
  local ok, steps = pcall(ns.Adapter.GetActiveSteps, ns.Adapter)
  for _, s in ipairs(ok and steps or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if t.questId and not seen[t.questId] and (t.kind == "complete" or t.kind == "kill") then
        seen[t.questId] = true
        pcall(N.LearnQuest, t.questId, deps) -- eine fehlerhafte Quest bremst die anderen nicht
      end
    end
  end
  N.LearnBook(ns.gdb and ns.gdb.npcs, deps.enName)
  return changes ~= before
end

-- Diagnose für /rui debug: jeder Schritt der Kette für die Quests der aktiven Schritte
function N.DebugLines()
  local out = {}
  local Q = ns.QuestieData
  local count = 0
  for _ in pairs(known) do count = count + 1 end
  out[#out + 1] = string.format("npcnames known=%d questie=%s fmt=%s variants=%s", count,
    tostring(Q and Q:IsAvailable()), tostring(QUEST_MONSTERS_KILLED), tostring(ns.NpcNameVariants ~= nil))
  local ok, steps = pcall(ns.Adapter.GetActiveSteps, ns.Adapter)
  local seen = {}
  for _, s in ipairs(ok and steps or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if t.questId and not seen[t.questId] and (t.kind == "complete" or t.kind == "kill") then
        seen[t.questId] = true
        local ids = Q and Q:IsAvailable() and Q:GetKillNpcIds(t.questId) or {}
        local okO, objs = false, nil
        if C_QuestLog and C_QuestLog.GetQuestObjectives then okO, objs = pcall(C_QuestLog.GetQuestObjectives, t.questId) end
        local parts = {}
        for i, o in ipairs(okO and type(objs) == "table" and objs or {}) do
          parts[#parts + 1] = string.format("[%d %s '%s' -> %s]", i, tostring(o.type), tostring(o.text),
            tostring(N.ObjectiveName(o.text, QUEST_MONSTERS_KILLED or "%s slain: %d/%d")))
        end
        local names = {}
        for _, id in ipairs(ids) do names[#names + 1] = id .. "=" .. tostring(Q:GetNpcName(id)) end
        out[#out + 1] = string.format("  quest %d kill=%s obj=%s", t.questId, table.concat(names, ","),
          table.concat(parts, " "))
      end
    end
  end
  return out
end

-- Lernen bei Schritt-/Aufgabenwechsel (höchstens alle 3 s); Neues → Fenster neu aufbauen
local THROTTLE = 3
function N.Start()
  if ns.gdb then
    ns.gdb.npcClientNames = ns.gdb.npcClientNames or {}
    N.UseStore(ns.gdb.npcClientNames, GetLocale and GetLocale() or "enUS")
  end
  local last = -THROTTLE
  local function run()
    local now = GetTime and GetTime() or 0
    if now - last < THROTTLE then return end
    last = now
    local okR, changed = pcall(N.Refresh)
    if okR and changed and ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
  end
  ns.On(ns.E.STEP_CHANGED, run)
  ns.On(ns.E.TASKS_UPDATED, run)
  run()
end

-- englischer Grundname zu einer Schreibweise: Tabelle, sonst der Name selbst bzw. seine Einzahl
-- (englischer Guide: „Shadowy Assassins“ → „Shadowy Assassin“), nur wenn dafür ein Spielname bekannt ist
local function baseOf(name)
  local v = ns.NpcNameVariants and ns.NpcNameVariants[name]
  if v then return v end
  if known[name] then return name end
  for _, rule in ipairs({ { "ies$", "y" }, { "es$", "" }, { "s$", "" } }) do
    local s = name:gsub(rule[1], rule[2])
    if s ~= name and known[s] then return s end
  end
  return nil
end

local function replace(prefix)
  return function(name)
    local en = baseOf(name)
    local client = en and known[en]
    if client and client ~= name then return prefix .. client .. "|r" end
    return nil
  end
end

-- farbige NPC-Namen im Text ersetzen; colors = Farbcodes (z. B. „FFFF5722“) für Gegner und Freunde
function N.Fix(text, colors)
  if type(text) ~= "string" or text == "" or not next(known) then return text end
  for _, hex in ipairs(colors or {}) do
    local prefix = "|c" .. hex
    text = text:gsub("|c" .. hex .. "(.-)|r", replace(prefix))
  end
  for _, kind in ipairs({ "ENEMY", "FRIENDLY" }) do
    local prefix = "|cRXP_" .. kind .. "_"
    text = text:gsub("|cRXP_" .. kind .. "_(.-)|r", replace(prefix))
  end
  return text
end
