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
        e = { id = id, name = name, count = 0, places = {} }
        byId[id] = e
        out[#out + 1] = e
      end
      e.count = e.count + (tonumber(it.count) or 1)
      e.places[#e.places + 1] = { bag = it.bag, slot = it.slot }
    end
  end
  return out
end

-- „3 Gegenstände, 2 Quests“ (Plakette in der Leiste), nil wenn nichts da ist
function CL.Count(nItems, nQuests, L)
  local parts = {}
  if (nItems or 0) > 0 then parts[#parts + 1] = nItems == 1 and L.CLEANUP_ITEM or L.CLEANUP_ITEMS:format(nItems) end
  if (nQuests or 0) > 0 then parts[#parts + 1] = nQuests == 1 and L.CLEANUP_QUEST or L.CLEANUP_QUESTS:format(nQuests) end
  if #parts == 0 then return nil end
  return table.concat(parts, ", ")
end

-- „Aufräumen · 3 Gegenstände, 2 Quests“, nil wenn nichts da ist
function CL.Summary(nItems, nQuests, L)
  local count = CL.Count(nItems, nQuests, L)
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
