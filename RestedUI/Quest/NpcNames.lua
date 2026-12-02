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

local function killFormat() return QUEST_MONSTERS_KILLED or "%s slain: %d/%d" end

local function questObjectives(id)
  if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
  local ok, l = pcall(C_QuestLog.GetQuestObjectives, id)
  return ok and type(l) == "table" and l or nil
end

-- „.mob +Name“ direkt nach „.complete Quest,Ziel“ (RestedXP: + = gehört zum vorigen Ziel):
-- list = { { name (englisch, wie im Guide), questId, obj } }; Spielname aus dem Questziel
function N.LearnMobs(list, objectivesOf, fmt)
  for _, m in ipairs(list or {}) do
    local objs = objectivesOf(m.questId)
    local o = objs and objs[m.obj]
    local client = o and o.type == "monster" and N.ObjectiveName(o.text, fmt)
    if client then N.Learn(m.name, client) end
  end
end

-- Gesehene NPCs (NpcBook: Name → { id }): beim Ansprechen merkt NpcBook Spiel- und Guide-Namen mit
-- derselben Nummer. Paare mit gleicher Nummer verbinden; englisch ist der Name aus der Tabelle (canon)
function N.LearnBook(store, canon)
  local byId = {}
  for name, e in pairs(store or {}) do
    if type(e) == "table" and e.id then
      byId[e.id] = byId[e.id] or {}
      table.insert(byId[e.id], name)
    end
  end
  for _, names in pairs(byId) do
    if #names == 2 then
      local a, b = names[1], names[2]
      if canon[a] and not canon[b] then N.Learn(a, b) elseif canon[b] and not canon[a] then N.Learn(b, a) end
    end
  end
end

-- englische Grundnamen der Tabelle (Werte von ns.NpcNameVariants), einmal gebildet
local canonSet
local function canon()
  if canonSet then return canonSet end
  canonSet = {}
  for _, en in pairs(ns.NpcNameVariants or {}) do canonSet[en] = true end
  return canonSet
end

-- Im Spiel lernen: Gegner der Questziele in den aktiven Schritten und gesehene NPCs.
-- true, wenn etwas Neues gelernt wurde
function N.Refresh()
  local A = ns.Adapter
  if not (A and A.GetMobObjectives) then return false end
  local before = changes
  local ok, list = pcall(A.GetMobObjectives, A)
  if ok then pcall(N.LearnMobs, list, questObjectives, killFormat()) end
  pcall(N.LearnBook, ns.gdb and ns.gdb.npcs, canon())
  return changes ~= before
end

-- Diagnose für /rui debug: Gegner der Questziele in den aktiven Schritten und was daraus gelernt wird
function N.DebugLines()
  local count = 0
  for _ in pairs(known) do count = count + 1 end
  local out = { string.format("npcnames known=%d fmt=%s variants=%s", count, tostring(QUEST_MONSTERS_KILLED),
    tostring(ns.NpcNameVariants ~= nil)) }
  local A = ns.Adapter
  local ok, list = false, nil
  if A and A.GetMobObjectives then ok, list = pcall(A.GetMobObjectives, A) end
  for _, m in ipairs(ok and list or {}) do
    local objs = questObjectives(m.questId)
    local o = objs and objs[m.obj]
    out[#out + 1] = string.format("  mob '%s' quest %s/%s obj='%s' -> %s known=%s", tostring(m.name),
      tostring(m.questId), tostring(m.obj), tostring(o and o.text), tostring(o and N.ObjectiveName(o.text, killFormat())),
      tostring(known[m.name]))
  end
  return out
end

-- Lernen bei Schritt-/Aufgabenwechsel (höchstens alle 3 s); Neues → Fenster neu aufbauen
local THROTTLE = 3
function N.Start()
  if ns.gdb then
    -- neuer Schlüssel: die erste Fassung (über Questie) hat womöglich falsch zugeordnet
    ns.gdb.npcClientNames = nil
    ns.gdb.npcGameNames = ns.gdb.npcGameNames or {}
    N.UseStore(ns.gdb.npcGameNames, GetLocale and GetLocale() or "enUS")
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
