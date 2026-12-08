local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/QuestCheck.lua", ns)
  return ns.QuestCheck
end

-- Spielzustand: im Log / abgeschlossen als Mengen
local function state(inLog, done)
  inLog, done = inLog or {}, done or {}
  return { inLog = function(id) return inLog[id] == true end, completed = function(id) return done[id] == true end }
end

-- Questdaten: 1301 James Hyal (braucht 1300), 1300 braucht Gruppe {1298, 1299}, 1302 Folgequest von 1301
local QUESTS = {
  [1302] = { id = 1302, preSingle = { 1301 }, preGroup = {}, xp = 3000 },
  [1301] = { id = 1301, preSingle = { 1300 }, preGroup = {}, xp = 2450 },
  [1300] = { id = 1300, preSingle = {}, preGroup = { 1298, 1299 }, xp = 1000 },
  [1299] = { id = 1299, preSingle = {}, preGroup = {}, xp = 500 },
  [1298] = { id = 1298, preSingle = {}, preGroup = {}, xp = 500 },
  [10] = { id = 10, preSingle = { 11, 12 }, preGroup = {} },
  [11] = { id = 11, preSingle = {}, preGroup = {} },
  [12] = { id = 12, preSingle = {}, preGroup = {} },
  [20] = { id = 20, preSingle = { 21 }, preGroup = {} },
  [21] = { id = 21, preSingle = { 20 }, preGroup = {} }, -- Zyklus
  -- Riverglades II: Step One: Rock braucht Might Makes Right und Unworthy Champion abgegeben
  [95183] = { id = 95183, preSingle = {}, preGroup = { 95424, 95425 } },
  [95424] = { id = 95424, preSingle = {}, preGroup = {} },
  [95425] = { id = 95425, preSingle = {}, preGroup = {} },
}
local function getQuest(id) return QUESTS[id] end

local function task(kind, questId, extra)
  local t = { kind = kind, questId = questId, completed = false, skipped = false, optional = false }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local function ids(list) return table.concat(list, ",") end

return {
  ["Abgabe ohne Quest im Log: fehlend mit Kette"] = function()
    local m = load().FindMissing({ tasks = { task("turnin", 1301) } }, state({}, { 1300 == 1300 and nil }), getQuest)
    T.eq(#m, 1)
    T.eq(m[1].questId, 1301); T.eq(m[1].kind, "turnin")
    T.eq(ids(m[1].chain), "1298,1299,1300,1301")
  end,

  ["Quest im Log oder abgeschlossen: nicht fehlend"] = function()
    local QC = load()
    T.eq(#QC.FindMissing({ tasks = { task("turnin", 1301) } }, state({ [1301] = true }), getQuest), 0)
    T.eq(#QC.FindMissing({ tasks = { task("complete", 1301) } }, state({}, { [1301] = true }), getQuest), 0)
  end,

  ["optional (skipIfMissing), erledigt oder übersprungen: ignoriert"] = function()
    local QC = load()
    local s = state()
    T.eq(#QC.FindMissing({ tasks = { task("turnin", 1301, { optional = true }) } }, s, getQuest), 0)
    T.eq(#QC.FindMissing({ tasks = { task("turnin", 1301, { completed = true }) } }, s, getQuest), 0)
    T.eq(#QC.FindMissing({ tasks = { task("turnin", 1301, { skipped = true }) } }, s, getQuest), 0)
  end,

  ["Annahme mit fehlender Vorquest"] = function()
    local m = load().FindMissing({ tasks = { task("accept", 1302) } }, state({}, { [1298] = true, [1299] = true, [1300] = true }), getQuest)
    T.eq(#m, 1)
    T.eq(m[1].kind, "prereq"); T.eq(m[1].forQuest, 1302); T.eq(m[1].questId, 1301)
    T.eq(ids(m[1].chain), "1301")
  end,

  ["Annahme mit abgegebener Vorquest: nichts fehlt"] = function()
    T.eq(#load().FindMissing({ tasks = { task("accept", 1302) } }, state({}, { [1301] = true }), getQuest), 0)
  end,

  -- CurseForge (Riverglades II): der Guide nimmt „Step One: Rock“ direkt nach den beiden Vorquests an –
  -- im Spiel gibt es sie erst nach deren Abgabe. Vorquest im Questlog heißt: erst abgeben, nicht „erfüllt“.
  ["Annahme, Vorquests nur im Questlog: noch nicht verfügbar, erst abgeben"] = function()
    local accept = task("accept", 95183)
    local m = load().FindMissing({ tasks = { accept } }, state({ [95424] = true, [95425] = true }), getQuest)
    T.eq(#m, 1)
    T.eq(m[1].kind, "wait"); T.eq(m[1].questId, 95183); T.eq(m[1].forQuest, 95183)
    T.eq(ids(m[1].waitFor), "95424,95425"); T.eq(#m[1].chain, 0)
    T.truthy(m[1].task == accept, "Annahme zum Abhaken")
    -- eine abgegeben, eine noch im Log: nur die offene
    m = load().FindMissing({ tasks = { accept } }, state({ [95425] = true }, { [95424] = true }), getQuest)
    T.eq(m[1].kind, "wait"); T.eq(ids(m[1].waitFor), "95425")
  end,

  -- Spieltest Schlingendorntal (Troll-Hexerei): „Gebt … ab“ und „Akzeptiert …“ im selben Schritt ist die
  -- normale Reihenfolge – keine Karte
  ["Annahme, Vorquest wird im selben Schritt abgegeben: keine Karte"] = function()
    local QC = load()
    local st = state({ [95424] = true, [95425] = true })
    T.eq(#QC.FindMissing({ tasks = { task("turnin", 95424), task("turnin", 95425), task("accept", 95183) } }, st,
      getQuest), 0)
    -- nur eine im Schritt abgegeben: auf die andere warten
    local m = QC.FindMissing({ tasks = { task("turnin", 95424), task("accept", 95183) } }, st, getQuest)
    T.eq(m[1].kind, "wait"); T.eq(ids(m[1].waitFor), "95425")
    -- übersprungene Abgabe zählt nicht
    local skipped = task("turnin", 95424)
    skipped.skipped = true
    m = QC.FindMissing({ tasks = { skipped, task("turnin", 95425), task("accept", 95183) } }, st, getQuest)
    T.eq(m[1].kind, "wait"); T.eq(ids(m[1].waitFor), "95424")
    -- preQuestSingle: die Alternative wird hier abgegeben
    T.eq(#QC.FindMissing({ tasks = { task("turnin", 12), task("accept", 10) } }, state({ [12] = true }), getQuest), 0)
    -- Ziel der Folgequest im selben Schritt wie die Abgabe, aber nirgends angenommen: sie fehlt wirklich ?
    -- gewohnte Karte �Quest fehlt�, keine Wartekarte
    m = QC.FindMissing({ tasks = { task("turnin", 95424), task("turnin", 95425), task("complete", 95183) } }, st,
      getQuest)
    T.eq(#m, 1); T.eq(m[1].kind, "complete"); T.eq(ids(m[1].chain), "95183")
  end,

  ["Vorquest-Abgabe in einem anderen aktiven Schritt zählt auch"] = function()
    local m = load().FindMissing({ tasks = { task("accept", 95183) } }, state({ [95424] = true, [95425] = true }),
      getQuest, {}, { [95424] = true, [95425] = true })
    T.eq(#m, 0)
  end,

  ["Annahme, preQuestSingle: Alternative im Log wartet, abgegebene reicht"] = function()
    local QC = load()
    local m = QC.FindMissing({ tasks = { task("accept", 10) } }, state({ [12] = true }), getQuest)
    T.eq(m[1].kind, "wait"); T.eq(ids(m[1].waitFor), "12")
    T.eq(#QC.FindMissing({ tasks = { task("accept", 10) } }, state({ [11] = true }, { [12] = true }), getQuest), 0)
  end,

  ["Annahme, eine Vorquest im Log und eine fehlt ganz: erst die fehlende holen"] = function()
    local m = load().FindMissing({ tasks = { task("accept", 95183) } }, state({ [95424] = true }), getQuest)
    T.eq(#m, 1)
    T.eq(m[1].kind, "prereq"); T.eq(m[1].questId, 95425); T.eq(ids(m[1].chain), "95425")
  end,

  ["Ziel einer Quest, die es noch nicht gibt (Vorquests im Log): noch nicht verfügbar, ohne Abhaken"] = function()
    local m = load().FindMissing({ tasks = { task("complete", 95183) } }, state({ [95424] = true, [95425] = true }), getQuest)
    T.eq(#m, 1)
    T.eq(m[1].kind, "wait"); T.eq(m[1].questId, 95183); T.eq(ids(m[1].waitFor), "95424,95425")
    T.eq(m[1].task, nil, "Ziel nicht abhaken")
    -- Vorquests abgegeben: wieder die gewohnte Karte „Quest fehlt“
    m = load().FindMissing({ tasks = { task("complete", 95183) } }, state({}, { [95424] = true, [95425] = true }), getQuest)
    T.eq(m[1].kind, "complete"); T.eq(ids(m[1].chain), "95183")
  end,

  ["preQuestSingle: eine erledigte reicht"] = function()
    local QC = load()
    T.eq(#QC.FindMissing({ tasks = { task("accept", 10) } }, state({}, { [12] = true }), getQuest), 0)
    local m = QC.FindMissing({ tasks = { task("accept", 10) } }, state(), getQuest)
    T.eq(ids(m[1].chain), "11")
  end,

  ["preQuestGroup: alle nötig, tiefste zuerst"] = function()
    local chain = load().BuildChain(1300, state({}, { [1299] = true }), getQuest)
    T.eq(ids(chain), "1298,1300")
  end,

  ["Zyklus in den Daten endet"] = function()
    local chain = load().BuildChain(20, state(), getQuest)
    T.eq(ids(chain), "21,20")
  end,

  ["mehrere fehlende, stabile Reihenfolge, keine Doppelten"] = function()
    local step = { tasks = { task("turnin", 1301), task("complete", 1301), task("turnin", 1299) } }
    local m = load().FindMissing(step, state({}, { [1298] = true, [1300] = true }), getQuest)
    T.eq(#m, 2)
    T.eq(m[1].questId, 1301)
    T.eq(m[2].questId, 1299)
  end,

  ["Abhängige transitiv"] = function()
    local dep = load().Dependents({ [1300] = true }, { [1301] = true, [1302] = true, [11] = true }, getQuest)
    T.eq(dep[1301], true)
    T.eq(dep[1302], true)
    T.eq(dep[11], nil)
  end,

  ["Bewertung: lohnt sich, zu teuer, nur nach Zeit"] = function()
    local QC = load()
    local r = QC.Evaluate({ detourSec = 120, chainXP = 2000, followXP = 3000, xpPerMin = 1000 })
    T.eq(r.worth, true); T.eq(r.minutes, 2); T.eq(r.xp, 5000)
    r = QC.Evaluate({ detourSec = 600, chainXP = 400, followXP = 0, xpPerMin = 1000 })
    T.eq(r.worth, false); T.eq(r.minutes, 10)
    r = QC.Evaluate({ detourSec = 120, chainXP = nil, followXP = 0, xpPerMin = 1000 })
    T.eq(r.timeOnly, true); T.eq(r.worth, true)
    r = QC.Evaluate({ detourSec = 400, chainXP = nil, followXP = 0, xpPerMin = 1000, maxTimeOnlySec = 180 })
    T.eq(r.worth, false)
  end,

  ["Annahme und Abgabe im selben Schritt: nicht fehlend"] = function()
    local m = load().FindMissing({ tasks = { task("accept", 1301), task("turnin", 1301) } },
      state({}, { [1300] = true }), getQuest)
    T.eq(#m, 0)
  end,

  ["Annahme in einem anderen aktiven Schritt zählt auch"] = function()
    local m = load().FindMissing({ tasks = { task("turnin", 1301) } }, state(), getQuest, { [1301] = true })
    T.eq(#m, 0)
  end,

  ["Abhängige: erfüllte preQuestSingle-Alternative und erledigte Quests zählen nicht"] = function()
    local QC = load()
    local dep = QC.Dependents({ [11] = true }, { [10] = true }, getQuest, state({}, { [12] = true }))
    T.eq(dep[10], nil, "Alternative 12 erledigt")
    dep = QC.Dependents({ [11] = true }, { [10] = true }, getQuest, state())
    T.eq(dep[10], nil, "Alternative 12 noch offen und nicht übersprungen")
    dep = QC.Dependents({ [11] = true, [12] = true }, { [10] = true }, getQuest, state())
    T.eq(dep[10], true, "alle Alternativen übersprungen")
    dep = QC.Dependents({ [1300] = true }, { [1301] = true }, getQuest, state({}, { [1301] = true }))
    T.eq(dep[1301], nil, "schon erledigt")
  end,

  ["Bewertung ohne XP-Rate (Höchststufe): nur nach Zeit"] = function()
    local r = load().Evaluate({ detourSec = 600, chainXP = 5000, followXP = 0, xpPerMin = 0 })
    T.eq(r.timeOnly, true)
    T.eq(r.worth, false)
  end,

  -- Spieltest: 6-teilige Kette – die Quests selbst kosten auch Zeit, nicht nur der Weg
  ["Evaluate rechnet Zeit für die Kettenquests mit ein und nennt die Grundlage"] = function()
    local QC = load()
    local r = QC.Evaluate({ detourSec = 600, questCount = 6, chainXP = 7970, followXP = 0, xpPerMin = 600 })
    T.near(r.travelMin, 10); T.near(r.questMin, 6 * QC.PER_QUEST_SEC / 60)
    T.near(r.minutes, 10 + 6 * QC.PER_QUEST_SEC / 60)
    T.eq(r.rate, 600)
    T.eq(r.worth, false)
    T.eq(QC.PER_QUEST_SEC, 180)
    -- Spieltest: Zeit je Quest hängt von den Zielen ab (Überbringen ≈ 0, Töten/Sammeln je Ziel ~3 min)
    T.eq(QC.QuestSeconds({ objectives = 0 }), 30, "nur abgeben/sprechen")
    T.eq(QC.QuestSeconds({ objectives = 2 }), 360)
    T.eq(QC.QuestSeconds({ objectives = 9 }), 600, "höchstens 10 min")
    T.eq(QC.QuestSeconds({}), QC.PER_QUEST_SEC, "Ziele unbekannt → Pauschale")
    T.eq(QC.QuestSeconds(nil), QC.PER_QUEST_SEC)
    local e = QC.Evaluate({ detourSec = 600, questCount = 1, questSec = 30, chainXP = 690, followXP = 0, xpPerMin = 600 })
    T.near(e.questMin, 0.5); T.near(e.minutes, 10.5)
    -- Review: ohne XP-Daten zählt nur der Weg gegen die Grenze (sonst lohnte sich nie etwas)
    local t = QC.Evaluate({ detourSec = 120, questCount = 1, chainXP = nil, followXP = 0, xpPerMin = 1000,
      maxTimeOnlySec = 180 })
    T.eq(t.timeOnly, true); T.eq(t.worth, true)
    T.near(t.minutes, 2, nil, "Anzeige „Umweg ~N min (ohne XP-Daten)“ = nur Weg")
    -- ohne Anzahl wie bisher nur der Weg
    local o = QC.Evaluate({ detourSec = 120, chainXP = 2000, followXP = 0, xpPerMin = 1000 })
    T.near(o.minutes, 2); T.near(o.questMin, 0)
  end,
}
