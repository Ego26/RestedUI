-- Alten Guide öffnen, ohne dass RestedXP über offene Quests hinweg springt (Spieltest 45-46 Tanaris:
-- gemerkt war Schritt 48, offen war Schritt 38 – RestedXP lud sofort 46-47 Feralas)
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/GuideOpen.lua", ns)
  return ns.GuideOpen
end

local function acc(id) return { tag = "accept", questId = id } end
local function tin(id) return { tag = "turnin", questId = id } end
local function obj(id) return { tag = "complete", questId = id } end
local function go() return { tag = "goto" } end

-- 1: Abgabe 1 · 2: Laufen · 3: Annahme 3 · 4: Ziel 3 · 5: Abgabe 3 · 6: Laufen
local STEPS = {
  { elements = { tin(1) } }, { elements = { go() } }, { elements = { acc(3) } },
  { elements = { obj(3) } }, { elements = { tin(3) } }, { elements = { go() } },
}

local function state(done, log)
  return function(id) return done[id] == true end, function(id) return log[id] == true end
end

return {
  ["Erster offener Schritt: Annahme, Ziel oder Abgabe einer Quest, die noch aussteht"] = function()
    local GO = load()
    T.eq(GO.FirstOpen(STEPS, 1, state({}, { [1] = true })), 1, "Quest 1 im Log: Abgabe offen")
    T.eq(GO.FirstOpen(STEPS, 1, state({ [1] = true }, {})), 3, "Laufschritt zählt nicht")
    T.eq(GO.FirstOpen(STEPS, 1, state({ [1] = true }, { [3] = true })), 4, "schon angenommen → Ziel")
    T.eq(GO.FirstOpen(STEPS, 1, state({ [1] = true, [3] = true }, {})), nil, "alles abgegeben")
    T.eq(GO.FirstOpen(STEPS, 5, state({}, { [3] = true })), 5, "erst ab dem gegebenen Schritt")
  end,

  -- Spieltest 43-44 Tanaris: Guide-Anfang gibt eine Quest ab, die nie angenommen wurde → Guide öffnete auf Schritt 1
  -- (Reise ab Theramore), obwohl man längst in Tanaris war
  ["Abgabe und Ziel einer Quest, die nicht im Log ist, zählen nicht als offen"] = function()
    local GO = load()
    T.eq(GO.FirstOpen(STEPS, 1, state({}, {})), 3, "Abgabe 1 ohne Quest im Log: erst die Annahme von 3")
    local steps = { { elements = { obj(7) } }, { elements = { tin(7) } }, { elements = { acc(8) } } }
    T.eq(GO.FirstOpen(steps, 1, state({}, {})), 3, "Ziel und Abgabe von 7 ohne Quest im Log")
    T.eq(GO.FirstOpen(steps, 1, state({}, { [7] = true })), 1)
  end,

  -- Spieltest 45-46 Tanaris, Schritt 17 „Abgabe 1188, Annahme 1189“: 1188 nie angenommen, also gibt es die
  -- Folgequest 1189 nicht – RestedXP überspringt den Schritt, RestedUI zählte ihn als offen
  ["Folgequest hinter einer Abgabe, die du nicht machen kannst, zählt nicht als offen"] = function()
    local GO = load()
    local steps = { { elements = { tin(1188), acc(1189) } }, { elements = { go() } } }
    local isDone, inLog = state({}, {})
    T.eq(GO.FirstOpen(steps, 1, isDone, inLog), nil, "1188 weder im Log noch abgegeben")
    T.eq(GO.StepState(steps[1], isDone, inLog), nil, "Schrittliste: kein „offen“")
    T.eq(GO.FirstOpen(steps, 1, state({ [1188] = true }, {})), 1, "1188 abgegeben: 1189 annehmbar")
    T.eq(GO.FirstOpen(steps, 1, state({}, { [1188] = true })), 1, "1188 im Log: abgeben ist offen")
    local plan = GO.Plan({ { elements = { tin(1188), acc(1189) } }, { elements = { tin(5) } } }, 2,
      state({ [5] = true }, {}))
    T.eq(plan.finished, true, "fertiger Guide wird als fertig erkannt")
  end,

  -- Spieltest (Fassung mit 52 Schritten): Annahme 1189 steht allein in Schritt 19, die Abgabe 1188 davor
  ["Annahme, deren Vorquest fehlt, zählt nicht als offen (auch in einem eigenen Schritt)"] = function()
    local GO = load()
    local steps = { { elements = { tin(1188) } }, { elements = { acc(1189) } } }
    local isDone, inLog = state({}, {})
    local q = { canTake = function(id) if id == 1189 then return false end end }
    T.eq(GO.FirstOpen(steps, 1, isDone, inLog, q), nil, "1189 nicht annehmbar")
    T.eq(GO.StepState(steps[2], isDone, inLog, q), nil, "Schrittliste: kein „offen“")
    T.eq(GO.FirstOpen(steps, 1, isDone, inLog), 2, "ohne Wissen über Vorquests: offen")
    T.eq(GO.Plan(steps, 2, isDone, inLog, "menu", q).finished, true, "nichts mehr machbar: fertig")
    local steps2 = { { elements = { tin(5) } }, { elements = { acc(1189) } } }
    local d2, l2 = state({ [5] = true }, {})
    T.eq(GO.Plan(steps2, 2, d2, l2, "menu", q).finished, true, "fertig erkannt")
  end,

  -- Spieltest: Tanaris öffnete bei Schritt 33 „Ziel 1452“ – Quest im Log, Ziele aber schon erfüllt
  ["Questziel, dessen Ziele schon erfüllt sind, zählt nicht als offen"] = function()
    local GO = load()
    local steps = { { elements = { obj(1452) } }, { elements = { go() } } }
    local isDone, inLog = state({}, { [1452] = true })
    local q = { isReady = function(id) return id == 1452 end }
    T.eq(GO.FirstOpen(steps, 1, isDone, inLog, q), nil, "abgabebereit")
    T.eq(GO.StepState(steps[1], isDone, inLog, q), "done", "Schrittliste: erledigt")
    T.eq(GO.FirstOpen(steps, 1, isDone, inLog), 1, "ohne Wissen: offen wie bisher")
    -- ein bestimmtes Ziel (RestedXPs .complete id,obj,objMax)
    local one = { { elements = { { tag = "complete", questId = 1452, obj = 2, objMax = 3 } } } }
    local seen
    local q2 = { isReady = function(id, obj, max) seen = { id, obj, max } return obj == 2 end }
    T.eq(GO.FirstOpen(one, 1, isDone, inLog, q2), nil, "Ziel 2 erfüllt")
    T.eq(table.concat(seen, ","), "1452,2,3", "Ziel und Mindestzahl gehen mit")
  end,

  -- Spieltest: RestedXP überspringt Schritte aus Gründen, die RestedUI nicht alle kennt (Schritt 17, 19, 33, 39 …).
  -- Lief ein Guide nach dem Öffnen von selbst ans Ende, gilt er bei gleichem Quest-Stand als fertig.
  ["Fingerabdruck des Quest-Stands: gleich bei gleichem Stand, anders nach Änderung"] = function()
    local GO = load()
    local steps = { { elements = { acc(3), tin(1) } }, { elements = { obj(3), go() } }, { elements = { tin(3) } } }
    local a = GO.Fingerprint(steps, state({ [1] = true }, { [3] = true }))
    T.eq(GO.Fingerprint(steps, state({ [1] = true }, { [3] = true })), a, "gleicher Stand")
    T.truthy(GO.Fingerprint(steps, state({ [1] = true, [3] = true }, {})) ~= a, "Quest 3 abgegeben")
    T.truthy(GO.Fingerprint(steps, state({ [1] = true }, {})) ~= a, "Quest 3 nicht mehr im Log")
    T.eq(type(a), "string")
  end,

  ["Abgabe mit mehreren Quests und Abgaben, die fehlen dürfen"] = function()
    local GO = load()
    local steps = {
      { elements = { { tag = "turnin", questId = 9, skipIfMissing = true } } },
      { elements = { { tag = "turninmultiple", ids = { 5, 6 } } } },
    }
    T.eq(GO.FirstOpen(steps, 1, state({ [5] = true }, { [6] = true })), 2, "skipIfMissing zählt nicht, Quest 6 offen")
    T.eq(GO.FirstOpen(steps, 1, state({ [5] = true, [6] = true }, {})), nil)
  end,

  -- Nutzerwunsch: in der Schrittliste auf einen Blick sehen, was noch offen ist (wie die Guide-Auswahl)
  ["Schrittstand: offen, erledigt oder ohne Quest-Stand"] = function()
    local GO = load()
    local isDone, inLog = state({ [1] = true }, { [3] = true })
    T.eq(GO.StepState(STEPS[1], isDone, inLog), "done", "abgegeben")
    T.eq(GO.StepState(STEPS[2], isDone, inLog), nil, "Laufen: kein Quest-Stand")
    T.eq(GO.StepState(STEPS[3], isDone, inLog), "done", "angenommen")
    T.eq(GO.StepState(STEPS[4], isDone, inLog), "open", "Ziel offen")
    T.eq(GO.StepState(STEPS[5], isDone, inLog), "open", "Abgabe offen")
    T.eq(GO.StepState({ elements = { acc(9) } }, isDone, inLog), "open", "noch anzunehmen")
    T.eq(GO.StepState({ elements = { tin(9) } }, isDone, inLog), nil, "nicht im Log: weder offen noch erledigt")
    T.eq(GO.StepState({ elements = { tin(1), tin(9) } }, isDone, inLog), "done", "machbares erledigt")
    T.eq(GO.StepState({ elements = { tin(1), acc(9) } }, isDone, inLog), "open", "eins offen reicht")
  end,

  ["Menü: offene Quest vor dem gemerkten Schritt → dort beginnen"] = function()
    local GO = load()
    local isDone, inLog = state({ [1] = true }, {})
    local plan = GO.Plan(STEPS, 6, isDone, inLog, "menu")
    T.eq(plan.step, 3); T.eq(plan.hold, false)
    T.eq(GO.Plan(STEPS, 2, isDone, inLog, "menu").step, nil, "gemerkter Schritt liegt davor: RestedXP läuft selbst vor")
  end,

  ["Tab: gemerkter Platz bleibt, solange danach noch etwas offen ist"] = function()
    local GO = load()
    local isDone, inLog = state({ [1] = true }, { [3] = true })
    T.eq(GO.Plan(STEPS, 5, isDone, inLog, "tab").step, nil, "ab Schritt 5 ist Abgabe 3 offen")
    T.eq(GO.Plan(STEPS, 6, isDone, inLog, "tab").step, 4, "danach nichts mehr offen: zurück zur offenen Quest")
  end,

  ["Alles erledigt: Guide bleibt offen statt zum nächsten zu springen"] = function()
    local GO = load()
    local isDone, inLog = state({ [1] = true, [3] = true }, {})
    -- Spieltest: fertiges 45-46 Tanaris öffnete auf 46 von 48 (gemerkt) → jetzt am Ende, „Guide abgeschlossen“
    local plan = GO.Plan(STEPS, 4, isDone, inLog, "menu")
    T.eq(plan.step, 6, "am Ende"); T.eq(plan.hold, true); T.eq(plan.finished, true)
    T.eq(GO.Plan(STEPS, 6, isDone, inLog, "tab").hold, true)
    local walk = { { elements = { go() } } }
    T.eq(GO.Plan(walk, 1, isDone, inLog, "menu").hold, false, "Guide ohne Quests gilt nicht als erledigt")
  end,
}
