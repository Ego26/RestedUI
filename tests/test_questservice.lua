local function load()
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/Quest/QuestCheck.lua", ns)
  T.loadAddonFile("RestedUI/Quest/QuestService.lua", ns)
  return ns
end

-- Welt: Spieler bei 0, RestedXP-Ziel bei 100, Questgeber von 1301 bei 300 (gleicher Kontinent).
-- Laufzeit = Entfernung / 10 (Sekunden).
local QUESTS = {
  [1301] = { id = 1301, name = "James Hyal", xp = 2450, preSingle = {}, preGroup = {},
             starters = { { kind = "npc", name = "Connor Rivers", uiMap = 1453, x = 0.3, y = 0 } } },
  [1302] = { id = 1302, name = "James Hyal 2", xp = 3000, preSingle = { 1301 }, preGroup = {}, starters = {} },
  [1303] = { id = 1303, name = "James Hyal 3", xp = 4000, preSingle = { 1302 }, preGroup = {}, starters = {} },
  [500] = { id = 500, name = "Ohne Ort", xp = 100, preSingle = {}, preGroup = {},
            starters = { { kind = "item", name = "Brief" } } },
  -- nur Orcs (Volk 2 → Maske 2), nur Krieger (Klasse 1 → Maske 1)
  [700] = { id = 700, name = "Nur Orcs", xp = 100, preSingle = {}, preGroup = {}, races = 2,
            starters = { { kind = "npc", name = "Orc", uiMap = 1453, x = 0.3, y = 0 } } },
  [701] = { id = 701, name = "Nur Krieger", xp = 100, preSingle = {}, preGroup = {}, classes = 1,
            starters = { { kind = "npc", name = "Lehrer", uiMap = 1453, x = 0.3, y = 0 } } },
  [702] = { id = 702, name = "Menschen und Orcs", xp = 100, preSingle = {}, preGroup = {}, races = 3,
            starters = { { kind = "npc", name = "Beide", uiMap = 1453, x = 0.3, y = 0 } } },
  -- TouchyCat (Riverglades II, Schritt 9): Annahme verlangt zwei abgegebene Vorquests, die erst im Log sind
  [95183] = { id = 95183, name = "Step One: Rock", xp = 5000, preSingle = {}, preGroup = { 95424, 95425 },
              starters = { { kind = "npc", id = 263440, name = "Hamur", uiMap = 1453, x = 0.5, y = 0 } } },
  [95424] = { id = 95424, name = "Might Makes Right", xp = 4000, preSingle = {}, preGroup = {}, starters = {},
              finishers = { { kind = "npc", id = 255829, name = "Clugfist", uiMap = 1453, x = 0.2, y = 0 } } },
  [95425] = { id = 95425, name = "Unworthy Champion", xp = 4000, preSingle = {}, preGroup = {}, starters = {},
              finishers = { { kind = "npc", id = 255829, name = "Clugfist", uiMap = 1453, x = 0.2, y = 0 } } },
}

local function world(opts)
  opts = opts or {}
  local w = {
    steps = opts.steps or { { index = 1, tasks = { { kind = "turnin", questId = 1301 }, { kind = "accept", questId = 1302 } } } },
    inLog = opts.inLog or {}, done = opts.done or {},
    guideKey = "G1", guideIds = opts.guideIds or { [1301] = true, [1302] = true },
    applied = {}, reloads = 0, ready = opts.ready or {}, skippedTasks = {},
    cdb = { skippedQuests = opts.skipped or {} },
    xpPerMin = opts.xpPerMin or 1000,
    questie = opts.questie ~= false,
  }
  w.deps = {
    adapter = {
      GetActiveSteps = function() return w.steps end,
      GetGuideKey = function() return w.guideKey end,
      GetGuideQuestIds = function() return w.guideIds end,
      ApplyQuestSkips = function(_, set) for id in pairs(set) do w.applied[id] = true end return 0 end,
      GetArrowTarget = function() return { wx = 100, wy = 0, instance = 0 } end,
      ReloadGuide = function() w.reloads = w.reloads + 1 end,
      SetTaskSkipped = function(_, task, value)
        task.skipped = value
        w.skippedTasks[#w.skippedTasks + 1] = { task = task, value = value }
      end,
    },
    questie = {
      IsAvailable = function() return w.questie end,
      GetQuest = function(_, id) return QUESTS[id] end,
    },
    state = { inLog = function(id) return w.inLog[id] == true end, completed = function(id) return w.done[id] == true end,
              ready = function(id) return w.inLog[id] == true and w.ready[id] == true end },
    playerPos = function() return { wx = 0, wy = 0, instance = 0 } end,
    worldOf = function(uiMap, x, y) return { wx = x * 1000, wy = y * 1000, instance = 0 } end,
    travelSec = function(a, b) return math.abs(b.wx - a.wx) / 10 end,
    xpPerMin = function() return w.xpPerMin end,
    cdb = function() return w.cdb end,
    settings = function() return { enabled = true, maxTimeOnlySec = 180 } end,
    -- Mensch (Maske 1), Magier (Klasse 8 → Maske 128)
    playerMasks = function() return opts.masks or { race = 1, class = 128 } end,
  }
  return w
end

-- mit der Dev-Datei (/rui testkarte), die nicht ins Release kommt
local function loadDev()
  local ns = load()
  T.loadAddonFile("RestedUI/Dev/TestCard.lua", ns)
  return ns
end

local function stepWith(kind, id)
  return { { index = 1, tasks = { { kind = kind, questId = id } } } }
end

-- Absicherung beim Aufteilen von BuildPrestep: gleich weit → Questgeber mit Namen; keiner mit Ort → der erste
local function withStarters(starters)
  local ns = load()
  local w = world()
  w.deps.questie = {
    IsAvailable = function() return true end,
    GetQuest = function(_, id)
      if id ~= 1301 then return QUESTS[id] end
      return { id = 1301, name = "James Hyal", preSingle = {}, preGroup = {}, starters = starters }
    end,
  }
  ns.QuestService:SetDeps(w.deps)
  ns.QuestService:Refresh()
  return ns.QuestService.presteps[1]
end

return {
  ["fehlende Quest erzeugt Vorschritt mit Ort und Bewertung"] = function()
    local ns = load()
    local w = world()
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps
    T.eq(#p, 1)
    T.eq(p[1].questId, 1301); T.eq(p[1].quest.name, "James Hyal")
    T.eq(p[1].starter.name, "Connor Rivers")
    T.eq(p[1].location.wx, 300)
    -- Umweg: 0→300 (30 s) + 300→100 (20 s) − 0→100 (10 s) = 40 s
    T.near(p[1].travelMin, 40 / 60)
    T.near(p[1].minutes, 40 / 60 + 3, nil, "Weg + 1 Kettenquest à 3 min")
    T.eq(p[1].questCount, 1); T.eq(p[1].rate, 1000)
    T.eq(p[1].xp, 2450 + 3000, "Kette + Folgequest 1302")
    T.eq(p[1].followCount, 1)
    T.eq(p[1].worth, true)
    T.eq(p[1].guided, true, "lohnt sich → gelenkt")
  end,

  -- Spieltest (Wowhead 1301): fehlende Brotkrumen-Quest beim Abgeben ist optional – nie
  -- automatisch hinführen; der Spieler kann es aber selbst wählen
  ["fehlende Brotkrumen-Quest: Hinweis statt automatischem Hinführen"] = function()
    local ns = load()
    local w = world()
    local orig = w.deps.questie.GetQuest
    w.deps.questie.GetQuest = function(s, id)
      local q = orig(s, id)
      if id == 1301 then
        local c = {}
        for k, v in pairs(q) do c[k] = v end
        c.breadcrumbFor = 1302
        return c
      end
      return q
    end
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.questId, 1301)
    T.eq(p.breadcrumb, 1302); T.eq(p.breadcrumbName, "James Hyal 2")
    T.eq(p.guided, false, "optional → nicht automatisch hinführen")
    T.eq(ns.QuestService:GetNavTarget(), nil)
    ns.QuestService:Guide(1301)
    T.eq(ns.QuestService.presteps[1].guided, true, "auf Wunsch trotzdem hinführen")
  end,

  -- Spieltest: Folgequest schon angenommen/erledigt → die Hinweis-Quest gibt es nicht mehr. Keine
  -- Karte, die unmögliche Abgabe wird still übersprungen (nicht dauerhaft gemerkt; wie Zygor)
  ["Hinweis-Quest nach angenommener Folgequest: keine Karte, still übersprungen"] = function()
    for _, mode in ipairs({ "inLog", "done" }) do
      local ns = load()
      local w = world()
      local orig = w.deps.questie.GetQuest
      w.deps.questie.GetQuest = function(s, id)
        local q = orig(s, id)
        if id == 1301 then
          local c = {}
          for k, v in pairs(q) do c[k] = v end
          c.breadcrumbFor = 1302
          return c
        end
        return q
      end
      w[mode][1302] = true
      ns.QuestService:SetDeps(w.deps)
      ns.QuestService:Refresh()
      T.eq(#ns.QuestService.presteps, 0, mode .. ": keine Karte")
      T.eq(w.applied[1301], true, mode .. ": Abgabe übersprungen")
      T.eq(w.cdb.skippedQuests[1301], nil, mode .. ": nicht dauerhaft gemerkt")
    end
  end,

  -- Spieltest: nach „Hinführen“ gab es keinen Weg zurück
  ["Unguide: Hinführen abbrechen – auch automatisch gelenkte bleiben aus"] = function()
    local ns = load()
    ns.QuestService:SetDeps(world().deps)
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].guided, true, "lohnt sich → automatisch gelenkt")
    ns.QuestService:Unguide(1301)
    T.eq(ns.QuestService.presteps[1].guided, false)
    T.eq(ns.QuestService:GetNavTarget(), nil, "Pfeil wieder auf RestedXPs Ziel")
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].guided, false, "nicht wieder automatisch")
    ns.QuestService:Guide(1301)
    T.eq(ns.QuestService.presteps[1].guided, true, "wieder hinführen geht")
  end,

  -- Teil 7: Questgeber aus den Guides – Weltkoordinaten direkt, mehrere → der nächstgelegene
  ["mehrere Questgeber: nächstgelegener; Weltkoordinaten ohne Umrechnung"] = function()
    local ns = load()
    local w = world()
    w.deps.questie = {
      IsAvailable = function() return true end,
      GetQuest = function(_, id)
        if id ~= 1301 then return QUESTS[id] end
        return { id = 1301, name = "James Hyal", preSingle = {}, preGroup = {}, starters = {
          { kind = "npc", name = "Weit weg", uiMap = 1453, world = { wx = 5000, wy = 0, instance = 0 } },
          { kind = "npc", name = "Nah", uiMap = 1437, world = { wx = 200, wy = 0, instance = 0 } },
        } }
      end,
    }
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.starter.name, "Nah")
    T.eq(p.location.wx, 200, "Weltkoordinaten direkt übernommen")
  end,

  ["Questgeber gleich weit (derselbe Ort doppelt): der mit Namen"] = function()
    local p = withStarters({
      { kind = "npc", world = { wx = 200, wy = 0, instance = 0 } },
      { kind = "npc", name = "Benannt", world = { wx = 200, wy = 0, instance = 0 } },
    })
    T.eq(p.starter.name, "Benannt")
  end,

  ["Questgeber ohne Ort: der erste wird genannt, kein Ort"] = function()
    local p = withStarters({ { kind = "item", name = "Brief" }, { kind = "item", name = "Zettel" } })
    T.eq(p.starter.name, "Brief")
    T.eq(p.location, nil)
  end,

  ["ohne Questie: Vorschritt trägt den Hinweis-Schalter (noQuestie)"] = function()
    local ns = load()
    local w = world()
    w.deps.questie.HasQuestie = function() return false end
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].noQuestie, true)
    local w2 = world()
    w2.deps.questie.HasQuestie = function() return true end
    ns.QuestService:SetDeps(w2.deps)
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].noQuestie, false)
  end,

  -- Spieltest: „1 Quest ~3 min“ passt nicht für reines Überbringen (James Hyal)
  ["Questzeit nach Zielen: reines Überbringen ≈ 30 s statt Pauschale"] = function()
    local ns = load()
    local w = world()
    local orig = w.deps.questie.GetQuest
    w.deps.questie.GetQuest = function(self, id)
      local q = orig(self, id)
      if q and id == 1301 then
        local c = {}
        for k, v in pairs(q) do c[k] = v end
        c.objectives = 0
        return c
      end
      return q
    end
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.near(p.questMin, 0.5)
    T.near(p.minutes, 40 / 60 + 0.5)
  end,

  -- Spieltest: zählen Folgequests in späteren Guides mit? → ja, getrennt ausgewiesen
  ["Folgequests in den nächsten Guides: XP mitgezählt, eigene Anzahl"] = function()
    local ns = load()
    local w = world()
    w.deps.adapter.GetUpcomingGuideQuestIds = function() return { [1303] = true } end
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.followCount, 1, "1302 in diesem Guide")
    T.eq(p.followLater, 1, "1303 im nächsten Guide")
    T.eq(p.xp, 2450 + 3000 + 4000)
  end,

  ["Navigationsziel des gelenkten Vorschritts"] = function()
    local ns = load()
    ns.QuestService:SetDeps(world().deps)
    ns.QuestService:Refresh()
    local t = ns.QuestService:GetNavTarget()
    T.eq(t.wx, 300); T.eq(t.text, "Connor Rivers")
  end,

  ["lohnt nicht → nicht gelenkt bis Guide()"] = function()
    local ns = load()
    local w = world({ xpPerMin = 1e9 })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.worth, false); T.eq(p.guided, false)
    T.eq(ns.QuestService:GetNavTarget(), nil)
    ns.QuestService:Guide(1301)
    T.eq(ns.QuestService.presteps[1].guided, true)
    T.truthy(ns.QuestService:GetNavTarget(), "jetzt gelenkt")
  end,

  ["Vorschritt ohne Ort: kein Navigationsziel, kein Fehler"] = function()
    local ns = load()
    local w = world({ steps = { { index = 1, tasks = { { kind = "turnin", questId = 500 } } } }, guideIds = { [500] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 1)
    T.eq(ns.QuestService.presteps[1].location, nil)
    T.eq(ns.QuestService:GetNavTarget(), nil)
  end,

  ["Überspringen speichert Kette und Abhängige und wendet sie an"] = function()
    local ns = load()
    local w = world()
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    ns.QuestService:Skip(1301)
    T.eq(w.cdb.skippedQuests[1301], true)
    T.eq(w.cdb.skippedQuests[1302], true)
    T.eq(w.applied[1301], true); T.eq(w.applied[1302], true)
    T.eq(#ns.QuestService.presteps, 0)
  end,

  ["übersprungene Quest erzeugt keinen Vorschritt"] = function()
    local ns = load()
    ns.QuestService:SetDeps(world({ skipped = { [1301] = true } }).deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0)
  end,

  ["Guide-Wechsel: alte Vorschritte weg, Skips bleiben und werden angewandt"] = function()
    local ns = load()
    local w = world({ skipped = { [1301] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    w.guideKey = "G2"
    w.steps = {}
    w.applied = {}
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0)
    T.eq(w.applied[1301], true)
    T.eq(w.applied[1302], true, "Abhängige im neuen Guide")
  end,

  ["Freigeben leert Skips (ohne Neuladen, das hilft bei RestedXP nicht)"] = function()
    local ns = load()
    local w = world({ skipped = { [1301] = true, [1302] = true } })
    ns.QuestService:SetDeps(w.deps)
    T.eq(ns.QuestService:Unskip(), 2)
    T.eq(next(w.cdb.skippedQuests), nil)
    T.eq(w.reloads, 0)
  end,

  ["ohne Questie aus"] = function()
    local ns = load()
    ns.QuestService:SetDeps(world({ questie = false }).deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0)
  end,

  ["PRESTEP_CHANGED nur bei Änderung"] = function()
    local ns = load()
    local n = 0
    ns.On(ns.E.PRESTEP_CHANGED, function() n = n + 1 end)
    ns.QuestService:SetDeps(world().deps)
    ns.QuestService:Refresh()
    ns.QuestService:Refresh()
    T.eq(n, 1)
  end,

  ["Vorschritt hat Namen der fehlenden Quest und der Kette"] = function()
    local ns = load()
    ns.QuestService:SetDeps(world().deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.missingName, "James Hyal")
    T.eq(p.chainNames[1], "James Hyal")
  end,

  ["UnskipOne gibt die Quest und ihre nur dadurch blockierten Folgequests frei"] = function()
    local ns = load()
    local w = world({ skipped = { [1301] = true } })
    w.cleared = {}
    w.deps.adapter.ClearQuestSkips = function(_, set) for id in pairs(set) do w.cleared[id] = true end end
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:UnskipOne(1301)
    T.eq(w.cdb.skippedQuests[1301], nil)
    T.eq(w.cleared[1301], true)
    T.eq(w.cleared[1302], true, "Folgequest war nur dadurch übersprungen")
    T.eq(w.reloads, 0)
  end,

  -- Spieltest: „Hierhin springen“ auf einen Schritt mit übersprungener Quest sprang sofort weiter
  ["ReleaseForStep: Sprung zu einem Schritt gibt dessen übersprungene Quests frei"] = function()
    local ns = load()
    local w = world({ skipped = { [1301] = true, [500] = true } })
    w.cleared = {}
    w.deps.adapter.ClearQuestSkips = function(_, set) for id in pairs(set) do w.cleared[id] = true end end
    w.deps.adapter.GetStepAt = function(_, i)
      if i == 1 then return { index = 1, tasks = { { kind = "accept", questId = 1302 } } } end
    end
    ns.QuestService:SetDeps(w.deps)
    T.eq(ns.QuestService:ReleaseForStep(1), true)
    -- 1302 war nur wegen 1301 übersprungen → 1301 freigeben; fremde Quest 500 bleibt übersprungen
    T.eq(w.cdb.skippedQuests[1301], nil)
    T.eq(w.cdb.skippedQuests[500], true)
    T.eq(w.cleared[1302], true)
    T.eq(ns.QuestService:ReleaseForStep(2), false, "Schritt ohne übersprungene Quests")
  end,

  ["Skips werden bei jedem Refresh erneut angewandt (RestedXP löscht sie beim Schrittwechsel)"] = function()
    local ns = load()
    local w = world({ skipped = { [1301] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    w.applied = {}
    ns.QuestService:Refresh()
    T.eq(w.applied[1301], true)
  end,

  ["Freigeben nimmt skip an RestedXP-Elementen zurück, ohne neu zu laden"] = function()
    local ns = load()
    local w = world({ skipped = { [1301] = true } })
    w.cleared = {}
    w.deps.adapter.ClearQuestSkips = function(_, set) for id in pairs(set) do w.cleared[id] = true end end
    ns.QuestService:SetDeps(w.deps)
    T.eq(ns.QuestService:Unskip(), 1)
    T.eq(w.cleared[1301], true)
    T.eq(w.cleared[1302], true, "Abhängige ebenfalls")
    T.eq(w.reloads, 0)
  end,

  ["Questgeber auf anderem Kontinent: keine Bewertung, nicht gelenkt"] = function()
    local ns = load()
    local w = world()
    w.deps.worldOf = function(_, x, y) return { wx = x * 1000, wy = y * 1000, instance = 1 } end
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.otherContinent, true)
    T.eq(p.minutes, nil)
    T.eq(p.guided, false)
  end,

  ["einmal automatisch gelenkt bleibt gelenkt"] = function()
    local ns = load()
    local w = world()
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].guided, true)
    w.xpPerMin = 1e9
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].guided, true)
  end,

  -- Spieltest Hyjal: „.complete 91794,2“ (Horde-Quest) ohne Fraktionsangabe in einem gemeinsamen Schritt →
  -- Allianz bekam „Quest fehlt: Die Flaggen unserer Vorfahren – Ort unbekannt“. Weder Questie noch deine
  -- (fraktionsgefilterten) Guides kennen einen Weg zu der Quest → nicht für dich, keine Karte.
  ["Quest ohne jeden bekannten Weg (andere Fraktion): keine Karte, nichts übersprungen"] = function()
    local ns = load()
    local w = world({ steps = stepWith("complete", 91794) })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0)
    T.eq(w.applied[91794], nil, "unsicher → nicht still überspringen")
  end,

  ["Questie: nur für andere Völker → keine Karte, Ziel still übersprungen"] = function()
    local ns = load()
    local w = world({ steps = stepWith("turnin", 700) })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0)
    T.eq(w.applied[700], true, "sicher nicht zu bekommen → Abgabe überspringen")
  end,

  ["Questie: nur für andere Klassen → keine Karte"] = function()
    local ns = load()
    local w = world({ steps = stepWith("complete", 701) })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0)
  end,

  ["Questie: dein Volk ist dabei → Karte wie bisher"] = function()
    local ns = load()
    local w = world({ steps = stepWith("turnin", 702) })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 1)
    T.eq(ns.QuestService.presteps[1].questId, 702)
  end,

  ["Navigationsziel des Vorschritts: Questgeber-Name aus dem Spiel"] = function()
    local ns = load()
    T.loadAddonFile("RestedUI/Quest/CreatureCache.lua", ns)
    local old = _G.C_TooltipInfo
    _G.C_TooltipInfo = { GetHyperlink = function() return { lines = { { leftText = "Ausgrabungsleiter Stormpike" } } } end }
    ns.QuestService.presteps = { { guided = true, location = { wx = 1, wy = 2, instance = 0 },
      starter = { kind = "npc", id = 1356, name = "Prospector Stormpike" } } }
    local t = ns.QuestService:GetNavTarget()
    _G.C_TooltipInfo = old
    T.eq(t.text, "Ausgrabungsleiter Stormpike")
  end,
  -- TouchyCat: „Step One: Rock“ gibt es erst nach Abgabe von „Might Makes Right“ und „Unworthy Champion“
  ["Vorquests im Log: Karte „noch nicht verfügbar“ mit Abgabe-NPC und Annahme danach"] = function()
    local ns = load()
    local w = world({ steps = stepWith("accept", 95183), inLog = { [95424] = true, [95425] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 1)
    local p = ns.QuestService.presteps[1]
    T.eq(p.kind, "wait"); T.eq(p.questId, 95183); T.eq(p.missingName, "Step One: Rock")
    T.eq(#p.waitFor, 2)
    T.eq(p.waitFor[1].id, 95424); T.eq(p.waitFor[1].name, "Might Makes Right"); T.eq(p.waitFor[1].ready, false)
    T.eq(p.waitFor[1].finisher.name, "Clugfist"); T.eq(p.waitFor[1].location.wx, 200)
    T.eq(p.waitFor[2].name, "Unworthy Champion")
    T.eq(p.starter.name, "Hamur", "danach annehmen bei"); T.eq(p.location.wx, 500)
    T.eq(p.worth, nil, "kein Umweg-Urteil"); T.eq(p.minutes, nil)
    T.eq(p.goal, nil, "nichts fertig → kein Ziel zum Hinführen")
    T.eq(p.guided, false)
    T.eq(ns.QuestService:GetNavTarget(), nil)
  end,

  ["Wartekarte: fertige Vorquest wird Ziel (ihr Abgabe-NPC), Hinführen nur auf Wunsch"] = function()
    local ns = load()
    local w = world({ steps = stepWith("accept", 95183), inLog = { [95424] = true, [95425] = true },
                      ready = { [95425] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.waitFor[1].ready, false); T.eq(p.waitFor[2].ready, true)
    T.eq(p.goal.finisher.name, "Clugfist"); T.eq(p.goal.location.wx, 200)
    T.eq(p.guided, false, "nicht automatisch")
    T.eq(ns.QuestService:GetNavTarget(), nil)
    ns.QuestService:Guide(95183)
    local t = ns.QuestService:GetNavTarget()
    T.eq(t.wx, 200); T.eq(t.text, "Clugfist")
  end,

  ["Wartekarte: fertige Vorquest, Abnehmer auf anderem Kontinent → kein Hinführen"] = function()
    local ns = load()
    local w = world({ steps = stepWith("accept", 95183), inLog = { [95424] = true }, done = { [95425] = true },
                      ready = { [95424] = true } })
    w.deps.playerPos = function() return { wx = 0, wy = 0, instance = 1 } end
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.waitFor[1].ready, true)
    T.eq(p.goal, nil)
  end,

  ["Später annehmen: Annahme in RestedXP übersprungen, Karte weg; nach Abgabe zeigt die Karte den Questgeber"] = function()
    local ns = load()
    local w = world({ steps = stepWith("accept", 95183), inLog = { [95424] = true, [95425] = true } })
    local task = w.steps[1].tasks[1]
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    ns.QuestService:Defer(95183)
    T.eq(#w.skippedTasks, 1); T.eq(w.skippedTasks[1].task, task); T.eq(w.skippedTasks[1].value, true)
    T.eq(#ns.QuestService.presteps, 0)
    -- RestedXP geht weiter; ein späterer Schritt braucht die Quest (Riverglades: #completewith)
    w.steps = stepWith("complete", 95183)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0, "aufgeschoben: keine zweite Wartekarte")
    T.eq(next(w.applied), nil, "nicht dauerhaft übersprungen")
    -- Vorquests abgegeben → jetzt verfügbar: die gewohnte Karte mit Questgeber
    w.inLog, w.done = {}, { [95424] = true, [95425] = true }
    ns.QuestService:Refresh()
    local p = ns.QuestService.presteps[1]
    T.eq(p.kind, "complete"); T.eq(p.questId, 95183); T.eq(p.starter.name, "Hamur")
  end,

  ["Vorquests werden in einem aktiven Schritt abgegeben: keine Wartekarte"] = function()
    local ns = load()
    local w = world({ inLog = { [95424] = true, [95425] = true }, steps = {
      { index = 1, tasks = { { kind = "turnin", questId = 95424 }, { kind = "turnin", questId = 95425 } } },
      { index = 2, tasks = { { kind = "accept", questId = 95183 } } },
    } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 0)
  end,

  ["Wartekarte beim Erledigen-Schritt: Später überspringt in RestedXP nichts"] = function()
    local ns = load()
    local w = world({ steps = stepWith("complete", 95183), inLog = { [95424] = true, [95425] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].kind, "wait")
    ns.QuestService:Defer(95183)
    T.eq(#w.skippedTasks, 0)
    T.eq(#ns.QuestService.presteps, 0)
  end,

  ["Wartekarte: fertig werdende Vorquest zeichnet die Karte neu"] = function()
    local ns = load()
    local n = 0
    ns.On(ns.E.PRESTEP_CHANGED, function() n = n + 1 end)
    local w = world({ steps = stepWith("accept", 95183), inLog = { [95424] = true, [95425] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    ns.QuestService:Refresh()
    T.eq(n, 1)
    w.ready[95424] = true
    ns.QuestService:Refresh()
    T.eq(n, 2)
  end,

  ["Guide-Wechsel: Aufgeschobenes gilt nicht mehr"] = function()
    local ns = load()
    local w = world({ steps = stepWith("complete", 95183), inLog = { [95424] = true, [95425] = true } })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:Refresh()
    ns.QuestService:Defer(95183)
    w.guideKey = "G2"
    ns.QuestService:Refresh()
    T.eq(#ns.QuestService.presteps, 1)
  end,
  -- /rui testkarte: Wartekarte ohne passende Quest ansehen (Aussehen, Umbruch, Knöpfe)
  ["Testkarte: Stufe 1 nichts fertig, Stufe 2 eine Vorquest fertig, Stufe 3 aus – übersteht Refresh"] = function()
    local ns = loadDev()
    local w = world({ steps = {} })
    ns.QuestService:SetDeps(w.deps)
    T.eq(ns.QuestService:CycleSample(1453), 1)
    local p = ns.QuestService.presteps[1]
    T.eq(p.kind, "wait"); T.eq(p.sample, true)
    T.eq(p.missingName, "Step Eins: Stein")
    T.eq(#p.waitFor, 2); T.eq(p.waitFor[1].name, "Macht gibt recht"); T.eq(p.waitFor[2].name, "Unwürdig Feldherr")
    T.eq(p.waitFor[1].finisher.name, "Clugfist"); T.eq(p.waitFor[1].finisher.uiMap, 1453)
    T.eq(p.starter.name, "Hamur"); T.eq(p.starter.uiMap, 1453)
    T.eq(p.waitFor[2].ready, false); T.eq(p.goal, nil)
    ns.QuestService:Refresh()
    T.eq(ns.QuestService.presteps[1].sample, true, "bleibt bei Refresh")
    T.eq(ns.QuestService:CycleSample(1453), 2)
    p = ns.QuestService.presteps[1]
    T.eq(p.waitFor[2].ready, true); T.truthy(p.goal)
    T.eq(ns.QuestService:CycleSample(1453), 0)
    T.eq(#ns.QuestService.presteps, 0)
  end,

  ["Testkarte: Hinführen zeigt den Pfeil in die Nähe, Später annehmen blendet sie aus"] = function()
    local ns = loadDev()
    local w = world({ steps = {} })
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:CycleSample(1453)
    ns.QuestService:CycleSample(1453)
    local id = ns.QuestService.presteps[1].questId
    ns.QuestService:Guide(id)
    local t = ns.QuestService:GetNavTarget()
    T.eq(t.text, "Clugfist"); T.eq(t.instance, 0); T.truthy(t.wx > 0, "neben dem Spieler (0, 0)")
    ns.QuestService:Defer(id)
    T.eq(#ns.QuestService.presteps, 0)
    T.eq(#w.skippedTasks, 0, "nichts in RestedXP abgehakt")
    -- erneut aufrufen zeigt sie wieder
    ns.QuestService:CycleSample(1453)
    T.eq(#ns.QuestService.presteps, 0, "Stufe 0 = aus")
    ns.QuestService:CycleSample(1453)
    T.eq(ns.QuestService.presteps[1].sample, true)
    T.eq(ns.QuestService.presteps[1].guided, false)
  end,

  ["Testkarte neben echter Karte: Testkarte zuerst"] = function()
    local ns = loadDev()
    local w = world()
    ns.QuestService:SetDeps(w.deps)
    ns.QuestService:CycleSample(1453)
    T.eq(#ns.QuestService.presteps, 2)
    T.eq(ns.QuestService.presteps[1].sample, true)
    T.eq(ns.QuestService.presteps[2].questId, 1301)
  end,
  ["Testkarte: Befehl deutsch und englisch, Meldung im Chat; ohne Quest-Check nur ein Hinweis"] = function()
    local ns = loadDev()
    local said = {}
    local oldPrint = _G.print
    _G.print = function(msg) said[#said + 1] = msg end
    ns.DevCommands.testkarte()
    ns.QuestService:SetDeps(world({ steps = {} }).deps)
    ns.DevCommands.testcard()
    _G.print = oldPrint
    T.truthy(said[1]:find("Quest-Check", 1, true), said[1])
    T.truthy(said[2]:find("Testkarte an", 1, true), said[2])
    T.eq(ns.QuestService.presteps[1].sample, true)
  end,

  ["ohne Dev-Datei: keine Testkarte, kein Befehl"] = function()
    local ns = load()
    T.eq(ns.QuestService.CycleSample, nil)
    T.eq(ns.DevCommands, nil)
  end,
}
