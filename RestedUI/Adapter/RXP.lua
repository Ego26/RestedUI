local ADDON, ns = ...

-- EINZIGES Modul mit Zugriff auf RestedXP-Interna (getestet gegen v4.11.40).
-- Alles andere in RestedUI spricht nur mit ns.Adapter und dem Event-Bus.

local Adapter = {}
ns.Adapter = Adapter

local rxp          -- RestedXP-Addon-Tabelle
local events       -- AceEvent-Empfänger
local ready = false
local nextGuideOf  -- weiter unten (nächster Guide laut „#next“)

-- Pfade, die beim Start vorhanden sein müssen (Reihenfolge = Prüfreihenfolge)
local REQUIRED = {
  "GetGuideProgress", "SetStep", "NextStep", "LoadGuide", "GetGuideTable", "GetGuideName",
  "UpdateMap", "SetElementComplete",
  "RXPFrame", "RXPFrame.activeSteps", "RXPFrame.CurrentStepFrame", "RXPFrame.CurrentStepFrame.UpdateText",
  "guideList", "icons", "ReplaceNpcIds", "locale.Get",
}

local function resolve(root, path)
  local v = root
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    v = v[part]
  end
  return v
end

-- Throttle: höchstens ein Fire pro Event je Frame ---------------------------
local pending = {}
local scheduled = false

local function flush()
  scheduled = false
  local list = pending
  pending = {}
  -- feste Reihenfolge, damit GUIDE_CHANGED vor STEP_CHANGED vor TASKS_UPDATED kommt
  for _, e in ipairs({ ns.E.GUIDE_CHANGED, ns.E.STEP_CHANGED, ns.E.TASKS_UPDATED }) do
    if list[e] then ns.Fire(e) end
  end
end

-- Übersetzte Schritte (Mapping.MapStep) kurz behalten: Pfeil, Fenster, Karte und Ruhestein fragen dieselben
-- Schritte mehrmals pro Sekunde ab. Neu übersetzt wird nach jeder Meldung von RestedXP, einer Änderung im
-- Questlog, Adapter:InvalidateSteps() oder spätestens nach MAP_TTL Sekunden.
local MAP_TTL = 0.5
local mappedSteps = setmetatable({}, { __mode = "k" }) -- Schritt-Tabelle von RestedXP → { gen, at, out }
local mapGen = 0

local function queue(event)
  mapGen = mapGen + 1
  pending[event] = true
  if not scheduled then
    scheduled = true
    C_Timer.After(0, flush)
  end
end

-- Text wie RestedXP selbst aufbereiten (GuideWindow.lua:1323)
-- ctx: Kontext des Schritts (GuideNames.StepContext) für Namen in Spielsprache
local function formatText(raw, ctx)
  local ok, text = pcall(function()
    return rxp.ReplaceNpcIds(rxp.locale.Get(raw))
  end)
  if ok and type(text) == "string" then
    -- deutsche Texte: Umlaute (RestedXPs Übersetzung) und Ortsnamen wie der Client („Southshore“)
    if ns.Umlaut then text = ns.Umlaut.Fix(text) end
    if ns.PlaceNames then text = ns.PlaceNames.Fix(text) end
    -- Namen in den Farbmarken (NPCs, Beute, Objekte) in Spielsprache
    if ns.GuideNames then
      local okN, named = pcall(ns.GuideNames.Fix, text, ctx)
      if okN and type(named) == "string" then text = named end
    end
    return text
  end
  return raw
end

-- Questziele laut RestedXP (Questlog, sonst sein Cache): Liste { type, text, finished }, nil wenn unbekannt
local function rxpObjectives(questId)
  if not (rxp and type(rxp.GetQuestObjectives) == "function") then return nil end
  local ok, list = pcall(rxp.GetQuestObjectives, questId)
  return ok and type(list) == "table" and list or nil
end

-- Gegenstände des Schritts in Spielsprache (nur wenn Namen übersetzt werden)
local function stepContext(step)
  local GN = ns.GuideNames
  local setting = ns.db and ns.db.window and ns.db.window.gameNames
  if not (GN and GN.Active(GetLocale and GetLocale() or nil, setting)) then return nil end
  return GN.StepContext(step.elements, GN.ItemName, rxpObjectives, GN.Colors and GN.Colors() or nil)
end

-- Zielart eines Questziels (monster/item/object/…) aus RestedXPs Questdaten, für das Symbol
local function objectiveType(questId, obj)
  local list = rxpObjectives(questId)
  local o = list and list[obj]
  return type(o) == "table" and o.type or nil
end

-- Questziele einer Quest im Log: { type, text, finished } (Spielsprache), leer wenn unbekannt
function Adapter:GetQuestObjectives(questId)
  local out = {}
  for _, o in ipairs(rxpObjectives(questId) or {}) do
    if type(o) == "table" then
      out[#out + 1] = { type = o.type, text = o.text, finished = o.finished and true or false }
    end
  end
  return out
end

-- NPC-/Gegnernamen in Spielsprache über RestedXPs eigene Übersetzung (wie sein Zielmakro)
local function creatureName(name)
  if not (rxp and type(rxp.GetCreatureName) == "function") then return name end
  return rxp.GetCreatureName(name)
end

function Adapter:CreatureName(name) return creatureName(name) end

-- RestedXPs Farbtabelle („RXP_ENEMY_“ → „FFFF5722“, im Spiel einstellbar)
function Adapter:GuideTextColors()
  return rxp and type(rxp.guideTextColors) == "table" and rxp.guideTextColors or nil
end

-- Zonennamen aus dem Spiel (für „.zone“-Schritte mit falschem Zonennamen im Text), einmal gesammelt
local mapName = ns.Text.MapName

local zoneNameList
local function zoneNames()
  if zoneNameList then return zoneNameList end
  local hbd = LibStub and LibStub("HereBeDragons-2.0", true)
  local zoneType = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
  local list, seen = {}, {}
  for _, d in pairs(hbd and hbd.mapData or {}) do
    if type(d) == "table" and d.mapType == zoneType and type(d.name) == "string" and not seen[d.name] then
      seen[d.name] = true
      list[#list + 1] = d.name
    end
  end
  if #list > 0 then zoneNameList = list end
  return list
end

-- Text und Stand eines Questziels aus dem Questlog (RestedXP), für Schritte, die nicht dran sind
local function questObjective(questId, obj)
  local list = rxpObjectives(questId)
  local o = list and list[obj]
  if type(o) ~= "table" or type(o.text) ~= "string" then return nil end
  return o.text, o.finished and true or false
end

-- Symbol (Datei-ID) eines Gegenstands: ordnet Textzeilen mit `|T<id>|t[Name]` ihrem .collect zu
local function itemIcon(id)
  local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if not get then return nil end
  local ok, icon = pcall(get, id)
  return ok and tonumber(icon) or nil
end

-- Annahme/Abgabe wie RestedXPs Fenster (UI/V2/Core.lua updateElementRowText): mit dessen Einstellung
-- activeStepsV2RenderQuestName „Annehmen [Questname]“ – Spielwort und Name aus dem Spiel statt Guide-Text
-- (Spieltest Tanaris: „Akzeptiert die Quest Dunemaul Dues“ im deutschen Guide, RestedXP zeigte den deutschen Namen)
local QUEST_ACTION = { accept = "ACCEPT", turnin = "TURN_IN_QUEST" }
function Adapter.QuestActionText(el)
  local word = type(el) == "table" and QUEST_ACTION[el.tag] and _G[QUEST_ACTION[el.tag]]
  local prof = rxp and rxp.settings and rxp.settings.profile
  if not (word and type(prof) == "table" and prof.activeStepsV2RenderQuestName) then return nil end
  if type(el.title) ~= "string" or el.title == "" or not el.questId then return nil end
  if type(rxp.EnsureQuestData) == "function" then
    local ok, has = pcall(rxp.EnsureQuestData, el.questId)
    if not (ok and has) then return nil end
  end
  return string.format("%s [%s]", word, el.title)
end

-- Gegenstandsname aus dem Spiel, wenn Namen in Spielsprache gezeigt werden (Schalter gameNames)
local function gameItemName(id)
  local GN = ns.GuideNames
  local setting = ns.db and ns.db.window and ns.db.window.gameNames
  if not (GN and GN.Active(GetLocale and GetLocale() or nil, setting)) then return nil end
  return GN.ItemName(id)
end

local mapDeps = {
  itemIcon = itemIcon,
  gameItemName = gameItemName,
  bagCount = function(id)
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    return get and get(id) or 0
  end,
  questActionText = function(el) return Adapter.QuestActionText(el) end,
  formatText = formatText,
  questObjective = questObjective,
  stepContext = stepContext,
  creatureName = creatureName,
  mapName = mapName,
  zoneNames = zoneNames,
  objectiveType = objectiveType,
  L = ns.L,
  npcName = nil, -- hier hängt sich die Questie-Suche ein
}

function Adapter:SetNpcNameLookup(fn)
  mapDeps.npcName = fn
end

-- NPC-ID über die Quest der Aufgabe (für 3D-Porträts)
-- Name → NPC-Nummer aus dem selbst Gelernten (ohne Questie)
function Adapter:SetNpcIdLookup(fn)
  mapDeps.npcIdByName = fn
end

-- Gegner einer Quest (Questie): Nummern für den Totenkopf
function Adapter:SetQuestCreatures(fn)
  mapDeps.questCreatures = fn
end

function Adapter:SetNpcResolver(fn)
  mapDeps.npcResolver = fn
end

-- Init / Selbsttest ---------------------------------------------------------
function Adapter:Init()
  local aceAddon = LibStub and LibStub("AceAddon-3.0", true)
  rxp = aceAddon and aceAddon:GetAddon("RXPGuides", true)
  local reason
  if not rxp then
    reason = "missing: RXPGuides"
  else
    for _, path in ipairs(REQUIRED) do
      if resolve(rxp, path) == nil then
        reason = "missing: " .. path
        break
      end
    end
  end
  local aceEvent = not reason and LibStub("AceEvent-3.0", true)
  if not reason and not aceEvent then reason = "missing: AceEvent-3.0" end

  if reason then
    ready = false
    ns.Fire(ns.E.ADAPTER_FAILED, reason)
    return false, reason
  end

  events = aceEvent:Embed({})
  -- AceEvent kennt pro Objekt und Nachricht nur einen Empfänger: eine zweite Anmeldung ersetzt die erste.
  -- Deshalb eine Anmeldung je Nachricht, die alle zugehörigen Ereignisse einreiht.
  local function on(msg, ...)
    local list = { ... }
    events:RegisterMessage(msg, function()
      for _, event in ipairs(list) do queue(event) end
    end)
  end
  on("RXP_GUIDE_LOADED", ns.E.GUIDE_CHANGED, ns.E.STEP_CHANGED)
  on("RXP_STEP_ACTIVATED", ns.E.STEP_CHANGED)
  on("RXP_STEP_DEACTIVATED", ns.E.STEP_CHANGED)
  on("RXP_STEP_COMPLETE", ns.E.STEP_CHANGED)
  on("RXP_OBJECTIVE_COMPLETE", ns.E.TASKS_UPDATED)

  hooksecurefunc(rxp, "SetStep", function()
    queue(ns.E.STEP_CHANGED)
    if Adapter.loadDepth == 0 and not Adapter.restoring then pcall(Adapter.RememberPlace, Adapter) end
    -- fertigen Guide zurückblättern: wieder „Schritt X von Y“ statt „Guide abgeschlossen“
    local g = rxp.currentGuide
    if Adapter.heldAtEnd and Adapter.loadDepth == 0 and g and type(g.steps) == "table" then
      local ok, i = pcall(rxp.GetGuideProgress)
      if ok and tonumber(i) and tonumber(i) < #g.steps then Adapter.heldAtEnd = false end
    end
  end)
  Adapter:InstallGuideHold()
  -- Guide schon vor RestedUI geladen: gemerkten Platz gleich prüfen
  pcall(Adapter.RestorePlace, Adapter)
  hooksecurefunc(rxp, "SetElementComplete", function() queue(ns.E.TASKS_UPDATED) end)
  if type(rxp.SetElementIncomplete) == "function" then
    hooksecurefunc(rxp, "SetElementIncomplete", function() queue(ns.E.TASKS_UPDATED) end)
  end
  hooksecurefunc(rxp.RXPFrame.CurrentStepFrame, "UpdateText", function() queue(ns.E.TASKS_UPDATED) end)
  -- Zielstand aus dem Questlog (Mapping: Schritte, die nicht dran sind)
  events:RegisterEvent("QUEST_LOG_UPDATE", function() mapGen = mapGen + 1 end)
  -- Taschen geändert: Bank-Zeilen neu abhaken, leeren Bank-Schritt überspringen
  events:RegisterEvent("BAG_UPDATE_DELAYED", function()
    mapGen = mapGen + 1
    queue(ns.E.TASKS_UPDATED)
    pcall(Adapter.CheckBankStep, Adapter)
  end)

  ready = true
  ns.Fire(ns.E.ADAPTER_READY)
  return true
end

function Adapter:IsReady() return ready end

function Adapter:GetRXPVersion()
  return rxp and tostring(rxp.release or "?") or "?"
end

-- Getter --------------------------------------------------------------------
function Adapter:GetGuide()
  local g = rxp and rxp.currentGuide
  if not g then return nil end
  local okName, displayName = pcall(rxp.GetGuideName, g)
  return {
    key = g.key,
    name = g.name,
    displayName = (okName and displayName) or g.displayname or g.name,
    group = g.group,
    next = g.next,
    stepCount = g.steps and #g.steps or 0,
    isEmpty = g.empty and true or false,
    heldAtEnd = Adapter.heldAtEnd and true or false,
    -- Abschlusskarte: „Weiter mit …“
    nextTitle = Adapter.heldAtEnd and Adapter:NextGuideTitle() or nil,
  }
end

function Adapter:NextGuideTitle()
  local n = rxp and nextGuideOf(rxp.currentGuide)
  if not n then return nil end
  local ok, name = pcall(rxp.GetGuideName, n)
  return (ok and name) or n.displayname or n.name
end

function Adapter:GetCurrentIndex()
  if not (rxp and rxp.currentGuide) then return nil end
  local ok, idx = pcall(rxp.GetGuideProgress)
  return ok and tonumber(idx) or nil
end

-- Schritte, die RestedXP selbst nicht anzeigt (IsFrameShown, GuideWindow.lua:197)
local function isHiddenStep(step)
  return step.hidewindow or step.hidetip
end

function Adapter:InvalidateSteps()
  mapGen = mapGen + 1
end

local function mapStep(step)
  local now = GetTime and GetTime() or 0
  local c = mappedSteps[step]
  if c and c.gen == mapGen and now - c.at < MAP_TTL then return c.out end
  local out = ns.Mapping.MapStep(step, mapDeps)
  mappedSteps[step] = { gen = mapGen, at = now, out = out }
  return out
end

function Adapter:GetActiveSteps()
  local out = {}
  local list = rxp and rxp.RXPFrame and rxp.RXPFrame.activeSteps
  if type(list) ~= "table" then return out end
  for i = 1, #list do
    if not isHiddenStep(list[i]) then
      out[#out + 1] = mapStep(list[i])
    end
  end
  table.sort(out, function(a, b) return (a.index or 0) < (b.index or 0) end)
  return out
end

function Adapter:GetUpcomingSteps(fromIndex, n)
  local out = {}
  local g = rxp and rxp.currentGuide
  if not (g and g.steps) then return out end
  for i = (fromIndex or 0) + 1, #g.steps do
    if #out >= n then break end
    local step = g.steps[i]
    if step and not step.active and not step.completed and not isHiddenStep(step) then
      local mapped = mapStep(step)
      -- ohne anzeigbaren Text nicht in „Danach“ (Spieltest: „48 ·“ ohne alles)
      local shown = false
      for _, t in ipairs(mapped.tasks or {}) do
        if type(t.text) == "string" and t.text:find("%S") then shown = true; break end
      end
      if shown then out[#out + 1] = mapped end
    end
  end
  return out
end

-- n Schritte ab fromIndex + 1, auch erledigte und aktive (Vorschau: die Karte zeigt den angezeigten Schritt)
function Adapter:GetStepsFrom(fromIndex, n)
  local out = {}
  local g = rxp and rxp.currentGuide
  if not (g and g.steps) then return out end
  for i = (fromIndex or 0) + 1, #g.steps do
    if #out >= n then break end
    local step = g.steps[i]
    if step and not isHiddenStep(step) then out[#out + 1] = mapStep(step) end
  end
  return out
end

function Adapter:GetGuideList()
  local out = {}
  if not (rxp and rxp.guideList) then return out end
  for display, data in pairs(rxp.guideList) do
    -- "+"-Gruppen sind Farm-Guides, die RestedXP nur mit Freischaltung zeigt
    local isFarm = type(display) == "string" and display:sub(1, 1) == "+"
    if not isFarm and type(data) == "table" and type(data.names_) == "table" then
      local guides = {}
      for _, identity in ipairs(data.names_) do
        -- Form laut GuideLoader.lua:196: {name = ..., group = ...}
        local name, group = identity.name, identity.group
        local g = name and group and rxp.GetGuideTable(group, name)
        local active = g and (type(rxp.IsGuideActive) ~= "function" or rxp.IsGuideActive(g))
        if g and active then
          guides[#guides + 1] = {
            name = name, group = group, subgroup = g.subgroup,
            displayName = g.displayname or name,
          }
        end
      end
      if #guides > 0 then
        out[#out + 1] = { display = display, weight = tonumber(data.weight_) or 0, guides = guides }
      end
    end
  end
  return out
end

-- Guide-Import von RestedXP (wie dessen Menüpunkt „Import guide“)
function Adapter:CanImport()
  local gi = rxp and rxp.guideImporter
  return type(gi) == "table" and type(gi.Open) == "function"
end

function Adapter:OpenImport()
  if self:CanImport() then rxp.guideImporter:Open() end
end

-- RestedXP-Option: ungenutzte Guides (*-Gruppen) im Menü zeigen
function Adapter:ShowUnusedGuides()
  local p = rxp and rxp.settings and rxp.settings.profile
  return p and p.showUnusedGuides == true or false
end

-- Aktionen ------------------------------------------------------------------
function Adapter:NextStep()
  if rxp then rxp.NextStep() end
end

-- Aufräumen (ns.Cleanup): Quest-Gegenstände in den Taschen, die keine Quest im Log, kein kommender Guide-Schritt und
-- keine offene Quest laut RestedXP mehr braucht
local function bagItems()
  local C = C_Container
  local numSlots = C and C.GetContainerNumSlots or GetContainerNumSlots
  local info = C and C.GetContainerItemInfo or GetContainerItemInfo
  local qinfo = C and C.GetContainerItemQuestInfo or GetContainerItemQuestInfo
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local nameOf = (C_Item and C_Item.GetItemNameByID) or function(id) return (GetItemInfo(id)) end
  local out = {}
  if not (numSlots and info and instant) then return out end
  for bag = 0, 4 do
    for slot = 1, (numSlots(bag) or 0) do
      local i = info(bag, slot)
      local id, count
      if type(i) == "table" then id, count = i.itemID, i.stackCount else id, count = select(10, info(bag, slot)), select(2, info(bag, slot)) end
      if id then
        local classID = select(6, instant(id))
        local starter
        if qinfo then
          local q = qinfo(bag, slot)
          local qid = type(q) == "table" and q.questID or select(2, qinfo(bag, slot))
          if tonumber(qid) and qid > 0 then starter = qid end
        end
        out[#out + 1] = { id = id, name = nameOf(id), classID = classID, bag = bag, slot = slot, count = count,
          starter = starter }
      end
    end
  end
  return out
end

-- Ziele und Texte aller Quests im Log; die Auswahl im Questlog bleibt, wie sie war
local function questLogText()
  local parts = {}
  local n = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
  local sel = GetQuestLogSelection and GetQuestLogSelection()
  for i = 1, n do
    local title, _, _, isHeader = GetQuestLogTitle(i)
    if not isHeader then
      parts[#parts + 1] = tostring(title or "")
      for j = 1, (GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(i) or 0) do
        parts[#parts + 1] = tostring((GetQuestLogLeaderBoard(j, i)) or "")
      end
      if SelectQuestLogEntry and GetQuestLogQuestText then
        SelectQuestLogEntry(i)
        local desc, obj = GetQuestLogQuestText()
        parts[#parts + 1] = tostring(desc or "") .. "\n" .. tostring(obj or "")
      end
    end
  end
  if sel and SelectQuestLogEntry then SelectQuestLogEntry(sel) end
  return table.concat(parts, "\n")
end

-- Gegenstände, die der Guide ab dem aktuellen Schritt und die nächsten (geladenen) Guides noch nennen. Lieber zu
-- viel: jede Nummer an einem Element zählt
local function addElementItems(set, el)
  for _, k in ipairs({ "id", "itemId", "itemID" }) do
    if tonumber(el[k]) then set[tonumber(el[k])] = true end
  end
  for _, k in ipairs({ "items", "itemIds", "ids" }) do
    if type(el[k]) == "table" then
      for _, v in ipairs(el[k]) do if tonumber(v) then set[tonumber(v)] = true end end
    end
  end
end

local function guideItems()
  local set = {}
  local g = rxp and rxp.currentGuide
  local okP, cur = pcall(rxp.GetGuideProgress)
  local from = okP and tonumber(cur) or 1
  local seen = {}
  for n = 0, 3 do
    if not g or seen[g] then break end
    seen[g] = true
    for i, step in ipairs(type(g.steps) == "table" and g.steps or {}) do
      if n > 0 or i >= from then
        for _, el in ipairs(type(step) == "table" and step.elements or {}) do
          if type(el) == "table" then addElementItems(set, el) end
        end
      end
    end
    g = nextGuideOf(g)
  end
  return set
end

function Adapter:CleanupItems()
  if not (rxp and ns.Cleanup) then return {} end
  local isDone = function(q)
    if ns.QuestState then return ns.QuestState:IsCompleted(q) end
    return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) or false
  end
  return ns.Cleanup.Leftovers(bagItems(), {
    logText = questLogText(), guideItems = guideItems(),
    questOf = type(rxp.questItemList) == "table" and rxp.questItemList or {}, isDone = isDone,
  })
end

-- Aufräumen am Guide-Ende (Nutzerwunsch: „erst zum Schluss vom Guide, damit nochmal alles aufgeräumt wird, was den
-- Guide betrifft“). Gemessen an der ganzen folgenden Guide-Kette (wie RestedXPs eigenes Aufräumen an der Route):
-- was ein kommender Guide noch braucht, bleibt. Je Guide einmal berechnet (die Kette einzulesen kostet etwas).
local MAX_LATER = 60
local laterCache = {}

-- Schritte eines Guides, auch wenn RestedXP ihn noch nicht geladen hat (eingelesen wie in planOpen)
local function guideSteps(g)
  if type(g) ~= "table" then return nil end
  local ok, steps, f = pcall(function()
    local src = g
    if type(src.steps) ~= "table" and rxp.FetchGuide then src = rxp:FetchGuide(g) end
    if type(src) ~= "table" then return nil end
    local p = rxp.ProcessGuideTable and rxp.ProcessGuideTable(src) or src
    return type(p) == "table" and p.steps or nil, src
  end)
  if not (ok and type(steps) == "table") then return nil end
  return steps, f
end

local function questIdIn(guide)
  return function(id) return tonumber(rxp.GetQuestId and rxp.GetQuestId(id, guide) or id) or tonumber(id) end
end

-- { refs, turnins, read = Anzahl gelesener Guides, complete = ganze Kette gelesen }
local function laterQuests(g)
  local key = tostring(g.key or g.name)
  if laterCache[key] then return laterCache[key] end
  local out = { refs = {}, turnins = {}, read = 0, complete = true }
  local seen, ng = { [g] = true }, nextGuideOf(g)
  for _ = 1, MAX_LATER do
    if not ng or seen[ng] then break end
    seen[ng] = true
    local steps, src = guideSteps(ng)
    if not steps then out.complete = false; break end
    out.read = out.read + 1
    local qid = questIdIn(src or ng)
    for _, step in ipairs(steps) do
      for _, el in ipairs(type(step) == "table" and step.elements or {}) do
        if type(el) == "table" then
          for _, raw in ipairs(type(el.ids) == "table" and el.ids or { el.questId }) do
            local id = tonumber(raw) and qid(raw)
            if id then
              out.refs[id] = true
              if el.tag == "turnin" or el.tag == "turninmultiple" then out.turnins[id] = true end
            end
          end
        end
      end
    end
    ng = nextGuideOf(ng)
  end
  laterCache[key] = out
  return out
end

-- → nil (nicht am Ende) oder { items, abandon = { { id, name } }, turnin = { { id, name, npc, zone } } }
function Adapter:GuideCleanup()
  local g = rxp and rxp.currentGuide
  local CL, QS = ns.Cleanup, ns.QuestState
  if not (Adapter.heldAtEnd and CL and QS and type(g) == "table" and type(g.steps) == "table") then return nil end
  local qid = questIdIn(g)
  local mine = {}
  for id in pairs(CL.GuideQuests(g.steps)) do mine[qid(id)] = true end
  local later = laterQuests(g)
  local plan = CL.QuestPlan(mine, later, {
    inLog = function(id) return QS:IsInLog(id) end,
    isReady = function(id) return QS.IsReady and QS:IsReady(id) or false end,
    isDone = function(id) return QS:IsCompleted(id) end,
  })
  local okI, items = pcall(self.CleanupItems, self)
  local out = { items = CL.ForGuide(okI and items or {}, mine), abandon = {}, turnin = {} }
  local function title(id) return QS.Title and QS:Title(id) or ("#" .. id) end
  -- aufgeben nur, wenn die ganze folgende Kette gelesen ist: sonst braucht sie vielleicht ein späterer Guide
  if later.read > 0 and later.complete then
    for _, id in ipairs(plan.abandon) do out.abandon[#out.abandon + 1] = { id = id, name = title(id) } end
  end
  for _, id in ipairs(plan.turnin) do
    local e = { id = id, name = title(id) }
    local q = ns.QuestieData and ns.QuestieData.GetQuest and ns.QuestieData:GetQuest(id)
    local fin = type(q) == "table" and type(q.finishers) == "table" and q.finishers[1]
    if type(fin) == "table" then
      e.npc = fin.name
      local okM, info = pcall(function() return C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(fin.uiMap) end)
      e.zone = okM and type(info) == "table" and info.name or nil
    end
    out.turnin[#out.turnin + 1] = e
  end
  return out
end

-- „Du bist schon da“ (ns.TravelStep, Spieltest 43-44 Tanaris): aktueller reiner Reise-Schritt, dessen Flugziel in
-- deinem Gebiet liegt → Name des Gebiets aus dem Spiel, sonst nil. Überspringen nur per Knopf (GuideWindow).
local fpNames
function Adapter:AlreadyThere(step)
  if not (rxp and ns.TravelStep and type(step) == "table" and step.active) then return nil end
  if ns.db and ns.db.window and ns.db.window.travelSkip == false then return nil end
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo and type(rxp.GetMapId) == "function") then return nil end
  if not fpNames then
    local faction = (type(rxp.player) == "table" and rxp.player.faction) or (UnitFactionGroup and UnitFactionGroup("player"))
    local db = type(rxp.FPDB) == "table" and rxp.FPDB[faction]
    if type(db) ~= "table" then return nil end
    fpNames = {}
    for _, fp in pairs(db) do
      if type(fp) == "table" and type(fp.name) == "string" then fpNames[#fpNames + 1] = fp.name end
    end
  end
  local maps, m = {}, C_Map.GetBestMapForUnit("player")
  for _ = 1, 10 do
    if not m or m == 0 or maps[m] then break end
    maps[m] = true
    local info = C_Map.GetMapInfo(m)
    m = info and info.parentMapID
  end
  local conv = type(rxp.mapConversion) == "table" and rxp.mapConversion or {}
  local id = ns.TravelStep.AlreadyThere(step, fpNames, function(zone)
    local raw = rxp.GetMapId(zone)
    return raw and (conv[raw] or raw)
  end, maps)
  local info = id and C_Map.GetMapInfo(id)
  return info and info.name or nil
end

-- Bank-Schritt ohne etwas zum Einlagern überspringen (ns.BankStep, Nutzerwunsch Gimblethorn; wie Zygor). Nur der
-- aktuelle Schritt, einmal je Schritt – wer mit „Zurück“ hingeht, bleibt dort.
local bankSkipped = {}
function Adapter:ResetBankSkips() bankSkipped = {} end
function Adapter:CheckBankStep()
  if not (rxp and ns.BankStep and rxp.currentGuide and Adapter.loadDepth == 0) then return end
  if ns.db and ns.db.window and ns.db.window.bankSkip == false then return end
  local ok, idx = pcall(rxp.GetGuideProgress)
  local steps = rxp.currentGuide.steps
  local step = ok and type(steps) == "table" and steps[tonumber(idx) or 0]
  if not (type(step) == "table" and step.active) then return end
  local key = tostring(rxp.currentGuide.name) .. "#" .. tostring(step.stepId or idx)
  if bankSkipped[key] then return end
  local get = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not get then return end
  if ns.BankStep.NothingToDeposit(step, function(id) return get(id) end) then
    bankSkipped[key] = true
    rxp.NextStep()
  end
end

-- Einzelner Schritt, nil bei versteckten oder leeren Schritten (z. B. „#label …“)
function Adapter:GetStepAt(i)
  local g = rxp and rxp.currentGuide
  local step = g and g.steps and g.steps[i]
  if not step or isHiddenStep(step) then return nil end
  local mapped = mapStep(step)
  if #mapped.tasks == 0 then return nil end
  mapped.index = mapped.index or i
  return mapped
end

function Adapter:GetAllSteps()
  local out = {}
  local g = rxp and rxp.currentGuide
  for i = 1, (g and g.steps and #g.steps or 0) do
    local s = self:GetStepAt(i)
    if s then out[#out + 1] = s end
  end
  return out
end

-- Stand je Schritt aus dem Spiel (ns.GuideOpen.StepState) für die Schrittliste: { [Schrittnummer] = "open"/"done" }
function Adapter:GetStepStates()
  local g = rxp and rxp.currentGuide
  if not (g and type(g.steps) == "table" and ns.GuideOpen and ns.QuestState) then return nil end
  local function qid(id) return tonumber(rxp.GetQuestId and rxp.GetQuestId(id, g) or id) or id end
  local function isDone(id) return ns.QuestState:IsCompleted(qid(id)) end
  local function inLog(id) return ns.QuestState:IsInLog(qid(id)) end
  local q = {
    canTake = function(id) return Adapter:CanTakeQuest(qid(id), g.group) end,
    isReady = function(id, obj, max)
      local QS, n = ns.QuestState, qid(id)
      if obj and QS.IsObjectiveDone then return QS:IsObjectiveDone(n, obj, max) end
      return QS.IsReady and QS:IsReady(n)
    end,
  }
  local out = {}
  for i, step in ipairs(g.steps) do out[i] = ns.GuideOpen.StepState(step, isDone, inLog, q) end
  return out
end

function Adapter:GoToStep(n)
  if rxp then rxp.SetStep(n) end
end

-- Menü-Aktionen, die es nur gibt, wenn RestedXP sie anbietet
local CAN = {
  reload = function() return type(rxp.ReloadGuide) == "function" end,
  options = function() return rxp.settings and type(rxp.settings.OpenSettings) == "function" end,
  feedback = function() return type(rxp.comms) == "table" and type(rxp.comms.OpenBugReport) == "function" end,
}

function Adapter:Can(action)
  return rxp ~= nil and CAN[action] ~= nil and CAN[action]() and true or false
end

function Adapter:ReloadGuide()
  if self:Can("reload") then rxp:ReloadGuide(true) end
end

function Adapter:OpenOptions()
  if self:Can("options") then rxp.settings.OpenSettings() end
end

function Adapter:OpenFeedback(n)
  if self:Can("feedback") then rxp.comms.OpenBugReport(n) end
end

function Adapter:SetTaskSkipped(task, value)
  if not (rxp and task and task.ref) then return end
  -- wie RestedXPs Checkbox (GuideWindow.lua:231-244)
  local el = task.ref
  if value and not el.skip and type(el.OnComplete) == "function" then el.OnComplete(el) end
  task.ref.skip = value and true or false
  rxp.updateSteps = true
  rxp.UpdateMap()
  queue(ns.E.TASKS_UPDATED)
end

-- „Click here“-Zeile: RestedXPs eigenes Fenster zum Kopieren der Adresse (functions.lua LinkOnClick).
-- true, wenn es geöffnet wurde
function Adapter:OpenLink(task)
  local url = task and task.url
  local comms = rxp and rxp.comms
  if not (type(url) == "string" and url ~= "" and type(comms) == "table" and type(comms.OpenLink) == "function") then
    return false
  end
  comms.OpenLink(url)
  return true
end

-- „Als erledigt markieren“ (wie Zygor): RestedXPs eigenes Abhaken
function Adapter:CompleteTask(task)
  if not (rxp and task and task.ref and type(rxp.SetElementComplete) == "function") then return end
  rxp.SetElementComplete(task.ref)
  queue(ns.E.TASKS_UPDATED)
end

-- „Schritt als erledigt markieren“: alle offenen echten Aufgaben abhaken (RestedXP geht dann weiter).
-- Anzeigezeilen (textOnly) haben keinen Haken; Zeilen ohne tag sind manuelle Haken.
function Adapter:CompleteStep(index)
  local g = rxp and rxp.currentGuide
  local step = g and g.steps and g.steps[index]
  if not step then return end
  for _, el in ipairs(step.elements or {}) do
    if type(el) == "table" and not (el.textOnly or el.completed or el.skip) then
      if el.tag and type(rxp.SetElementComplete) == "function" then
        rxp.SetElementComplete(el)
      elseif not el.tag and type(el.text) == "string" then
        el.completed = true
      end
    end
  end
  rxp.updateSteps = true
  queue(ns.E.TASKS_UPDATED)
end

function Adapter:LoadGuide(group, name)
  if not rxp then return end
  local g = rxp.GetGuideTable(group, name)
  if g then rxp:LoadGuide(g) end
end

-- gibt es diesen Guide (noch)? Guide-Tabs räumen sonst still auf
function Adapter:HasGuide(group, name)
  if not (rxp and group and name) then return false end
  local ok, g = pcall(rxp.GetGuideTable, group, name)
  return ok and g ~= nil
end

-- Schlüssel eines Guides (wie GetGuide().key), damit „+“ den Tab vor dem Laden anlegen kann
function Adapter:GuideKey(group, name)
  if not (rxp and group and name) then return nil end
  local ok, g = pcall(rxp.GetGuideTable, group, name)
  return ok and g and g.key or nil
end

-- angehaltenen Guide in den Charakterdaten merken (Spieltest: nach /reload lud RestedXP ihn am Ende, sprang zum
-- nächsten Guide und der Tab ging zu)
local function keepHold()
  if ns.cdb then ns.cdb.heldGuide = Adapter.hold end
end

function Adapter:LoadNextGuide()
  Adapter.hold, Adapter.heldAtEnd, Adapter.opened = nil, false, nil
  keepHold()
  if rxp and rxp.functions and rxp.functions.next then rxp.functions.next() end
end

-- Selbst geöffneter Guide (Spieltest 45-46 Tanaris, Spec 2026-12-23): RestedXP prüft beim Öffnen erst ab dem
-- gemerkten Schritt und lädt bei „alles erledigt“ sofort den nächsten Guide. Hier beginnt er bei der ersten
-- offenen Quest (ns.GuideOpen), und ein fertiger Guide bleibt am Ende stehen, bis du „Nächster Guide“ klickst.
-- Am Ende eines Guides, den du beim Spielen fertig machst, springt RestedXP weiter wie gewohnt.
-- Quest annehmbar? false, wenn eine Vorquest weder abgegeben noch im Log ist (Spieltest 45-46 Tanaris: Folgequest
-- 1189 ohne 1188 galt als offen). Vorquests aus Questie, sonst aus RestedXPs Quest-Daten der Guide-Gruppe;
-- nil = unbekannt. Vorquest im Log zählt: ihre Abgabe kommt dann im Guide davor.
function Adapter:CanTakeQuest(id, group)
  id = tonumber(id)
  local QS = ns.QuestState
  if not (id and QS) then return nil end
  local function have(p)
    p = tonumber(p)
    return p ~= nil and (QS:IsCompleted(p) or QS:IsInLog(p)) and true or false
  end
  local pre = ns.QuestieData and ns.QuestieData.GetPrereqs and ns.QuestieData:GetPrereqs(id)
  if type(pre) == "table" then
    for _, p in ipairs(pre.preGroup or {}) do if not have(p) then return false end end
    local single = pre.preSingle or {}
    if #single == 0 then return true end
    for _, p in ipairs(single) do if have(p) then return true end end
    return false
  end
  local cur = rxp and rxp.currentGuide
  group = group or (type(cur) == "table" and cur.group)
  group = type(group) == "string" and group:gsub("^%*", "") or nil
  local db = rxp and type(rxp.QuestDB) == "table" and group and rxp.QuestDB[group] or (rxp and rxp.QuestDBLegacy)
  local q = type(db) == "table" and db[id]
  if type(q) ~= "table" then return nil end
  local prev = q.previousQuest
  if type(prev) == "number" then return have(prev) end
  if type(prev) ~= "table" or #prev == 0 then return true end
  local any = false
  for _, p in ipairs(prev) do
    if have(p) then any = true elseif not q.preQuestAny then return false end
  end
  return (not q.preQuestAny) or any
end

local function planOpen(g, how)
  if not (ns.GuideOpen and ns.QuestState and type(rxp.SaveGuideProgress) == "function") then return nil end
  local f = g
  if type(f.steps) ~= "table" and rxp.FetchGuide then f = rxp:FetchGuide(g) end
  if type(f) ~= "table" or type(f.steps) ~= "table" then return nil end
  local p = rxp.ProcessGuideTable and rxp.ProcessGuideTable(f) or f
  local steps = type(p) == "table" and p.steps
  if type(steps) ~= "table" then return nil end
  local saved, savedId = rxp.GetGuideProgress(g)
  if savedId then
    for i, s in ipairs(steps) do if s.stepId == savedId then saved = i; break end end
  end
  local function qid(id) return tonumber(rxp.GetQuestId and rxp.GetQuestId(id, f) or id) or id end
  local function isDone(id) return ns.QuestState:IsCompleted(qid(id)) end
  local function inLog(id) return ns.QuestState:IsInLog(qid(id)) end
  -- schon einmal von selbst ans Ende gelaufen, Quest-Stand gleich: gleich am Ende (ns.GuideOpen.Fingerprint)
  local fp = ns.GuideOpen.Fingerprint and ns.GuideOpen.Fingerprint(steps, isDone, inLog)
  local known = fp and ns.cdb and type(ns.cdb.finishedAt) == "table" and ns.cdb.finishedAt[g.name] == fp
  if known and #steps > 0 then
    return { hold = true, step = #steps, stepId = steps[#steps].stepId, finished = true, fp = fp }
  end
  local plan = ns.GuideOpen.Plan(steps, saved, isDone, inLog, how, {
      canTake = function(id) return Adapter:CanTakeQuest(qid(id), f.group or g.group) end,
      isReady = function(id, obj, max)
        local QS, n = ns.QuestState, qid(id)
        if obj and QS.IsObjectiveDone then return QS:IsObjectiveDone(n, obj, max) end
        return QS.IsReady and QS:IsReady(n)
      end,
    })
  if plan then plan.fp = fp end
  if plan and plan.step then
    local s = steps[plan.step]
    plan.stepId = s and s.stepId
    -- fürs Protokoll: was in diesem Schritt als offen galt (Tag und Quest)
    local why = {}
    for _, el in ipairs(type(s) == "table" and s.elements or {}) do
      local id = type(el) == "table" and (el.questId or (type(el.ids) == "table" and table.concat(el.ids, "/")))
      if id then why[#why + 1] = tostring(el.tag) .. " " .. tostring(id) .. (el.obj and ("#" .. tostring(el.obj)) or "") end
    end
    plan.why = #why > 0 and table.concat(why, ", ") or nil
  end
  return plan
end

-- Platz im Guide schützen (ns.GuidePlace; Spieltest Tanaris, auch ohne RestedUI nachgestellt): RestedXP liest einen
-- Guide nach /reload abwechselnd in zwei Fassungen mit anderen Schritt-Kennungen ein und springt dann über die Nummer
-- weiter, bis in den nächsten Guide. RestedUI merkt sich den Schritt mit Inhalt und stellt ihn nach dem Laden zurück.
Adapter.loadDepth = 0
local function placeKey(g) return tostring(g.group) .. "||" .. tostring(g.name) end
local function guardOn()
  return ns.GuidePlace and ns.cdb and not (ns.db and ns.db.window and ns.db.window.guardPlace == false)
end

function Adapter:RememberPlace()
  local cur = rxp and rxp.currentGuide
  if not (guardOn() and type(cur) == "table" and not cur.empty and type(cur.steps) == "table") then return end
  local ok, idx = pcall(rxp.GetGuideProgress)
  local place = ok and ns.GuidePlace.Remember(cur.steps, tonumber(idx))
  if not place then return end
  ns.cdb.places = ns.cdb.places or {}
  ns.cdb.places[placeKey(cur)] = place
end

-- Stelle, an die der gemerkte Schritt in der geladenen Fassung gehört (nil = passt oder nicht auffindbar)
function Adapter:PlaceTarget()
  local cur = rxp and rxp.currentGuide
  if not (guardOn() and type(cur) == "table" and type(cur.steps) == "table" and ns.cdb.places) then return nil end
  if Adapter.skipRestore then return nil end
  return ns.GuidePlace.Find(cur.steps, ns.cdb.places[placeKey(cur)])
end

function Adapter:RestorePlace()
  local i = self:PlaceTarget()
  Adapter.skipRestore = nil
  if not i then return end
  local ok, cur = pcall(rxp.GetGuideProgress)
  if ok and tonumber(cur) == i then return end
  Adapter.restoring = true
  local okS, err = pcall(rxp.SetStep, i)
  Adapter.restoring = false
  if ns.gdb then
    local log = ns.gdb.guideLoads or {}
    ns.gdb.guideLoads = log
    log[#log + 1] = string.format("  restored %s %s→%d", tostring(rxp.currentGuide.name), tostring(ok and cur), i)
    while #log > 20 do table.remove(log, 1) end
  end
  if not okS then error(err, 0) end
end

-- how = "menu" (im Guide-Menü gewählt) oder "tab" (Tab gewechselt)
function Adapter:OpenGuide(group, name, how)
  if not rxp then return end
  local g = rxp.GetGuideTable(group, name)
  if not g then return end
  Adapter.hold, Adapter.heldAtEnd = nil, false
  local finished, fp = false, nil
  if not (ns.db and ns.db.window and ns.db.window.guideReopen == false) then
    local ok, plan = pcall(planOpen, g, how)
    if not ok and ns.ReportError then ns.ReportError(plan) end
    if ok and plan then
      finished, fp = plan.finished == true, plan.fp
      -- selbst gewählter Startschritt geht vor dem gemerkten Platz
      if plan.step then
        rxp.SaveGuideProgress(g, plan.step, plan.stepId); Adapter.skipRestore = true
        if ns.gdb then -- belegt im Verlauf, warum ein Guide weiter vorn begann
          local log = ns.gdb.guideLoads or {}
          ns.gdb.guideLoads = log
          log[#log + 1] = finished and string.format("  opened %s (%s) finished, at the end", tostring(name), tostring(how))
            or string.format("  opened %s (%s) at first open step %d", tostring(name), tostring(how), plan.step)
              .. (plan.why and ": " .. plan.why or "")
          while #log > 20 do table.remove(log, 1) end
        end
      end
      if plan.hold then Adapter.hold = g.name end
    end
  end
  Adapter.opened = { name = g.name, at = GetTime and GetTime() or 0, fp = fp }
  keepHold()
  -- fertig: der Abschluss gilt schon während des Ladens (Spieltest: sonst blitzte kurz der letzte Schritt auf)
  if finished and Adapter.hold == g.name then Adapter.heldAtEnd = true end
  rxp:LoadGuide(g)
  -- fertig: gleich „Guide abgeschlossen“, auch wenn RestedXP am letzten Schritt nicht von selbst weiterwill
  if finished and Adapter.hold == g.name then
    Adapter.heldAtEnd = true
    queue(ns.E.STEP_CHANGED)
  end
end

-- RestedXPs Sprung am Guide-Ende (SetStep über das Ende → functions.next() ohne Werte) für den gehaltenen Guide
-- anhalten; alle anderen Aufrufe (Links im Guide, Klicks, Abfragen) unverändert
Adapter.OPEN_RUN = 20 -- Sekunden nach dem Öffnen, in denen ein Durchlaufen bis ans Ende gehalten wird

function Adapter:InstallGuideHold()
  local fns = rxp and rxp.functions
  if type(fns) ~= "table" or type(fns.next) ~= "function" or Adapter.holdInstalled then return end
  Adapter.holdInstalled = true
  local orig = fns.next
  fns.next = function(skip, guide, ...)
    local cur = rxp.currentGuide
    -- weiter zum nächsten Guide: am Ende (ohne Werte) oder über den „.next“-Schritt am Guide-Ende (RestedXP ruft
    -- dann next(Element-Tabelle) auf; Spieltest Tanaris: letzter Schritt „48 ·“ lud trotz Halten weiter)
    local moving = (skip == nil and guide == nil)
      or (type(skip) == "table" and type(skip.element) == "table" and skip.element.next ~= nil)
    -- nach /reload: der gemerkte, angehaltene Guide hält wieder
    if moving and not Adapter.hold and cur and ns.cdb and ns.cdb.heldGuide == cur.name then Adapter.hold = cur.name end
    if moving and Adapter.hold and cur and cur.name == Adapter.hold then
      if not Adapter.heldAtEnd then
        Adapter.heldAtEnd = true
        queue(ns.E.STEP_CHANGED)
      end
      return nil
    end
    -- Spieltest 43-44 Tanaris: RestedUI hielt einen Schritt für offen, den RestedXP überspringt; RestedXP lief dann
    -- gleich nach dem Öffnen bis ans Ende und lud den nächsten Guide. Selbst geöffnet heißt: am Ende stehen bleiben.
    local o = Adapter.opened
    if moving and not Adapter.hold and o and cur and cur.name == o.name and GetTime
      and GetTime() - o.at <= Adapter.OPEN_RUN then
      Adapter.hold, Adapter.heldAtEnd, Adapter.opened = cur.name, true, nil
      keepHold()
      -- RestedXP hat bewiesen, dass der Guide bei diesem Quest-Stand fertig ist: nächstes Mal gleich ans Ende
      if o.fp and ns.cdb then
        ns.cdb.finishedAt = type(ns.cdb.finishedAt) == "table" and ns.cdb.finishedAt or {}
        ns.cdb.finishedAt[cur.name] = o.fp
      end
      if ns.gdb then
        local log = ns.gdb.guideLoads or {}
        ns.gdb.guideLoads = log
        log[#log + 1] = string.format("  held %s at the end right after opening", tostring(cur.name))
        while #log > 20 do table.remove(log, 1) end
      end
      queue(ns.E.STEP_CHANGED)
      return nil
    end
    -- beim Laden über eine falsche Nummer ans Ende geraten (andere Fassung): nicht weiter, RestorePlace stellt zurück
    if moving and Adapter.loadDepth > 0 and Adapter:PlaceTarget() then return nil end
    -- weiter zum nächsten Guide: die Tabs schließen den fertigen, wenn der nächste schon offen ist (GuideTabs)
    if moving and cur then Adapter.nextFrom = cur.key end
    local r = { orig(skip, guide, ...) }
    if rxp.currentGuide == cur then Adapter.nextFrom = nil end
    return unpack(r)
  end
  -- Laden klammern: währenddessen wird kein Platz gemerkt, danach der gemerkte wiederhergestellt
  local origLoad = rxp.LoadGuide
  rxp.LoadGuide = function(self, ...)
    Adapter.loadDepth = Adapter.loadDepth + 1
    local r = { pcall(origLoad, self, ...) }
    Adapter.loadDepth = Adapter.loadDepth - 1
    if Adapter.loadDepth == 0 then
      local okR, err = pcall(Adapter.RestorePlace, Adapter)
      if not okR and ns.ReportError then ns.ReportError(err) end
    end
    if not r[1] then error(r[2], 0) end
    return unpack(r, 2, table.maxn(r))
  end
  -- ein anderer Guide geladen (auch über RestedXP selbst): wieder RestedXPs Verhalten
  hooksecurefunc(rxp, "LoadGuide", function(_, g)
    if Adapter.hold and not (type(g) == "table" and g.name == Adapter.hold) then
      Adapter.hold, Adapter.heldAtEnd = nil, false
    end
    if Adapter.opened and not (type(g) == "table" and g.name == Adapter.opened.name) then Adapter.opened = nil end
    -- ein anderer Guide: das Gemerkte gilt nicht mehr (derselbe Guide beim Reload behält es)
    if ns.cdb and ns.cdb.heldGuide and not (type(g) == "table" and g.name == ns.cdb.heldGuide) then
      ns.cdb.heldGuide = nil
    end
  end)
end

-- RestedXP-Fenster unsichtbar schalten ---------------------------------------
-- Niemals Hide(): RestedXP setzt sonst addon.isHidden und stoppt seine Logik.
local rxpHidden = false
local savedMouse = setmetatable({}, { __mode = "k" })
local savedWheel = setmetatable({}, { __mode = "k" })

local function applyHidden(frame)
  if savedMouse[frame] == nil and frame.IsMouseEnabled then
    savedMouse[frame] = frame:IsMouseEnabled() and true or false
  end
  if savedWheel[frame] == nil and frame.IsMouseWheelEnabled then
    savedWheel[frame] = frame:IsMouseWheelEnabled() and true or false
  end
  if frame.EnableMouse then pcall(frame.EnableMouse, frame, false) end
  -- EnableMouse(false) schaltet das Mausrad nicht ab (ScrollFrame-Template)
  if frame.EnableMouseWheel then pcall(frame.EnableMouseWheel, frame, false) end
  if frame.GetChildren then
    local children = { frame:GetChildren() }
    for i = 1, #children do applyHidden(children[i]) end
  end
end

local function applyVisible(frame)
  if savedMouse[frame] ~= nil and frame.EnableMouse then
    pcall(frame.EnableMouse, frame, savedMouse[frame])
    savedMouse[frame] = nil
  end
  if savedWheel[frame] ~= nil and frame.EnableMouseWheel then
    pcall(frame.EnableMouseWheel, frame, savedWheel[frame])
    savedWheel[frame] = nil
  end
  if frame.GetChildren then
    local children = { frame:GetChildren() }
    for i = 1, #children do applyVisible(children[i]) end
  end
end

-- Ganzer Baum bei Guide-/Schrittwechsel, sonst nur der aktuelle Schritt
-- (RestedXPs UpdateText schaltet dort die Maus wieder an).
-- RestedXPs Beta-Oberfläche „V2“ (Beta-Features + V2 aktiv) hat eigene Rahmen
-- direkt an UIParent; die erbt die Transparenz von RXPFrame nicht.
-- Sie entstehen erst bei Bedarf, daher bei jedem Durchlauf neu einsammeln.
local function v2Frames()
  local out = {}
  local state = rxp and type(rxp.v2) == "table" and rxp.v2.state
  if type(state) ~= "table" then return out end
  local function add(f)
    if type(f) == "table" and f.SetAlpha then out[#out + 1] = f end
  end
  add(type(state.guideWindow) == "table" and state.guideWindow.frame)
  local name = rxp.player and rxp.player.name
  local ps = name and type(state.player) == "table" and state.player[name]
  add(type(ps) == "table" and ps.activeStepFrame)
  return out
end

-- RestedXPs Gruppenfenster („Active Party Steps“): RestedUI zeigt die Gruppe selbst (ns.Party) und
-- blendet es dann immer aus, auch wenn RestedXPs Guide-Fenster sichtbar ist (Nutzerwunsch)
local partyHidden = false
local function partyFrame()
  local state = rxp and type(rxp.v2) == "table" and rxp.v2.state
  local f = type(state) == "table" and state.activePartyStepFrame
  f = type(f) == "table" and (f.frame or f) or nil
  return (type(f) == "table" and f.SetAlpha) and f or nil
end

local function hideParty()
  local f = partyFrame()
  if f then
    f:SetAlpha(0)
    applyHidden(f)
  end
end

local function hideV2()
  for _, f in ipairs(v2Frames()) do
    f:SetAlpha(0)
    applyHidden(f)
  end
end

-- RestedXP legt V2-Rahmen erst bei Bedarf an; nach jeder V2-Aktualisierung
-- im nächsten Frame nachziehen (höchstens einmal pro Frame).
local v2Hooked, v2HideScheduled = false, false

local function hookV2()
  if v2Hooked or type(rxp.v2) ~= "table" then return end
  v2Hooked = true
  local function schedule()
    if v2HideScheduled or not (rxpHidden or partyHidden) then return end
    v2HideScheduled = true
    C_Timer.After(0, function()
      v2HideScheduled = false
      if rxpHidden then hideV2() end
      if partyHidden then hideParty() end
    end)
  end
  for _, method in ipairs({ "UpdateGuideWindow", "UpdateActiveStepsFrame", "UpdateActivePartyStepsFrame",
    "RenderActivePartyStepsFrame", "ShowActivePartyStepsFrame", "RefreshActivePartyTabs" }) do
    if type(rxp.v2[method]) == "function" then hooksecurefunc(rxp.v2, method, schedule) end
  end
end

local function reapply()
  if rxpHidden and rxp and rxp.RXPFrame then
    rxp.RXPFrame:SetAlpha(0)
    applyHidden(rxp.RXPFrame)
    hideV2()
  end
  if partyHidden then hideParty() end
end

local function reapplyCurrent()
  if rxpHidden and rxp and rxp.RXPFrame then
    rxp.RXPFrame:SetAlpha(0)
    local current = rxp.RXPFrame.CurrentStepFrame
    if type(current) == "table" and current.GetChildren then
      applyHidden(current)
    end
    hideV2()
  end
end

-- Hat der Spieler RestedXPs Fenster in RestedXP ausgeblendet, steht dessen Logik
-- still (addon.isHidden). Wir schalten das nicht heimlich um, sondern weisen darauf hin.
function Adapter:IsRXPHiddenByUser()
  if not (rxp and rxp.RXPFrame) then return false end
  local profile = rxp.settings and rxp.settings.profile
  if profile and profile.hideGuideWindow then return true end
  if rxp.RXPFrame.IsShown and not rxp.RXPFrame:IsShown() then return true end
  return false
end

-- Diagnose: wer setzt RestedXP wieder sichtbar, obwohl wir es ausblenden?
local alphaResets, lastReset = 0, nil
local alphaHooked = false

local function hookAlpha(frame)
  if alphaHooked or not frame.SetAlpha then return end
  alphaHooked = true
  hooksecurefunc(frame, "SetAlpha", function(_, a)
    if rxpHidden and type(a) == "number" and a > 0 then
      alphaResets = alphaResets + 1
      lastReset = {
        alpha = a,
        time = GetTime and GetTime() or 0,
        stack = debugstack and debugstack(3, 4, 0) or "?",
      }
    end
  end)
end

-- Andock-Leiste: RestedXPs Mini-Rahmen „Aktive Ziele“ / „Aktive Gegenstände“ ------
-- (AceGUI-Widget RXPV2MiniFrame, Targeting.lua:826 / ActiveItemFrame.lua:203).
-- Ein-/Ausblenden und Größe bleiben bei RestedXP; wir nehmen Hintergrund und
-- Ziehen weg und melden Änderungen. Geschützte Knöpfe → nie im Kampf anfassen.
local DOCK_SOURCES = {
  { key = "targets", get = function() return rxp.targeting and rxp.targeting.activeTargetWindow end },
  { key = "items", get = function() return rxp.activeItemWindow end },
}

local function validWidget(w)
  return type(w) == "table" and type(w.frame) == "table" and type(w.title) == "table"
    and type(w.title.text) == "table"
end

function Adapter:GetDockPanels()
  local out = {}
  if not rxp then return out end
  for _, src in ipairs(DOCK_SOURCES) do
    local w = src.get()
    if validWidget(w) then
      out[#out + 1] = { key = src.key, frame = w.frame, title = w.title, titleText = w.title.text, widget = w }
    end
  end
  return out
end

local prepared = setmetatable({}, { __mode = "k" })
local pendingMouse = {}
local dockOnChange
local regenHooked = false

local function hideBackdrop(w)
  rxp.ui.v2:SetFrameBackdropShown(w.frame, false)
  rxp.ui.v2:SetFrameBackdropShown(w.title, false)
end

local function disableDrag(w)
  if InCombatLockdown and InCombatLockdown() then
    pendingMouse[#pendingMouse + 1] = w
    return
  end
  w.frame:EnableMouse(false)
  w.title:EnableMouse(false)
end

function Adapter:PrepareDockPanels(onChange)
  local v2 = rxp and type(rxp.ui) == "table" and rxp.ui.v2
  if not (type(v2) == "table" and type(v2.SetFrameBackdropShown) == "function") then
    return false, "missing: ui.v2.SetFrameBackdropShown"
  end
  local panels = self:GetDockPanels()
  if #panels == 0 then return false, "missing: dock windows" end
  dockOnChange = onChange

  if not regenHooked and events and events.RegisterEvent then
    regenHooked = true
    events:RegisterEvent("PLAYER_REGEN_ENABLED", function()
      local list = pendingMouse
      pendingMouse = {}
      for _, w in ipairs(list) do disableDrag(w) end
    end)
  end

  local function changed() if dockOnChange then dockOnChange() end end
  for _, p in ipairs(panels) do
    local w = p.widget
    if not prepared[w] then
      prepared[w] = true
      hideBackdrop(w)
      if type(w.UpdateSubTheme) == "function" then
        hooksecurefunc(w, "UpdateSubTheme", function() hideBackdrop(w); changed() end)
      end
      disableDrag(w)
      for _, script in ipairs({ "OnShow", "OnHide", "OnSizeChanged" }) do
        w.frame:HookScript(script, changed)
      end
    end
  end
  return true
end

-- Navigation ----------------------------------------------------------
-- RestedXP entscheidet weiter, welches Ziel dran ist (arrowFrame.element, map.lua:1053)
-- und wann es erreicht ist. Wir lesen nur und zeichnen selbst.
local function stepIndexOf(el)
  return type(el.step) == "table" and el.step.index or nil
end

-- RestedXP löscht arrowFrame.element nie (map.lua:1053, 1143, 1226): nur ein noch
-- lebendiges Element zählt, sonst zeigte der Pfeil auf längst erledigte Ziele.
local function isLive(el)
  if el.skip or el.hidden then return false end
  if type(el.step) == "table" and not el.step.active then return false end
  local parent = el.parent
  if type(parent) == "table" and (parent.completed or parent.skip) then return false end
  for _, w in ipairs(rxp.activeWaypoints or {}) do
    if w == el then return true end
  end
  -- Geist: Leichen-/Geistheiler-Ziel steht nicht in activeWaypoints
  return UnitIsGhost and UnitIsGhost("player") and true or false
end

-- Ziel des Pfeils: RestedXP gibt den Pfeil dem ersten offenen Wegpunkt, Nebenbei-Schritte (sticky) stehen
-- vorn. Nutzer (wie Zygor): Pfeil und Linie zum Schritt, den man gerade macht – der erste offene Wegpunkt
-- eines Nicht-Nebenbei-Schritts (normale vor nachrangigen). Ohne einen solchen, oder abgeschaltet
-- (nav.arrowCurrent = false): RestedXPs Wahl.
local function arrowElement()
  local el = rxp and rxp.arrowFrame and rxp.arrowFrame.element
  if type(el) ~= "table" or type(el.step) ~= "table" or not el.step.sticky then return el end
  if ns.db and ns.db.nav and ns.db.nav.arrowCurrent == false then return el end
  for pass = 1, 2 do
    for _, w in ipairs(rxp.activeWaypoints or {}) do
      if type(w) == "table" and w.arrow and w.wx and w.wy and type(w.step) == "table" and not w.step.sticky
         and (pass == 2) == (w.lowPrio and true or false) and not (w.text and w.completed) and isLive(w) then
        return w
      end
    end
  end
  return el
end

-- Restliche Wegpunkte desselben Schritts nach dem Pfeilziel, in Guide-Reihenfolge (RestedXP springt
-- nach Erreichen eines Zwischenpunkts zum nächsten). Rundgänge (loop) und „nächster aus mehreren“
-- (dynamic) sind keine Wege → leer.
function Adapter:GetArrowChain()
  local out = {}
  local el = arrowElement()
  local step = type(el) == "table" and el.step
  if type(step) ~= "table" or step.loop then return out end
  local after = false
  for _, w in ipairs(rxp.activeWaypoints or {}) do
    if type(w) == "table" and w.step == step then
      if w.dynamic then return {} end
      if w == el then
        after = true
      elseif after and w.arrow and w.wx and w.wy and not (w.skip or w.hidden or w.lowPrio) then
        out[#out + 1] = { wx = w.wx, wy = w.wy, instance = w.instance }
      end
    end
  end
  return out
end

-- Frühere Wegpunkte desselben Schritts vor dem Pfeilziel, in Guide-Reihenfolge (Spieltest „Reist zu den Sümpfen
-- des Elends“: der Punkt im Osten des Dämmerwalds gibt den Weg über den Pass vor, RestedXPs Pfeil zeigt schon aufs
-- Ziel). Auch erreichte und reine Wegmarken ohne Pfeil – ob einer noch vor einem liegt, entscheidet Route.Via.
-- Rundgänge und „nächster aus mehreren“ (dynamic) sind keine Wege → leer
-- Reise-Schritt: nur Wegpunkte und Zonenwechsel, keine Aufgabe (annehmen, abgeben, sammeln, töten …)
local TASK_TAGS = { accept = true, turnin = true, complete = true, collect = true, buy = true, mob = true, use = true,
  vendor = true, trainer = true, fly = true, hs = true, home = true }
local function isTravelStep(step)
  for _, e in ipairs(step.elements or {}) do
    if type(e) == "table" and TASK_TAGS[e.tag] then return false end
  end
  return true
end

-- Wegpunkte eines Schritts in Guide-Reihenfolge, bis vor stop (nil: alle); nil bei Rundgang oder dynamic
local function stepPoints(step, stop)
  if type(step) ~= "table" or step.loop then return nil end
  local out = {}
  for _, w in ipairs(rxp.activeWaypoints or {}) do
    if type(w) == "table" and w.step == step then
      if w.dynamic then return nil end
      if w == stop then return out end
      if w.wx and w.wy and not (w.skip or w.hidden) then
        out[#out + 1] = { wx = w.wx, wy = w.wy, instance = w.instance }
      end
    end
  end
  return not stop and out or nil
end

function Adapter:GetArrowVia()
  local out = {}
  local el = arrowElement()
  if type(el) ~= "table" then return out end
  -- RestedUIs Pfeil folgt dem aktuellen Schritt statt RestedXPs mitlaufendem Reise-Schritt (Spieltest Stormwind →
  -- Behüter Biggs: der Weg über den Pass gehört zu „Reist zu den Sümpfen des Elends“): dessen Punkte zuerst
  local raw = rxp.arrowFrame and rxp.arrowFrame.element
  if raw ~= el and type(raw) == "table" and type(raw.step) == "table" and raw.step ~= el.step and raw.step.sticky
     and isTravelStep(raw.step) then
    for _, p in ipairs(stepPoints(raw.step) or {}) do out[#out + 1] = p end
  end
  for _, p in ipairs(stepPoints(el.step, el) or {}) do out[#out + 1] = p end
  return out
end

-- /rui debug: Schritte des geladenen Guides, die RestedXP gerade ausblendet, mit ihren Merkmalen (Spieltest Tanaris:
-- 52 Schritte in der Sitzung, 48 nach /reload – Schritt 38 „Dunemaul Dues“ war danach verschwunden)
local STEP_FLAGS = { "dungeon", "dungeonskip", "maxlevel", "xprate", "season", "softcore", "hardcore", "group", "solo",
  "ssf", "ah", "fresh", "veteran", "profession", "professionskip", "questguide", "speedrunguide", "disabled" }
function Adapter:DebugGuideSteps()
  local lines = {}
  local cur = rxp and rxp.currentGuide
  if type(cur) ~= "table" then return { "guide none" } end
  local g = rxp.GetGuideTable and rxp.GetGuideTable(cur.group, cur.name)
  if type(g) == "table" and type(g.steps) ~= "table" and rxp.FetchGuide then g = rxp:FetchGuide(g) end
  local all = type(g) == "table" and type(g.steps) == "table" and g.steps or {}
  local parsed = 0
  for _, x in pairs(rxp.guides or {}) do if type(x) == "table" and type(x.steps) == "table" then parsed = parsed + 1 end end
  lines[1] = string.format("guide %s group=%s shown=%d parsed=%d step=%s stepId=%s guidesParsed=%d version=%s/%s",
    tostring(cur.name), tostring(cur.group), #(cur.steps or {}), #all,
    tostring(rxp.GetGuideProgress and rxp.GetGuideProgress()), tostring(RXPCData and RXPCData.currentStepId), parsed,
    tostring(cur.version), tostring(type(g) == "table" and g.version))
  for i, step in ipairs(all) do
    local ok, shown = pcall(rxp.IsStepShown, step, cur)
    if ok and not shown then
      local flags, texts = {}, {}
      for _, k in ipairs(STEP_FLAGS) do
        if step[k] ~= nil then flags[#flags + 1] = k .. "=" .. tostring(step[k]) end
      end
      for _, el in ipairs(step.elements or {}) do
        if type(el) == "table" and el.text and #texts < 3 then texts[#texts + 1] = tostring(el.tag) .. ":" .. el.text end
      end
      lines[#lines + 1] = string.format("  hidden %d id=%s %s | %s", i, tostring(step.stepId), table.concat(flags, " "),
        table.concat(texts, " / "))
    end
  end
  for grp, t in pairs(rxp.dungeonOverride or {}) do
    local parts = {}
    for tag, on in pairs(t) do parts[#parts + 1] = tostring(tag) .. "=" .. tostring(on) end
    table.sort(parts)
    lines[#lines + 1] = "  override " .. tostring(grp) .. " " .. table.concat(parts, ",")
  end
  local prof = rxp.settings and rxp.settings.profile
  if type(prof) == "table" and type(prof.dungeons) == "table" then
    local on = {}
    for tag, v in pairs(prof.dungeons) do if v then on[#on + 1] = tostring(tag) end end
    table.sort(on)
    lines[#lines + 1] = "  dungeons on: " .. table.concat(on, ",")
  end
  return lines
end

-- Jedes Laden eines Guides kurz mitschreiben (Spieltest Tanaris: nach /reload mal 76, mal 80 eingelesene Schritte,
-- nicht vorhersagbar) – so steht der Fall in der Datei, auch wenn gerade niemand /rui debug tippt
local LOAD_LOG_MAX = 20
function Adapter:LogGuideLoad()
  local cur = rxp and rxp.currentGuide
  if not (ns.gdb and type(cur) == "table" and not cur.empty) then return end
  local log = ns.gdb.guideLoads or {}
  ns.gdb.guideLoads = log
  local okP, step = pcall(rxp.GetGuideProgress)
  log[#log + 1] = string.format("%s %s steps=%d version=%s step=%s stepId=%s",
    date and date("%d.%m. %H:%M:%S") or "-", tostring(cur.name), #(cur.steps or {}), tostring(cur.version),
    tostring(okP and step or nil), tostring(RXPCData and RXPCData.currentStepId))
  while #log > LOAD_LOG_MAX do table.remove(log, 1) end
end

-- /rui debug: Pfeilziel (RestedXPs und unseres) und alle aktiven Wegpunkte desselben Schritts mit ihren Merkmalen
function Adapter:DebugArrowStep()
  local lines = {}
  local raw = rxp and rxp.arrowFrame and rxp.arrowFrame.element
  local el = arrowElement()
  local step = type(el) == "table" and el.step
  lines[1] = string.format("arrowstep step=%s loop=%s sticky=%s same=%s", tostring(type(step) == "table" and step.index),
    tostring(type(step) == "table" and step.loop), tostring(type(step) == "table" and step.sticky), tostring(raw == el))
  for _, s in ipairs({ step, type(raw) == "table" and raw.step or nil }) do
    if type(s) == "table" then
      local tags = {}
      for _, e in ipairs(s.elements or {}) do tags[#tags + 1] = tostring(type(e) == "table" and e.tag) end
      lines[#lines + 1] = string.format("  step%s sticky=%s tags=%s", tostring(s.index), tostring(s.sticky),
        table.concat(tags, ","))
    end
  end
  for i, w in ipairs(rxp and rxp.activeWaypoints or {}) do
    if type(w) == "table" and (w.step == step or (type(raw) == "table" and w.step == raw.step)) then
      lines[#lines + 1] = string.format(
        "  wp%d %s%s step=%s %s/%s/%s arrow=%s skip=%s hidden=%s low=%s done=%s r=%s dyn=%s pin=%s text=%s", i,
        w == el and "*" or "", w == raw and "R" or "", tostring(type(w.step) == "table" and w.step.index),
        tostring(w.wx), tostring(w.wy), tostring(w.instance), tostring(w.arrow), tostring(w.skip), tostring(w.hidden),
        tostring(w.lowPrio), tostring(w.completed), tostring(w.radius), tostring(w.dynamic), tostring(not w.hidePin),
        tostring(type(w.text) == "string" and w.text:sub(1, 40)))
    end
  end
  return lines
end

-- Zielzone des Schritts („.zone Ironforge“): das eigentliche Ziel, wenn das Wegziel nur der Weg dorthin
-- ist (Spieltest: Wegziel = Eingang der Tiefenbahn in Sturmwind, Ziel = Eisenschmiede)
local function goalMapOf(el)
  local step = el.step
  for _, e in ipairs(type(step) == "table" and step.elements or {}) do
    if type(e) == "table" and e.tag == "zone" and type(e.map) == "number" then return e.map end
  end
  return nil
end

function Adapter:GetArrowTarget()
  local el = arrowElement()
  if type(el) ~= "table" or not (el.wx and el.wy) or not isLive(el) then return nil end
  return {
    wx = el.wx, wy = el.wy, instance = el.instance, zone = el.zone,
    x = el.x and el.x / 100, y = el.y and el.y / 100,
    text = el.text, radius = el.radius, stepIndex = stepIndexOf(el), goalMap = goalMapOf(el),
  }
end

function Adapter:GetMapWaypoints()
  local out = {}
  local list = rxp and rxp.activeWaypoints
  if type(list) ~= "table" then return out end
  local target = arrowElement()
  -- Runde aus Wegen: Schritte mit Wegpunkten ohne Kartenpunkt (nur Linie) zählen wie `#loop`
  -- (Spieltest Sümpfe des Elends: Weg aus 6 Punkten, nur der Endpunkt hatte eine zweite „25“)
  local path = {}
  for _, el in ipairs(list) do
    if type(el) == "table" and el.wx and el.hidePin and type(el.step) == "table" then path[el.step] = true end
  end
  for _, el in ipairs(list) do
    if type(el) == "table" and el.wx and not el.hidden and not el.hidePin then
      out[#out + 1] = {
        wx = el.wx, wy = el.wy, instance = el.instance, zone = el.zone,
        x = el.x and el.x / 100, y = el.y and el.y / 100,
        isTarget = el == target, active = (type(el.step) == "table" and el.step.active) and true or false,
        text = el.text, stepIndex = stepIndexOf(el),
        loop = (type(el.step) == "table" and (el.step.loop or path[el.step])) and true or false,
      }
    end
  end
  return out
end

-- Pfadlinien aus `.line` (element.segments = {x1,y1,x2,y2,...} in 0–100) aktiver Schritte
function Adapter:GetPathLines()
  local out = {}
  local list = rxp and rxp.RXPFrame and rxp.RXPFrame.activeSteps
  if type(list) ~= "table" then return out end
  for _, step in ipairs(list) do
    for _, el in ipairs(step.elements or {}) do
      if type(el.segments) == "table" and el.zone and #el.segments >= 4 then
        local pts = {}
        for i = 1, #el.segments - 1, 2 do
          local x, y = el.segments[i], el.segments[i + 1]
          if type(x) == "number" and type(y) == "number" then
            pts[#pts + 1] = { x = math.abs(x) / 100, y = math.abs(y) / 100 }
          end
        end
        out[#out + 1] = { zone = el.zone, points = pts }
      end
    end
  end
  return out
end

-- RestedXPs Schalter „Ruhestein automatisch binden“ (Standard an, SettingsPanel.lua)
function Adapter:IsBindAutomationEnabled()
  local profile = rxp and rxp.settings and rxp.settings.profile
  return not (profile and profile.enableBindAutomation == false)
end

-- Flugziel „.fly Ort“ eines aktiven Schritts (RestedXP speichert den Ort in Großbuchstaben,
-- functions.lua fly-Parser) – für die Markierung auf der Flugkarte
function Adapter:GetFlyLocation()
  local list = rxp and rxp.RXPFrame and rxp.RXPFrame.activeSteps
  if type(list) ~= "table" then return nil end
  for _, step in ipairs(list) do
    for _, el in ipairs(step.elements or {}) do
      if el.tag == "fly" and type(el.location) == "string" and not (el.completed or el.skip) then
        -- dazu die Texte des Schritts: dort nennt der Guide den Ersatz, falls der Flugpunkt fehlt
        -- (Spieltest Feathermoon: „fliegt stattdessen nach Thalanaar“)
        local texts = {}
        for _, e in ipairs(step.elements) do
          if type(e) == "table" and e ~= el and type(e.text) == "string" then texts[#texts + 1] = e.text end
        end
        return el.location, table.concat(texts, "\n")
      end
    end
  end
  return nil
end

-- Im Flug: Ziel des Flug-Schritts, den RestedXP beim Abflug schon abgehakt hat (aktueller Schritt oder einer
-- der zwei davor, der neueste zählt). Rückfall für den Landeplatz, wenn weder RestedXPs Flugdaten noch der
-- eigene Haken ihn kennen (Spieltest: „Fliegt nach Westfall“ in Booty Bay, im Flug keine Linie)
function Adapter:GetRecentFlyLocation()
  local g = rxp and rxp.currentGuide
  local cur = self:GetCurrentIndex()
  if not (g and g.steps and cur) then return nil end
  for i = cur, math.max(1, cur - 2), -1 do
    local step = g.steps[i]
    for _, el in ipairs(step and step.elements or {}) do
      if type(el) == "table" and el.tag == "fly" and type(el.location) == "string" and not el.skip then
        return el.location
      end
    end
  end
  return nil
end

-- RestedXPs Flugpunkt-Namen je Knotennummer (Fraktion des Spielers)
function Adapter:GetFlightNames()
  local out = {}
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local fpdb = rxp and rxp.FPDB and rxp.FPDB[faction]
  if type(fpdb) ~= "table" then return out end
  for id, row in pairs(fpdb) do
    if type(row) == "table" and type(row.name) == "string" then out[id] = row.name end
  end
  return out
end

local FACTION_FLAG = { Alliance = 1, Horde = 2 }

-- Flugmeister aus RestedXPs Daten (zur Laufzeit gelesen, nicht kopiert).
-- taxiPos: { wx, wy, flag } in UnitPosition-Reihenfolge: wx = HBD-y, wy = HBD-x
-- (DB/forever/db.lua:1663ff, functions.lua:2767-2772).
function Adapter:GetFlightNodes()
  local out = {}
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local flag = FACTION_FLAG[faction]
  local fpdb = rxp and rxp.FPDB and rxp.FPDB[faction]
  local known = _G.RXPCData and _G.RXPCData.flightPaths or {}
  if not (flag and type(rxp.taxiPos) == "table") then return out end
  for instance, nodes in pairs(rxp.taxiPos) do
    for id, pos in pairs(nodes) do
      local f = pos.flag
      if (f == flag or f == 3) and pos.wx and pos.wy then
        -- Name wie auf der Flugkarte des Spiels (RestedXP merkt ihn je Charakter beim Lernen, z. B. „Dunkelhain,
        -- Dämmerwald“); englisch aus RestedXPs Tabelle für die Flug-Schritte des Guides und als Rückfall
        local en = fpdb and fpdb[id] and fpdb[id].name or nil
        local game = known[id]
        out[#out + 1] = {
          id = id, wx = pos.wy, wy = pos.wx, instance = instance,
          name = (type(game) == "string" and game ~= "") and game or en, enName = en,
          known = known[id] ~= nil,
        }
      end
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- Laufender/letzter Flug aus RestedXPs flightInfo (Timers.lua:122ff): beim Abflug (Kontrolle weg
-- binnen 1,5 s nach TakeTaxiNode) setzt RestedXP lastFlightDest/-Src; dest = zuletzt gewählter Knoten,
-- timer = Flugzeit in s, startFlight = GetTime() beim Abflug. Daraus baut RestedXP seine Flugleiste.
function Adapter:GetFlightInfo()
  local fi = rxp and rxp.flightInfo
  if type(fi) ~= "table" then return nil end
  local started = tonumber(fi.startFlight) or 0
  local dest = fi.lastFlightDest or fi.dest
  if started <= 0 or not dest then return nil end
  return { dest = dest, src = fi.lastFlightSrc or fi.currentFP, sec = tonumber(fi.timer), started = started }
end

function Adapter:GetFlightTime(fromId, toId)
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local fpdb = rxp and rxp.FPDB and rxp.FPDB[faction]
  local row = fpdb and fpdb[fromId]
  local t = row and row[toId]
  if type(t) ~= "number" then
    -- wie RestedXP (Timers.lua:222): Gegenrichtung als Schätzung
    local back = fpdb and fpdb[toId]
    t = back and back[fromId]
  end
  -- RestedXP kennt die Strecke nicht: selbst gemessene Dauer (ns.FlightTimes)
  if type(t) ~= "number" and ns.FlightTimes then t = ns.FlightTimes.Get(ns.gdb and ns.gdb.flights, faction, fromId, toId) end
  return type(t) == "number" and t or nil
end

function Adapter:FindUpcomingHearth(fromIndex, n)
  local g = rxp and rxp.currentGuide
  if not (g and g.steps) then return nil end
  for i = (fromIndex or 0) + 1, math.min(#g.steps, (fromIndex or 0) + n) do
    for _, el in ipairs(g.steps[i].elements or {}) do
      if el.tag == "hs" then return i end
    end
  end
  return nil
end

-- Optionen ---------------------------------------------------------------
-- RestedXPs AceConfig-Tabelle (SettingsPanel.lua:3674), erst nach RestedXPs Init vorhanden.
local RXP_APP = "RestedXP Guides"

local function registry()
  return LibStub and LibStub("AceConfigRegistry-3.0", true)
end

function Adapter:GetRXPOptions()
  local reg = registry()
  if not (reg and reg.GetOptionsTable) then return nil end
  local ok, opts = pcall(reg.GetOptionsTable, reg, RXP_APP, "dialog", "RestedUI-1.0")
  if ok and type(opts) == "table" then return RXP_APP, opts end
  return nil
end

function Adapter:NotifyRXPOptions()
  local reg = registry()
  if reg and reg.NotifyChange then pcall(reg.NotifyChange, reg, RXP_APP) end
end

local optionListeners, optionHooked = {}, false
function Adapter:OnRXPOptionsChanged(fn)
  optionListeners[#optionListeners + 1] = fn
  local reg = registry()
  if optionHooked or not (reg and reg.RegisterCallback) then return end
  optionHooked = true
  local target = {}
  function target:OnConfigTableChange(_, appName)
    if appName ~= RXP_APP then return end
    for _, f in ipairs(optionListeners) do pcall(f) end
  end
  reg.RegisterCallback(target, "ConfigTableChange", "OnConfigTableChange")
end

-- Quest-Check -----------------------------------------------------------
function Adapter:GetGuideKey()
  local g = rxp and rxp.currentGuide
  return g and g.key or nil
end

function Adapter:GetGuideQuestIds()
  local out = {}
  local g = rxp and rxp.currentGuide
  for _, step in ipairs(g and g.steps or {}) do
    for _, el in ipairs(step.elements or {}) do
      if el.questId then out[el.questId] = true end
    end
  end
  return out
end

-- Nachfolger eines Guides wie RestedXP (functions.lua:3911ff): #next „A;B“, je Name „Gruppe\Name“
-- oder Name in derselben Gruppe; der erste vorhandene zählt
function nextGuideOf(g)
  if not (g and type(g.next) == "string" and type(rxp.GetGuideTable) == "function") then return nil end
  for entry in g.next:gmatch("%s*([^;]+)%s*") do
    local group, name = g.group or "", entry
    local grp, rest = entry:match("^%s*(.-)\\%s*(.+)$")
    if grp then group, name = grp, rest end
    name = name:gsub("%s+$", "")
    if type(rxp.affix) == "function" then name = name:gsub("^(%d)-(%d%d?)", rxp.affix) end
    local ok, t = pcall(rxp.GetGuideTable, group, name)
    if ok and type(t) == "table" then return t end
  end
  return nil
end

-- Quests der nächsten n Guides (für Folgequests in späteren Guides); nur geparste Guides tragen bei
function Adapter:GetUpcomingGuideQuestIds(n)
  local out, seen = {}, {}
  local g = rxp and rxp.currentGuide
  for _ = 1, n or 3 do
    g = nextGuideOf(g)
    if not g or seen[g] then break end
    seen[g] = true
    for _, step in ipairs(type(g.steps) == "table" and g.steps or {}) do
      for _, el in ipairs(step.elements or {}) do
        if el.questId then out[el.questId] = true end
      end
    end
  end
  return out
end

-- Dauerhaft übersprungene Quests auf den geladenen Guide anwenden (wie RestedXPs Kästchen)
function Adapter:ApplyQuestSkips(set)
  local n = 0
  local g = rxp and rxp.currentGuide
  if not (g and g.steps and next(set or {})) then return 0 end
  for _, step in ipairs(g.steps) do
    for _, el in ipairs(step.elements or {}) do
      if el.questId and set[el.questId] and not el.skip then
        el.skip = true
        n = n + 1
      end
    end
  end
  if n > 0 then
    rxp.updateSteps = true
    if type(rxp.UpdateMap) == "function" then rxp.UpdateMap() end
  end
  return n
end

-- Freigeben: skip-Flags dieser Quests im geladenen Guide zurücknehmen
function Adapter:ClearQuestSkips(set)
  local g = rxp and rxp.currentGuide
  if not (g and g.steps) then return end
  for _, step in ipairs(g.steps) do
    for _, el in ipairs(step.elements or {}) do
      if el.questId and set[el.questId] then el.skip = nil end
    end
  end
  rxp.updateSteps = true
  if type(rxp.UpdateMap) == "function" then rxp.UpdateMap() end
end

-- Ohne Questie: alle Guides, die RestedXP schon in Schritte geparst hat (RestedXP parst
-- sie im Hintergrund nach dem Login, inkl. Fraktions-/Klassenfilter). Jeder Guide einmal.
-- Abgaben eines Guides { { id, text } } (Guide-Fortschritt im Menü, Spec 2026-12-23) aus RestedXPs eigener
-- Aufbereitung: ungeparste Guides über FetchGuide, Schritte nach RestedXPs Regeln (Klasse, Rasse, Saison, Dungeons,
-- include) über ProcessGuideTable – wie beim Laden, ohne zu laden. „Falls du sie hast“ (skipIfMissing) zählt nicht.
local TURNIN = { turnin = true, turninmultiple = true }
function Adapter:GetGuideTurnins(group, name)
  local g = rxp and rxp.GetGuideTable and rxp.GetGuideTable(group, name)
  if type(g) ~= "table" then return nil end
  if type(g.steps) ~= "table" and rxp.FetchGuide then g = rxp:FetchGuide(g) end
  if type(g) ~= "table" or type(g.steps) ~= "table" then return nil end
  local p = rxp.ProcessGuideTable and rxp.ProcessGuideTable(g) or g
  local out, seen = {}, {}
  for _, step in ipairs(type(p) == "table" and p.steps or {}) do
    for _, el in ipairs(type(step) == "table" and step.elements or {}) do
      if type(el) == "table" and TURNIN[el.tag] and not el.skipIfMissing then
        for _, raw in ipairs(el.ids or { el.questId }) do
          local id = tonumber(rxp.GetQuestId and rxp.GetQuestId(raw, g) or raw)
          if id and not seen[id] then
            seen[id] = true
            out[#out + 1] = { id = id, text = el.text }
          end
        end
      end
    end
  end
  return out
end

function Adapter:GetParsedGuides()
  local out, seen = {}, {}
  for _, guide in pairs(rxp and rxp.guides or {}) do
    if type(guide) == "table" and not seen[guide] and type(guide.steps) == "table" and guide.steps[1] then
      seen[guide] = true
      out[#out + 1] = guide
    end
  end
  return out
end

-- RestedXPs Pfeil/Pins unsichtbar halten, ohne Einstellungen zu ändern
-- (disableArrow hätte Nebenwirkungen bei Rundwegen, map.lua:1231-1249).
local rxpNavHidden = false
local navHooked = false

local function removeRXPPins()
  local pins = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
  if pins then
    pins:RemoveAllWorldMapIcons(rxp)
    pins:RemoveAllMinimapIcons(rxp)
  end
  local wm = _G.WorldMapFrame
  local canvas = wm and wm.GetCanvas and wm:GetCanvas()
  if canvas and canvas.GetChildren then
    local children = { canvas:GetChildren() }
    -- Alpha statt Hide: RestedXPs DisplayLines ruft bei jedem Kartenwechsel SetShown
    -- (map.lua:1189-1203), das ändert die Alpha nicht.
    for i = 1, #children do
      local c = children[i]
      if c.lineData then
        c:SetAlpha(0)
        if c.EnableMouse then pcall(c.EnableMouse, c, false) end
      end
    end
  end
end

function Adapter:SetRXPNavigationVisible(visible)
  if not rxp then return end
  rxpNavHidden = not visible
  local af = rxp.arrowFrame
  if not navHooked then
    navHooked = true
    if type(af) == "table" and af.SetAlpha then
      hooksecurefunc(af, "SetAlpha", function(self, a)
        if rxpNavHidden and a and a > 0 then self:SetAlpha(0) end
      end)
    end
    if type(rxp.UpdateMap) == "function" then
      hooksecurefunc(rxp, "UpdateMap", function() if rxpNavHidden then removeRXPPins() end end)
    end
  end
  if type(af) == "table" and af.SetAlpha then
    af:SetAlpha(visible and 1 or 0)
    if af.EnableMouse then pcall(af.EnableMouse, af, visible and true or false) end
  end
  if visible then
    local wm = _G.WorldMapFrame
    local canvas = wm and wm.GetCanvas and wm:GetCanvas()
    if canvas and canvas.GetChildren then
      local children = { canvas:GetChildren() }
      for i = 1, #children do
        local c = children[i]
        if c.lineData then
          c:SetAlpha(1)
          if c.EnableMouse then pcall(c.EnableMouse, c, true) end
        end
      end
    end
    if type(rxp.UpdateMap) == "function" then rxp.UpdateMap(true) end
  else
    removeRXPPins()
  end
end

-- Nur für /rui debug
function Adapter:GetDebugInfo()
  local f = rxp and rxp.RXPFrame
  if not f then return { present = false } end
  local bottom = f.BottomFrame
  return {
    v2Frames = #v2Frames(),
    alphaResets = alphaResets,
    lastReset = lastReset,
    bottomVisible = bottom and bottom.IsVisible and bottom:IsVisible() or nil,
    bottomEffAlpha = bottom and bottom.GetEffectiveAlpha and bottom:GetEffectiveAlpha() or nil,
    present = true,
    shown = f.IsShown and f:IsShown() or nil,
    alpha = f.GetAlpha and f:GetAlpha() or nil,
    effectiveAlpha = f.GetEffectiveAlpha and f:GetEffectiveAlpha() or nil,
    hiddenByUs = rxpHidden,
    hiddenByUser = self:IsRXPHiddenByUser(),
  }
end

function Adapter:SetRXPPartyHidden(hidden)
  if not rxp then return end
  partyHidden = hidden and true or false
  hookV2()
  local f = partyFrame()
  if partyHidden then
    hideParty()
  elseif f then
    f:SetAlpha(1)
    applyVisible(f)
  end
end

-- Gruppe: RestedXPs Nachrichten mitlesen (Prefix „RXPGComms“), ohne selbst etwas zu senden.
-- cb("announce", name, { guide }) bei ANNOUNCE/REPLY, cb("steps", sender, steps) bei STEP.
-- AceComm ruft OnCommReceived beim Eintreffen über den Namen auf: ein Nach-Haken genügt.
local partyHooked = false
-- für /rui debug: was von den anderen ankommt (Nutzer seirodomo, Multibox: zweiter Charakter „ohne RestedXP“)
local partyStats = { msgs = 0, announce = 0, steps = 0, other = 0 }
function Adapter:HookParty(cb)
  local comms = rxp and rxp.comms
  if partyHooked or type(comms) ~= "table" or type(comms.OnCommReceived) ~= "function"
    or type(comms.Deserialize) ~= "function" then
    return partyHooked
  end
  partyHooked = true
  hooksecurefunc(comms, "OnCommReceived", function(c, prefix, data, _, sender)
    if prefix ~= c._commPrefix then return end
    partyStats.msgs = partyStats.msgs + 1
    local ok, status, obj = pcall(c.Deserialize, c, data)
    if not (ok and status and type(obj) == "table") then return end
    partyStats.last = string.format("%s %s @%s", tostring(sender), tostring(obj.command),
      GetTime and string.format("%.0f", GetTime()) or "?")
    if (obj.command == "ANNOUNCE" or obj.command == "REPLY") and type(obj.player) == "table" then
      partyStats.announce = partyStats.announce + 1
      local guide = type(obj.guide) == "table" and type(obj.guide.name) == "string" and obj.guide.name or nil
      pcall(cb, "announce", obj.player.name or sender, { guide = guide })
    elseif obj.command == "STEP" and type(obj.encodedPayload) == "string" and type(rxp.v2) == "table"
      and type(rxp.v2.DecodePlayerActiveSteps) == "function" then
      partyStats.steps = partyStats.steps + 1
      local okS, steps = pcall(rxp.v2.DecodePlayerActiveSteps, rxp.v2, obj.encodedPayload)
      if okS and type(steps) == "table" then pcall(cb, "steps", sender, steps) end
    else
      partyStats.other = partyStats.other + 1
    end
  end)
  return true
end

-- /rui debug: Nachrichten, die RestedUI mitbekommt, und was RestedXP zu jedem Mitglied gespeichert hat
function Adapter:DebugParty()
  local profile = rxp and type(rxp.settings) == "table" and type(rxp.settings.profile) == "table" and rxp.settings.profile
  local lines = { string.format("party hooked=%s msgs=%d announce=%d steps=%d other=%d last=%s share=%s release=%s",
    tostring(partyHooked), partyStats.msgs, partyStats.announce, partyStats.steps, partyStats.other,
    tostring(partyStats.last), tostring(profile and profile.shareActiveSteps), tostring(rxp and rxp.release)) }
  local now = GetTime and GetTime() or 0
  local players = rxp and type(rxp.comms) == "table" and rxp.comms.players
  for name, p in pairs(type(players) == "table" and players or {}) do
    if type(p) == "table" then
      lines[#lines + 1] = string.format("  rxpPlayer %s isRxp=%s lvl=%s seen=%s", tostring(name), tostring(p.isRxp),
        tostring(p.level), p.lastSeen and string.format("%.0fs", now - p.lastSeen) or "nil")
    end
  end
  local state = rxp and type(rxp.v2) == "table" and type(rxp.v2.state) == "table" and rxp.v2.state.player
  for name, d in pairs(type(state) == "table" and state or {}) do
    if type(d) == "table" then
      local pending = type(d.pendingActivePartySteps) == "table" and #d.pendingActivePartySteps or "nil"
      lines[#lines + 1] = string.format("  rxpState %s pending=%s frame=%s", tostring(name), tostring(pending),
        tostring(d.childContainer ~= nil))
    end
  end
  return lines
end

-- Was RestedXP über ein Mitglied weiß: { isRxp, xp (Prozent), level, class }
function Adapter:GetPartyPlayer(name)
  local players = rxp and type(rxp.comms) == "table" and rxp.comms.players
  local p = type(players) == "table" and players[name]
  if type(p) ~= "table" then return nil end
  return { isRxp = p.isRxp and true or false, xp = tonumber(p.xpPercentage), level = tonumber(p.level), class = p.class }
end

-- Schon empfangene aktive Schritte eines Mitglieds (RestedXP hebt sie auf, z. B. über /reload hinweg)
function Adapter:GetPartySteps(name)
  local state = rxp and type(rxp.v2) == "table" and rxp.v2.state
  local p = type(state) == "table" and type(state.player) == "table" and state.player[name]
  local steps = type(p) == "table" and p.pendingActivePartySteps
  return type(steps) == "table" and steps or nil
end

-- RestedXPs Begrüßungsfenster („Welcome, select a guide“) öffnet sich bei jedem neuen Charakter
-- (Spieltest). Ersetzt RestedUI das Fenster, wählt man den Guide bei uns – nur das automatische
-- Öffnen beim Einloggen fällt weg, von Hand (RestedXP-Menü) geht es weiter.
local welcomeHooked = false
local function hookWelcome()
  local cfg = rxp and type(rxp.ui) == "table" and type(rxp.ui.v2) == "table" and rxp.ui.v2.configurator
  if welcomeHooked or type(cfg) ~= "table" or type(cfg.Open) ~= "function" then return end
  welcomeHooked = true
  local open = cfg.Open
  cfg.Open = function(self, login, ...)
    if login and rxpHidden then return end
    return open(self, login, ...)
  end
end

-- RestedXPs Flugbalken (LibCandyBar hängt ihn an UIParent, er stand neben dem unsichtbaren Fenster –
-- Spieltest 08.12.): unsichtbar, solange RestedUI RestedXP ersetzt und seine eigene Flugleiste zeigt.
-- Erkannt wie RestedXP selbst ihn startet (PLAYER_CONTROL_LOST kurz nach dem Abflug, Name des Ziels).
-- Andere RestedXP-Timer (z. B. Wartezeiten im Guide) bleiben sichtbar.
local timersHooked = false
local function isFlightStart(label)
  local fi = rxp.flightInfo
  local paths = type(_G.RXPCData) == "table" and _G.RXPCData.flightPaths
  if not (type(fi) == "table" and fi.startFlight and fi.dest and type(paths) == "table" and GetTime) then
    return false
  end
  return GetTime() - fi.startFlight < 1.5 and label == paths[fi.dest]
end

local function hookTimers()
  if timersHooked or type(rxp.StartTimer) ~= "function" then return end
  timersHooked = true
  local start = rxp.StartTimer
  rxp.StartTimer = function(duration, label, ...)
    local bar = start(duration, label, ...)
    local ownBar = not (ns.db and ns.db.window and ns.db.window.flightBar == false)
    if rxpHidden and ownBar and type(bar) == "table" and bar.SetAlpha and isFlightStart(label) then
      bar:SetAlpha(0) -- LibCandyBar setzt die Deckkraft beim nächsten New wieder auf 1
    end
    return bar
  end
end

function Adapter:SetRXPWindowVisible(visible)
  if not (rxp and rxp.RXPFrame) then return end
  rxpHidden = not visible
  hookWelcome()
  hookTimers()
  hookAlpha(rxp.RXPFrame)
  hookV2()
  if visible then
    rxp.RXPFrame:SetAlpha(1)
    applyVisible(rxp.RXPFrame)
    for _, f in ipairs(v2Frames()) do
      f:SetAlpha(1)
      applyVisible(f)
    end
  else
    reapply()
  end
end

ns.On(ns.E.STEP_CHANGED, reapply)
ns.On(ns.E.TASKS_UPDATED, reapplyCurrent)
ns.On(ns.E.GUIDE_CHANGED, reapply)
ns.On(ns.E.GUIDE_CHANGED, function() pcall(Adapter.LogGuideLoad, Adapter) end)
-- neu geladener Guide: Bank-Schritte dürfen wieder einmal übersprungen werden (Spieltest: fertigen Guide neu
-- geöffnet, der leere Bank-Schritt blieb stehen, weil er vorher schon einmal übersprungen war)
ns.On(ns.E.GUIDE_CHANGED, function() Adapter:ResetBankSkips() end)
-- neuer Schritt: kurz warten (RestedXP hakt die Bank-Zeile selbst erst ab), dann prüfen
ns.On(ns.E.STEP_CHANGED, function()
  if C_Timer then C_Timer.After(1, function() pcall(Adapter.CheckBankStep, Adapter) end) end
end)
