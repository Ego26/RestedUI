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
    T.eq(GO.FirstOpen(STEPS, 1, state({}, {})), 1, "nichts erledigt")
    T.eq(GO.FirstOpen(STEPS, 1, state({ [1] = true }, {})), 3, "Laufschritt zählt nicht")
    T.eq(GO.FirstOpen(STEPS, 1, state({ [1] = true }, { [3] = true })), 4, "schon angenommen → Ziel")
    T.eq(GO.FirstOpen(STEPS, 1, state({ [1] = true, [3] = true }, {})), nil, "alles abgegeben")
    T.eq(GO.FirstOpen(STEPS, 5, state({}, {})), 5, "erst ab dem gegebenen Schritt")
  end,

  ["Abgabe mit mehreren Quests und Abgaben, die fehlen dürfen"] = function()
    local GO = load()
    local steps = {
      { elements = { { tag = "turnin", questId = 9, skipIfMissing = true } } },
      { elements = { { tag = "turninmultiple", ids = { 5, 6 } } } },
    }
    T.eq(GO.FirstOpen(steps, 1, state({ [5] = true }, {})), 2, "skipIfMissing zählt nicht, Quest 6 offen")
    T.eq(GO.FirstOpen(steps, 1, state({ [5] = true, [6] = true }, {})), nil)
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
    local isDone, inLog = state({ [1] = true }, {})
    T.eq(GO.Plan(STEPS, 5, isDone, inLog, "tab").step, nil, "ab Schritt 5 ist Abgabe 3 offen")
    T.eq(GO.Plan(STEPS, 6, isDone, inLog, "tab").step, 3, "danach nichts mehr offen: zurück zur offenen Quest")
  end,

  ["Alles erledigt: Guide bleibt offen statt zum nächsten zu springen"] = function()
    local GO = load()
    local isDone, inLog = state({ [1] = true, [3] = true }, {})
    local plan = GO.Plan(STEPS, 6, isDone, inLog, "menu")
    T.eq(plan.step, nil); T.eq(plan.hold, true)
    T.eq(GO.Plan(STEPS, 6, isDone, inLog, "tab").hold, true)
    local walk = { { elements = { go() } } }
    T.eq(GO.Plan(walk, 1, isDone, inLog, "menu").hold, false, "Guide ohne Quests gilt nicht als erledigt")
  end,
}
