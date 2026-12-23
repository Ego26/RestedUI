-- Aufräumen (Nutzerwunsch: „man weiß gar nicht mehr, welches Item zu welcher Quest gehört“): Quest-Gegenstände,
-- die nichts mehr brauchen. Lieber einen zu wenig als einen zu viel – gelöscht ist gelöscht.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/Cleanup.lua", ns)
  return ns.Cleanup
end

local function item(id, name, extra)
  local t = { id = id, name = name, classID = 12, bag = 0, slot = id % 10 }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local function ctx(extra)
  local c = { logText = "", guideItems = {}, questOf = {}, isDone = function() return false end }
  for k, v in pairs(extra or {}) do c[k] = v end
  return c
end

local function ids(list)
  local t = {}
  for i, it in ipairs(list) do t[i] = it.id end
  return table.concat(t, ",")
end

return {
  ["Übrig: nur, wenn RestedXP ihn einer abgegebenen Quest zuordnet"] = function()
    local CL = load()
    local done = function(q) return q == 77 end
    local out = CL.Leftovers({ item(1, "Altes Ei") }, ctx({ questOf = { [1] = 77 }, isDone = done }))
    T.eq(ids(out), "1")
    T.eq(out[1].quest, 77, "Quest, zu der er gehört")
  end,

  -- Spieltest: Schlaghammer von Zul'Farrak (Dungeon), Fass mit Portwein (Quest fertig, nicht abgegeben),
  -- Eisenfellleber (spätere Quest), Grüne Hügel des Schlingendorntals (Sammelquest) standen zum Löschen da
  ["Behalten: Gegenstand ohne bekannte Quest (Dungeon, spätere Quest, Sammelseiten)"] = function()
    local CL = load()
    local all = function() return true end
    T.eq(ids(CL.Leftovers({ item(1, "Schlaghammer von Zul'Farrak"), item(2, "Eisenfellleber"),
      item(3, "Die Grünen Hügel des Schlingendorntals") }, ctx({ isDone = all }))), "", "unbekannt heißt nicht unnötig")
    T.eq(ids(CL.Leftovers({ item(4, "Fass mit Portwein") }, ctx({ questOf = { [4] = 88 } }))), "",
      "Quest fertig, aber noch nicht abgegeben")
  end,

  ["Behalten: kein Quest-Gegenstand, Name unbekannt, startet offene Quest"] = function()
    local CL = load()
    T.eq(ids(CL.Leftovers({ item(1, "Leinenstoff", { classID = 7 }) }, ctx())), "", "Handwerkswaren")
    T.eq(ids(CL.Leftovers({ item(2, nil) }, ctx())), "", "Name noch nicht geladen")
    T.eq(ids(CL.Leftovers({ item(3, "Zerrissene Karte", { starter = 55 }) }, ctx())), "", "startet Quest 55")
    T.eq(ids(CL.Leftovers({ item(4, "Zerrissene Karte", { starter = 55 }) },
      ctx({ isDone = function(q) return q == 55 end }))), "4", "Quest 55 schon erledigt")
  end,

  ["Behalten: Quest im Log nennt ihn (Ziel oder Text), Guide erwähnt ihn, RestedXP ordnet ihn offener Quest zu"] = function()
    local CL = load()
    local c = ctx({ logText = "muskelmagen eines roc: 2/3\nbringt fools starkbier-bericht zu ..." })
    T.eq(ids(CL.Leftovers({ item(1, "Muskelmagen eines Roc"), item(2, "Fools Starkbier-Bericht") }, c)), "", "im Log")
    T.eq(ids(CL.Leftovers({ item(3, "Ei") }, ctx({ guideItems = { [3] = true } }))), "", "kommt im Guide noch vor")
    T.eq(ids(CL.Leftovers({ item(4, "Zahn") }, ctx({ questOf = { [4] = 77 } }))), "", "Quest 77 offen")
    T.eq(ids(CL.Leftovers({ item(5, "Zahn") }, ctx({ questOf = { [5] = 77 }, isDone = function() return true end }))), "5")
  end,

  ["Gleicher Gegenstand auf mehreren Plätzen: eine Zeile mit Anzahl"] = function()
    local CL = load()
    local out = CL.Leftovers({ item(1, "Ei", { count = 2 }), item(1, "Ei", { count = 3, slot = 9 }) },
      ctx({ questOf = { [1] = 77 }, isDone = function() return true end }))
    T.eq(#out, 1); T.eq(out[1].count, 5); T.eq(#out[1].places, 2)
  end,

  ["Löschen nur, wo der Gegenstand noch liegt"] = function()
    local CL = load()
    local bags = { ["0:1"] = 9, ["0:2"] = 4, ["1:3"] = 9 }
    local picked, deleted = {}, 0
    local api = {
      itemAt = function(bag, slot) return bags[bag .. ":" .. slot] end,
      pickup = function(bag, slot) picked[#picked + 1] = bag .. ":" .. slot end,
      delete = function() deleted = deleted + 1 end,
    }
    local n = CL.DeleteSafe({ id = 9, places = { { bag = 0, slot = 1 }, { bag = 0, slot = 2 }, { bag = 1, slot = 3 } } }, api)
    T.eq(n, 2); T.eq(deleted, 2); T.eq(table.concat(picked, ","), "0:1,1:3", "0:2 liegt inzwischen etwas anderes")
  end,

  ["Zusammenfassung: Gegenstände, aufzugebende und abzugebende Quests"] = function()
    local CL = load()
    local L = { CLEANUP = "Aufräumen", CLEANUP_ITEMS = "%d Gegenstände", CLEANUP_ITEM = "1 Gegenstand",
      CLEANUP_ABANDON_N = "%d aufgeben", CLEANUP_TURNIN_N = "%d abgeben" }
    T.eq(CL.Summary(3, 2, 1, L), "Aufräumen · 3 Gegenstände, 2 aufgeben, 1 abgeben")
    T.eq(CL.Summary(1, 0, 0, L), "Aufräumen · 1 Gegenstand")
    T.eq(CL.Summary(0, 0, 0, L), nil)
    -- Plakette in der Leiste: nur die Anzahl
    T.eq(CL.Count(0, 0, 4, L), "4 abgeben")
    T.eq(CL.Count(0, 1, 0, L), "1 aufgeben")
    T.eq(CL.Count(0, 0, 0, L), nil)
  end,

  -- Nutzerwunsch: Aufräumen erst am Guide-Ende, für alles, was diesen Guide betrifft
  ["Quests eines Guides: Annahme, Ziel, Abgabe, auch mehrere Nummern"] = function()
    local CL = load()
    local set = CL.GuideQuests({
      { elements = { { tag = "accept", questId = 1 }, { tag = "goto" } } },
      { elements = { { tag = "complete", questId = 2, obj = 1 } } },
      { elements = { { tag = "turnin", ids = { 3, 4 } }, { tag = "collect", id = 900, questId = 5 } } },
    })
    local ids = {}
    for id in pairs(set) do ids[#ids + 1] = id end
    table.sort(ids)
    T.eq(table.concat(ids, ","), "1,2,3,4", "Sammeln zählt nicht als Quest des Guides")
  end,

  ["Am Guide-Ende: aufgeben, was keiner mehr braucht; abgeben, was fertig ist und keiner abgibt"] = function()
    local CL = load()
    local mine = { [10] = true, [11] = true, [12] = true, [13] = true, [14] = true, [15] = true }
    local later = { refs = { [11] = true, [13] = true }, turnins = { [13] = true } }
    local log = { [10] = true, [11] = true, [12] = true, [13] = true, [15] = true }
    local plan = CL.QuestPlan(mine, later, {
      inLog = function(id) return log[id] == true end,
      isReady = function(id) return id == 12 or id == 13 end,
      isDone = function(id) return id == 14 end,
    })
    T.eq(table.concat(plan.abandon, ","), "10,15", "10/15: im Log, nicht fertig, kein kommender Guide")
    T.eq(table.concat(plan.turnin, ","), "12", "12 fertig, keiner gibt ab; 13 gibt ein kommender Guide ab")
  end,

  ["Gegenstände nur für Quests dieses Guides"] = function()
    local CL = load()
    local entries = { { id = 1, quest = 10 }, { id = 2, quest = 99 }, { id = 3 } }
    local out = CL.ForGuide(entries, { [10] = true })
    T.eq(#out, 1); T.eq(out[1].id, 1)
  end,
}
