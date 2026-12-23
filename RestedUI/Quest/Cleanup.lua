local ADDON, ns = ...

-- Aufräumen (Nutzerwunsch: „man weiß gar nicht mehr, welches Item zu welcher Quest gehört, ob man das überhaupt
-- noch braucht“). Weder RestedXP noch Zygor zeigen übrige Quest-Gegenstände; RestedXP räumt nur Quests auf, die
-- nicht mehr zur Route gehören (dessen Fenster öffnet der Knopf in der Liste). Lieber einen zu wenig als einen zu
-- viel: gelöscht ist gelöscht.
local CL = {}
ns.Cleanup = CL

local QUEST_CLASS = 12 -- Enum.ItemClass.Questitem

local function plainFind(hay, needle)
  return needle ~= "" and hay:find(needle, 1, true) ~= nil
end

-- items = { { id, name, classID, bag, slot, count?, starter? } } (starter = Quest, die der Gegenstand startet)
-- ctx = { logText = Ziele und Texte aller Quests im Log (klein geschrieben), guideItems = { [id] = true } (kommt im
--   Guide noch vor), questOf = { [id] = questId } (RestedXPs Zuordnung), isDone(questId) }
-- → { { id, name, count, places = { { bag, slot } } } }, ein Eintrag je Gegenstand, in der Reihenfolge der Taschen
function CL.Leftovers(items, ctx)
  local out, byId = {}, {}
  local logText = (ctx.logText or ""):lower()
  for _, it in ipairs(items or {}) do
    local id, name = tonumber(it.id), it.name
    local keep = not id or type(name) ~= "string" or name == "" or it.classID ~= QUEST_CLASS
    if not keep and it.starter and not ctx.isDone(it.starter) then keep = true end
    if not keep and plainFind(logText, name:lower()) then keep = true end
    if not keep and ctx.guideItems and ctx.guideItems[id] then keep = true end
    -- nur, was nachweislich fertig ist: die Quest, die er startet oder zu der RestedXP ihn zählt, ist abgegeben.
    -- Ohne bekannte Quest bleibt er (Spieltest: Dungeon-Schlüssel, Teile für spätere Quests, Sammelseiten).
    if not keep then
      local q = ctx.questOf and ctx.questOf[id]
      local known = (q and ctx.isDone(q)) or (it.starter and ctx.isDone(it.starter))
      if (q and not ctx.isDone(q)) or not known then keep = true end
    end
    if not keep then
      local e = byId[id]
      if not e then
        local q = ctx.questOf and ctx.questOf[id]
        e = { id = id, name = name, count = 0, places = {}, quest = tonumber(q) or tonumber(it.starter) }
        byId[id] = e
        out[#out + 1] = e
      end
      e.count = e.count + (tonumber(it.count) or 1)
      e.places[#e.places + 1] = { bag = it.bag, slot = it.slot }
    end
  end
  return out
end

-- Nur Gegenstände für Quests dieses Guides (guideQuests = { [questId] = true })
function CL.ForGuide(entries, guideQuests)
  local out = {}
  for _, e in ipairs(entries or {}) do
    if e.quest and guideQuests and guideQuests[e.quest] then out[#out + 1] = e end
  end
  return out
end

local QUEST_TAGS = { accept = true, complete = true, turnin = true, turninmultiple = true }

-- Quests, die ein Guide annimmt, erfüllt oder abgibt → { [questId] = true }
function CL.GuideQuests(steps)
  local set = {}
  for _, step in ipairs(steps or {}) do
    for _, el in ipairs(type(step) == "table" and step.elements or {}) do
      if type(el) == "table" and QUEST_TAGS[el.tag] then
        local list = type(el.ids) == "table" and el.ids or { el.questId }
        for _, raw in ipairs(list) do
          local id = tonumber(raw)
          if id then set[id] = true end
        end
      end
    end
  end
  return set
end

-- Quests dieses Guides am Guide-Ende (Nutzerwunsch). later = { refs, turnins } aus den nächsten Guides;
-- st = { inLog, isReady, isDone } → { abandon = { … }, turnin = { … } }, aufsteigend.
-- aufgeben: im Log, nicht fertig, kein kommender Guide macht weiter. abgeben: fertig, kein kommender Guide gibt
-- sie ab. Was ein kommender Guide noch braucht, bleibt (RestedXPs Plan).
function CL.QuestPlan(guideQuests, later, st)
  local abandon, turnin = {}, {}
  local refs = later and later.refs or {}
  local turnins = later and later.turnins or {}
  for id in pairs(guideQuests or {}) do
    if st.inLog(id) and not st.isDone(id) then
      if st.isReady(id) then
        if not turnins[id] then turnin[#turnin + 1] = id end
      elseif not refs[id] then
        abandon[#abandon + 1] = id
      end
    end
  end
  table.sort(abandon)
  table.sort(turnin)
  return { abandon = abandon, turnin = turnin }
end

-- „3 Gegenstände, 2 aufgeben, 1 abgeben“ (Plakette in der Leiste), nil wenn nichts da ist
function CL.Count(nItems, nAbandon, nTurnin, L)
  local parts = {}
  if (nItems or 0) > 0 then parts[#parts + 1] = nItems == 1 and L.CLEANUP_ITEM or L.CLEANUP_ITEMS:format(nItems) end
  if (nAbandon or 0) > 0 then parts[#parts + 1] = L.CLEANUP_ABANDON_N:format(nAbandon) end
  if (nTurnin or 0) > 0 then parts[#parts + 1] = L.CLEANUP_TURNIN_N:format(nTurnin) end
  if #parts == 0 then return nil end
  return table.concat(parts, ", ")
end

-- „Aufräumen · 3 Gegenstände, 2 aufgeben, 1 abgeben“, nil wenn nichts da ist
function CL.Summary(nItems, nAbandon, nTurnin, L)
  local count = CL.Count(nItems, nAbandon, nTurnin, L)
  return count and (L.CLEANUP .. " · " .. count) or nil
end

-- Gegenstand löschen, aber nur auf Plätzen, wo er noch liegt (Taschen können sich seit der Liste geändert haben).
-- api = { itemAt(bag, slot) → id, pickup(bag, slot), delete() } → Anzahl gelöschter Stapel
function CL.DeleteSafe(entry, api)
  local n = 0
  for _, p in ipairs(entry and entry.places or {}) do
    if api.itemAt(p.bag, p.slot) == entry.id then
      api.pickup(p.bag, p.slot)
      api.delete()
      n = n + 1
    end
  end
  return n
end
