local function load()
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/UI/ViewModel.lua", ns)
  return ns.ViewModel
end

local function task(done) return { kind = "accept", text = "t", completed = done or false, skipped = false } end

local function step(index, opts)
  opts = opts or {}
  local tasks = {}
  for i = 1, (opts.tasks or 1) do tasks[i] = task(opts.done) end
  return { index = index, sticky = opts.sticky or false, tasks = tasks, npc = opts.npc, location = opts.location }
end

local guide = { displayName = "32-33 Hillsbrad/Arathi", stepCount = 48, isEmpty = false }

return {
  ["ohne Guide ist state noguide"] = function()
    local vm = load().Build(nil, {}, nil, {})
    T.eq(vm.state, "noguide")
    T.eq(vm.main, nil)
  end,

  ["leerer Guide ist ebenfalls noguide"] = function()
    local vm = load().Build({ displayName = "x", stepCount = 0, isEmpty = true }, {}, nil, {})
    T.eq(vm.state, "noguide")
  end,

  ["Guide ohne aktive Schritte ist noguide-frei aber ohne main"] = function()
    local vm = load().Build(guide, {}, 3, {})
    T.eq(vm.state, "ok")
    T.eq(vm.main, nil)
  end,

  ["main ist der aktuelle Schritt, sticky mit offener Aufgabe in side"] = function()
    local vm = load().Build(guide, { step(2, { sticky = true }), step(3) }, 3, {})
    T.eq(vm.main.index, 3)
    T.eq(#vm.side, 1)
    T.eq(vm.side[1].index, 2)
  end,

  ["komplett erledigter Sticky-Schritt fällt aus side"] = function()
    local vm = load().Build(guide, { step(2, { sticky = true, done = true }), step(3) }, 3, {})
    T.eq(#vm.side, 0)
  end,

  ["ohne passenden currentIndex wird der höchste aktive Schritt main"] = function()
    local vm = load().Build(guide, { step(2, { sticky = true }), step(5) }, 9, {})
    T.eq(vm.main.index, 5)
    T.eq(vm.side[1].index, 2)
  end,

  ["next hat höchstens 3 Einträge"] = function()
    local up = { step(4), step(5), step(6), step(7), step(8) }
    local vm = load().Build(guide, { step(3) }, 3, up)
    T.eq(#vm.next, 3)
    T.eq(vm.next[1].index, 4)
  end,

  -- Spieltest: am letzten Schritt (94/94) zeigte die Hauptkarte einen übrig gebliebenen Nebenbei-Schritt,
  -- der Knopf blieb „Weiter“ und RestedXP ging nicht weiter. Maßgeblich ist der aktuelle Schritt
  ["atLast: aktueller Schritt ist der letzte, auch wenn die Karte einen früheren zeigt"] = function()
    local g = { displayName = "35-37 Desolace", stepCount = 94 }
    T.eq(load().Build(g, { step(91) }, 94, {}).atLast, true)
    T.eq(load().Build(g, { step(93) }, 93, {}).atLast, false)
    T.eq(load().Build(g, { step(94) }, 94, {}, { preview = step(94) }).atLast, nil, "Vorschau")
  end,

  ["Fertiger Guide hält am Ende: „Guide abgeschlossen“, Knopf wird „Nächster Guide“"] = function()
    local g = { displayName = "45-46 Tanaris", stepCount = 52, isEmpty = false, heldAtEnd = true }
    local vm = load().Build(g, { step(48) }, 48, {})
    T.eq(vm.stepLabel, "Guide abgeschlossen"); T.eq(vm.atLast, true); T.eq(vm.progress, 1)
  end,

  -- Nutzerwunsch (wie Zygor): fertiger Guide zeigt eine Abschlusskarte statt des letzten Schritts
  ["Abschlusskarte statt Schritt: Guide und nächster Guide, kein „Danach“"] = function()
    local g = { displayName = "45-46 Tanaris", stepCount = 48, isEmpty = false, heldAtEnd = true,
      nextTitle = "46-47 Feralas" }
    local vm = load().Build(g, { step(48) }, 48, { step(49) })
    T.eq(vm.finished.title, "45-46 Tanaris"); T.eq(vm.finished.nextTitle, "46-47 Feralas")
    T.eq(vm.main, nil); T.eq(#vm.next, 0)
    T.eq(load().Build(g, { step(48) }, 48, {}, { preview = step(40) }).finished, nil, "Vorschau zeigt den Schritt")
  end,

  ["Abschluss mittig: halber freier Platz oben, ohne Platz nichts"] = function()
    local VM = load()
    T.eq(VM.CenterPad(400, 200), 100)
    T.eq(VM.CenterPad(401, 200), 100, "ganze Pixel")
    T.eq(VM.CenterPad(200, 200), 0, "passt genau")
    T.eq(VM.CenterPad(150, 200), 0, "zu wenig Platz: scrollt")
    T.eq(VM.CenterPad(nil, 200), 0)
  end,

  ["stepLabel und progress"] = function()
    local vm = load().Build(guide, { step(3) }, 3, {})
    T.eq(vm.stepLabel, "Schritt 3 von 48")
    T.near(vm.progress, 3 / 48)
    T.eq(vm.title, "32-33 Hillsbrad/Arathi")
  end,






  ["nextCount begrenzt Danach"] = function()
    local up = { step(4), step(5), step(6), step(7), step(8) }
    T.eq(#load().Build(guide, { step(3) }, 3, up, { nextCount = 1 }).next, 1)
    T.eq(#load().Build(guide, { step(3) }, 3, up, { nextCount = 0 }).next, 0)
  end,

  ["showSide=false leert Nebenbei"] = function()
    local vm = load().Build(guide, { step(2, { sticky = true }), step(3) }, 3, {}, { showSide = false })
    T.eq(#vm.side, 0)
    T.eq(vm.main.index, 3)
  end,

  ["automatische Höhe wächst bis maxHeight"] = function()
    local VM = load()
    local h, s = VM.WindowHeight(100, { top = 71, footer = 44, maxHeight = 620 })
    T.eq(h, 215); T.eq(s, 100)
    h, s = VM.WindowHeight(900, { top = 71, footer = 44, maxHeight = 620 })
    T.eq(h, 620); T.eq(s, 505)
  end,

  ["feste Höhe ignoriert Inhalt"] = function()
    local VM = load()
    local h, s = VM.WindowHeight(100, { top = 71, footer = 44, fixedHeight = 400, maxHeight = 620 })
    T.eq(h, 400); T.eq(s, 285)
    h, s = VM.WindowHeight(900, { top = 71, footer = 44, fixedHeight = 400, maxHeight = 620 })
    T.eq(h, 400); T.eq(s, 285)
  end,

  -- Spieltest: mit „Danach“ unter dem Fenster blieb bei kurzen Schritten unten leerer Platz →
  -- feste Höhe ist dann nur die Obergrenze
  ["feste Höhe mit fit: höchstens so hoch, kürzer bei wenig Inhalt"] = function()
    local VM = load()
    local h, s = VM.WindowHeight(100, { top = 8, footer = 8, fixedHeight = 400, maxHeight = 620, fit = true })
    T.eq(h, 116); T.eq(s, 100)
    h, s = VM.WindowHeight(900, { top = 8, footer = 8, fixedHeight = 400, maxHeight = 620, fit = true })
    T.eq(h, 400); T.eq(s, 384)
  end,

  ["feste Höhe nie unter 220"] = function()
    local h = load().WindowHeight(100, { top = 71, footer = 44, fixedHeight = 150, maxHeight = 620 })
    T.eq(h, 220)
  end,

  ["VM in Vorschau zeigt Vorschau-Schritt, kein Nebenbei"] = function()
    local preview = step(12)
    local vm = load().Build(guide, { step(2, { sticky = true }), step(14) }, 14, { step(13) }, { preview = preview })
    T.eq(vm.isPreview, true)
    T.eq(vm.main.index, 12)
    T.eq(#vm.side, 0)
    T.eq(vm.next[1].index, 13)
    T.eq(vm.stepLabel, "Schritt 12 von 48")
  end,

  ["TopLeft-Position rechnet die Fensterskalierung ein"] = function()
    local VM = load()
    local x, y = VM.TopLeftOffset(100, 400, 768, 1)
    T.eq(x, 100); T.near(y, -368)
    x, y = VM.TopLeftOffset(100, 400, 768, 1.25)
    T.eq(x, 100); T.near(y, 400 - 768 / 1.25)
  end,

  ["Ruhestein-Hinweis formatiert, nil ohne Abklingzeit oder Schritt"] = function()
    local VM = load()
    T.eq(VM.HearthHint(372, 18), "Ruhestein in 6:12 bereit – Schritt 18 nutzt ihn")
    T.eq(VM.HearthHint(40, 5), "Ruhestein in 0:40 bereit – Schritt 5 nutzt ihn")
    T.eq(VM.HearthHint(0, 5), nil)
    T.eq(VM.HearthHint(nil, 5), nil)
    T.eq(VM.HearthHint(100, nil), nil)
  end,

  -- TouchyCat (Riverglades II): genau sagen, was zu tun ist und wo – aufgebaut wie ein kleiner Schritt
  -- (Symbole wie die Aufgaben im Schritt, je Abgabe-NPC eine Gruppe, Status rechts)
  ["Wartekarte: Kopf, Questname, Gruppen je Abgabe-NPC mit Status, danach annehmen"] = function()
    local VM = load()
    local zones = { [1453] = "Flusslande", [1454] = "Durotar" }
    local clug = { kind = "npc", name = "Clugfist", uiMap = 1453 }
    local r = VM.PrestepLines({
      kind = "wait", missingName = "Step Eins: Stein", quest = { name = "Step Eins: Stein" },
      starter = { kind = "npc", name = "Hamur", uiMap = 1453 }, location = { wx = 1 },
      waitFor = {
        { name = "Macht gibt recht", ready = false, finisher = clug, location = { wx = 2 } },
        { name = "Anderswo", ready = false, finisher = { kind = "npc", name = "Thrall", uiMap = 1454 } },
        { name = "Unwürdig Feldherr", ready = true, finisher = clug, location = { wx = 2 } },
      },
    }, "Flusslande", function(m) return zones[m] end)
    T.eq(r.wait, true)
    T.eq(r.kicker, "Noch nicht verfügbar")
    T.eq(r.title, "Step Eins: Stein")
    T.eq(#r.groups, 3)
    local g1 = r.groups[1]
    T.eq(g1.head, "Zuerst abgeben bei Clugfist in Flusslande")
    T.eq(#g1.items, 2, "beide Quests für Clugfist in einer Gruppe")
    T.eq(g1.items[1].name, "Macht gibt recht"); T.eq(g1.items[1].badge, "turnin"); T.eq(g1.items[1].badgeTone, "muted")
    T.eq(g1.items[1].status, "offen"); T.eq(g1.items[1].statusTone, "muted")
    T.eq(g1.items[2].name, "Unwürdig Feldherr"); T.eq(g1.items[2].badge, "done"); T.eq(g1.items[2].badgeTone, nil)
    T.eq(g1.items[2].status, "fertig"); T.eq(g1.items[2].statusTone, "turnin")
    T.eq(r.groups[2].head, "Zuerst abgeben bei Thrall in Durotar")
    T.eq(r.groups[2].items[1].name, "Anderswo")
    local g3 = r.groups[3]
    T.eq(g3.head, "Danach annehmen bei Hamur in Flusslande")
    T.eq(#g3.items, 1); T.eq(g3.items[1].name, "Step Eins: Stein"); T.eq(g3.items[1].badge, "accept")
    T.eq(g3.items[1].status, nil)
  end,

  ["Wartekarte ohne bekannten Abnehmer, Ort und Zone: Gruppen ohne Ort"] = function()
    local VM = load()
    local r = VM.PrestepLines({
      kind = "wait", missingName = "X", quest = { name = "X" },
      waitFor = { { name = "A", ready = false }, { name = "B", ready = true, finisher = { kind = "object", name = "Kiste" } } },
    }, nil, function() return nil end)
    T.eq(r.groups[1].head, "Zuerst abgeben"); T.eq(r.groups[1].items[1].name, "A")
    T.eq(r.groups[2].head, "Zuerst abgeben bei Kiste"); T.eq(r.groups[2].items[1].status, "fertig")
    T.eq(r.groups[3].head, "Danach annehmen")
  end,

  ["Knöpfe der Vorschritt-Karte: normal, Hinweis-Quest, Wartekarte"] = function()
    local VM = load()
    local b = VM.PrestepButtons({ location = { wx = 1 } })
    T.eq(b.guide, true); T.eq(b.guideLabel, "PRESTEP_GUIDE"); T.eq(b.guidePrimary, true)
    T.eq(b.second, "PRESTEP_SKIP"); T.eq(b.secondPrimary, false); T.eq(b.secondLink, false)
    b = VM.PrestepButtons({ location = { wx = 1 }, guided = true })
    T.eq(b.guideLabel, "PRESTEP_UNGUIDE"); T.eq(b.guidePrimary, false)
    b = VM.PrestepButtons({ location = { wx = 1 }, breadcrumb = 1302 })
    T.eq(b.guidePrimary, false); T.eq(b.secondPrimary, true)
    T.eq(VM.PrestepButtons({}).guide, false)
    -- Wartekarte: Hinführen nur zum Abnehmer einer fertigen Vorquest; „Später annehmen“ als leise Textaktion
    b = VM.PrestepButtons({ kind = "wait", location = { wx = 1 } })
    T.eq(b.guide, false); T.eq(b.second, "PRESTEP_LATER"); T.eq(b.secondLink, true)
    b = VM.PrestepButtons({ kind = "wait", location = { wx = 1 }, goal = { location = { wx = 2 } } })
    T.eq(b.guide, true); T.eq(b.guidePrimary, true); T.eq(b.secondLink, true)
    b = VM.PrestepButtons({ kind = "wait", goal = { location = { wx = 2 } }, guided = true })
    T.eq(b.guideLabel, "PRESTEP_UNGUIDE"); T.eq(b.guidePrimary, false)
  end,

  ["Wartekarte: Texte in beiden Sprachen"] = function()
    load()
    _G.GetLocale = function() return "enUS" end
    local ns = {}
    T.loadAddonFile("RestedUI/Locale.lua", ns)
    T.eq(ns.L.PRESTEP_LATER, "Accept later")
    T.eq(ns.L.PRESTEP_WAIT, "Not available yet")
    T.eq(ns.L.PRESTEP_WAIT_TURNIN_AT, "Turn in first to %s")
    T.eq(ns.L.PRESTEP_WAIT_ACCEPT_AT, "Then accept from %s")
    T.eq(ns.L.PRESTEP_WAIT_OPEN, "to do"); T.eq(ns.L.PRESTEP_WAIT_READY, "ready")
    T.eq(ns.L.PRESTEP_WAIT_PLACE, "%s in %s")
  end,
  ["Vorschritt-Zeilen mit Ort, Bewertung und Folgequests"] = function()
    local VM = load()
    local r = VM.PrestepLines({
      missingName = "James Hyal", quest = { name = "James Hyal" }, chainNames = { "James Hyal" },
      starter = { name = "Connor Rivers" }, location = { wx = 1 }, worth = true, minutes = 2.2, xp = 5450,
      followCount = 1,
    }, "Sturmwind")
    T.eq(r.title, "Quest fehlt: James Hyal")
    T.eq(r.lines[1], "Annehmen bei Connor Rivers (Sturmwind)")
    T.eq(r.lines[2], "Lohnt sich: ~5450 XP, Umweg ~3 min")
    T.eq(r.lines[3], "Schaltet 1 weitere Quests in diesem Guide frei")
    T.eq(r.worth, true)
  end,

  -- Wowhead 1301: optionale Hinweis-Quest → statt XP-Bewertung „nicht nötig“, keine Folgequests
  ["Vorschritt für Brotkrumen-Quest: optional, nicht nötig"] = function()
    local VM = load()
    local r = VM.PrestepLines({
      missingName = "James Hyal", quest = { name = "James Hyal" }, chainNames = { "James Hyal" },
      starter = { name = "Connor Rivers" }, location = { wx = 1 }, worth = true, minutes = 2.2, xp = 5450,
      followCount = 1, breadcrumb = 1302, breadcrumbName = "James Hyal",
    }, "Sturmwind")
    T.eq(r.title, "Optionale Hinweis-Quest: James Hyal")
    T.eq(r.verdict, "Nicht nötig – die Folgequest „James Hyal“ gibt es auch ohne sie.")
    T.eq(r.verdictTone, "muted")
    T.eq(r.worth, false, "Überspringen ist die Empfehlung")
    T.eq(r.follow, nil); T.eq(r.basis, nil)
    T.eq(r.lines[1], "Annehmen bei Connor Rivers (Sturmwind)")
  end,

  ["Vorschritt ohne Ort und mit Kette, zu teuer, nur Zeit"] = function()
    local VM = load()
    local r = VM.PrestepLines({
      missingName = "C", quest = { name = "A" }, chainNames = { "A", "B", "C" },
      starter = { name = "Brief" }, worth = false, minutes = 9.5, xp = 300, followCount = 0,
    }, nil)
    T.eq(r.lines[1], "Ort unbekannt (Brief)")
    -- Teil 7: Questgeber aus Guides ohne Namen (nur Ort) → „Annehmen in Zone“ statt „bei ?“
    local nn = VM.PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { kind = "npc" }, location = {}, followCount = 0 }, "Sturmwind")
    T.eq(nn.where, "Annehmen in Sturmwind")
    T.eq(r.lines[2], "Vorher nötig: A, B")
    T.eq(r.lines[3], "Umweg ~10 min für ~300 XP – lieber überspringen")
    local t = VM.PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { name = "N" }, location = {}, timeOnly = true, worth = true, minutes = 1, followCount = 0 }, "Zone")
    T.eq(t.lines[2], "Umweg ~1 min (ohne XP-Daten)")
  end,

  ["Vorschritt auf anderem Kontinent nennt das"] = function()
    local r = load().PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { name = "N" }, location = {}, otherContinent = true, followCount = 0 }, "Sturmwind")
    T.eq(r.lines[2], "Ziel auf anderem Kontinent")
  end,

  -- Teil 6: Karte zeigt Ort, Bewertung (farbig) und Freischaltung getrennt
  ["Vorschritt-Zeilen getrennt: Ort, Kette, Bewertung mit Ton, Folgequests"] = function()
    local VM = load()
    local r = VM.PrestepLines({ missingName = "C", quest = { name = "A" }, chainNames = { "A", "B", "C" },
      starter = { name = "Connor" }, location = {}, worth = false, minutes = 13.2, xp = 690, followCount = 2 }, "Sturmwind")
    T.eq(r.where, "Annehmen bei Connor (Sturmwind)")
    T.eq(r.chain, "Vorher nötig: A, B")
    T.eq(r.verdict, "Umweg ~14 min für ~690 XP – lieber überspringen")
    T.eq(r.verdictTone, "warn")
    T.eq(r.follow, "Schaltet 2 weitere Quests in diesem Guide frei")
    -- Folgequests in den nächsten Guides getrennt genannt
    local base = { missingName = "C", quest = { name = "A" }, chainNames = { "C" }, starter = { name = "N" },
      location = {} }
    base.followCount, base.followLater = 2, 3
    T.eq(VM.PrestepLines(base, "Z").follow, "Schaltet 2 weitere Quests in diesem Guide frei (+3 in den nächsten Guides)")
    base.followCount, base.followLater = 0, 4
    T.eq(VM.PrestepLines(base, "Z").follow, "Schaltet 4 Quests in den nächsten Guides frei")
    local w = VM.PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { name = "N" }, location = {}, worth = true, minutes = 1, xp = 50, followCount = 0 }, "Z")
    T.eq(w.verdictTone, "turnin"); T.eq(w.chain, nil); T.eq(w.follow, nil)
    local n = VM.PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { name = "N" }, location = {}, followCount = 0 }, "Z")
    T.eq(n.verdict, nil); T.eq(n.verdictTone, nil)
    local t = VM.PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { name = "N" }, location = {}, timeOnly = true, minutes = 1, followCount = 0 }, "Z")
    T.eq(t.verdictTone, "muted")
    -- Teil 7: ohne Questie dezenter Hinweis, was Questie genauer machen würde
    local nq = VM.PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { name = "N" }, location = {}, timeOnly = true, minutes = 1, followCount = 0, noQuestie = true }, "Z")
    T.eq(nq.basis, "Mit Questie oder QuestieDB: Bewertung nach XP und Vorquest-Ketten")
    T.eq(t.basis, nil, "mit Questie (nur ohne XP-Daten) kein Hinweis")
  end,

  ["Kartenkacheln aus der Kartenebene"] = function()
    local t = load().MapTiles({ layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 })
    T.eq(t.cols, 4); T.eq(t.rows, 3); T.eq(t.tileW, 256); T.eq(t.layerW, 1002)
    T.eq(load().MapTiles(nil), nil)
  end,

  ["Kartenausschnitt zentriert das Ziel"] = function()
    -- Rückgabe = SetPoint-Versatz in WoW-Richtung: x nach rechts, y nach OBEN positiv
    -- (Fehler im Spiel: Karte hing 277 px unter dem Ausschnitt)
    local s, x, y = load().FitViewport(1000, 500, 300, 100, { { x = 0.5, y = 0.5 } }, 10, 0.3)
    T.near(s, 1); T.near(x, -350); T.near(y, 200)
  end,

  ["Kartenausschnitt bleibt oben und unten am Kartenrand stehen"] = function()
    local VM = load()
    local _, _, y = VM.FitViewport(1000, 500, 300, 100, { { x = 0.5, y = 0.01 } }, 10, 0.3)
    T.near(y, 0, nil, "oben")
    _, _, y = VM.FitViewport(1000, 500, 300, 100, { { x = 0.5, y = 0.99 } }, 10, 0.3)
    T.near(y, 400, nil, "unten")
  end,

  ["Kartenausschnitt bleibt am Kartenrand stehen"] = function()
    local VM = load()
    local _, x = VM.FitViewport(1000, 500, 300, 100, { { x = 0.02, y = 0.5 } }, 10, 0.3)
    T.near(x, 0, nil, "links")
    _, x = VM.FitViewport(1000, 500, 300, 100, { { x = 0.99, y = 0.5 } }, 10, 0.3)
    T.near(x, -700, nil, "rechts")
    local s = VM.FitViewport(1000, 500, 300, 400, { { x = 0.5, y = 0.5 } }, 10, 0.9)
    T.truthy(500 * s >= 400, "Karte füllt die Höhe")
  end,

  -- Teil 6: Routenkarte
  ["CommonMap: kleinste gemeinsame Karte von Spieler und Ziel"] = function()
    local VM = load()
    T.eq(VM.CommonMap({ 1437, 1415, 947 }, { 1424, 1415, 947 }), 1415)
    T.eq(VM.CommonMap({ 1437, 1415, 947 }, { 1437, 1415, 947 }), 1437)
    T.eq(VM.CommonMap({ 1437, 1415, 947 }, { 1439, 1414, 947 }), 947)
    T.eq(VM.CommonMap({ 1 }, { 2 }), nil)
    T.eq(VM.CommonMap(nil, { 2 }), nil)
  end,

  ["FitViewport: alle Punkte mit Rand im Bild, Mitte zwischen den Punkten"] = function()
    local VM = load()
    local pts = { { x = 0.2, y = 0.5 }, { x = 0.6, y = 0.5 } }
    local s, ox, oy = VM.FitViewport(1000, 500, 300, 100, pts, 10, 0.3)
    T.near(s, 0.7)
    for _, p in ipairs(pts) do
      local px, py = p.x * 1000 * s + ox, p.y * 500 * s - oy
      T.truthy(px >= 10 - 1e-6 and px <= 290 + 1e-6, "x im Bild " .. px)
      T.truthy(py >= 0 and py <= 100, "y im Bild " .. py)
    end
    T.near(0.4 * 1000 * s + ox, 150, nil, "mittig")
  end,

  ["FitViewport: ein Punkt mittig, weit verteilt nie kleiner als die Karte"] = function()
    local VM = load()
    local s1, x1, y1 = VM.FitViewport(1000, 500, 300, 100, { { x = 0.5, y = 0.5 } }, 10, 0.3)
    T.near(s1, 1); T.near(x1, -350); T.near(y1, 200)
    local s = VM.FitViewport(1000, 500, 300, 100, { { x = 0.01, y = 0.01 }, { x = 0.99, y = 0.99 } }, 10, 0.3)
    T.truthy(1000 * s >= 300 - 1e-6 and 500 * s >= 100 - 1e-6, "Karte füllt den Ausschnitt")
    T.eq(VM.FitViewport(1000, 500, 300, 100, {}, 10, 0.3), nil)
  end,

  -- Spieltest: „Der vermisste Diplomat“ sechsmal hintereinander; Bewertung ohne Begründung
  ["Vorschritt: gleiche Kettennamen zusammengefasst, Grundlage der Bewertung genannt"] = function()
    local VM = load()
    local n = "Der vermisste Diplomat"
    local r = VM.PrestepLines({ missingName = n, quest = { name = n }, chainNames = { n, n, n, n, n, n, n },
      starter = { name = "Backus" }, location = {}, worth = false, minutes = 28, travelMin = 10, questMin = 18,
      questCount = 6, rate = 1100, xp = 7970, followCount = 0 }, "Dämmerwald")
    T.eq(r.chain, "Vorher nötig: Der vermisste Diplomat (6 Teile)")
    T.eq(r.basis, "Weg ~10 min + 6 Quests ~18 min · ~285 XP/min, dein Tempo ~1100 XP/min")
    local m = VM.PrestepLines({ missingName = "C", quest = { name = "A" }, chainNames = { "A", "A", "B", "C" },
      starter = { name = "N" }, location = {}, followCount = 0 }, "Z")
    T.eq(m.chain, "Vorher nötig: A (2 Teile), B")
    T.eq(m.basis, nil, "ohne Bewertung keine Grundlage")
    -- häufigster Fall: eine fehlende Quest – Einzahl (Review: „+ 1 Quests“)
    local one = VM.PrestepLines({ missingName = "X", quest = { name = "X" }, chainNames = { "X" },
      starter = { name = "N" }, location = {}, worth = true, minutes = 5, travelMin = 2, questMin = 3,
      questCount = 1, rate = 100, xp = 1000, followCount = 0 }, "Z")
    T.eq(one.basis, "Weg ~2 min + 1 Quest ~3 min · ~200 XP/min, dein Tempo ~100 XP/min")
  end,

  -- Spieltest: Tooltips auf der Karte wie bei Zygor/RestedXP
  -- Teil A: Reiseplan im Tooltip des Zielrings (wie Zygors Reiseplanung)
  ["Reiseplan: nummeriert, aktuelle Etappe markiert, Zeiten"] = function()
    local VM = load()
    local legs = {
      { kind = "walk", from = { wx = 0, wy = 0, instance = 0 },
        to = { wx = 70, wy = 0, instance = 0, name = "Menethil Harbor, Wetlands" } },
      { kind = "ship", sec = 240, from = { wx = 70, wy = 0, instance = 0, name = "Menethil Harbor" },
        to = { wx = 0, wy = 0, instance = 1, name = "Auberdine" } },
      { kind = "walk", from = { wx = 0, wy = 0, instance = 1 }, to = { wx = 140, wy = 0, instance = 1 } },
    }
    local plan = VM.RoutePlan(legs, 2, 7)
    T.eq(#plan, 3)
    T.eq(plan[1].text, "1 Zu Fuß nach Menethil Harbor · 10 s")
    T.eq(plan[2].current, true); T.eq(plan[2].kind, "ship")
    T.eq(plan[2].text, "2 Nimm das Schiff nach Auberdine · 4:00")
    T.eq(plan[1].current, false)
    T.eq(plan[3].text, "3 Zu Fuß zum Ziel · 20 s")
    T.eq(#VM.RoutePlan({ legs[1] }, 1, 7), 0)
    T.eq(#VM.RoutePlan(nil, 1, 7), 0)
  end,

  -- Spieltest: Kartentipp späterer Schritte zeigte „Lädt …“ – RestedXP füllt diese Texte erst, wenn der
  -- Schritt dran ist → Platzhalter weglassen (Ziel, Wegpunkt, zusammengelegter Punkt)
  ["Kartentipps lassen noch nicht geladene Aufgaben weg"] = function()
    local VM = load()
    local tasks = { { text = "Tötet Schmetterschwänze", kind = "kill" }, { text = "Lädt …", kind = "loot", loading = true } }
    local _, lines = VM.PinTip("target", { tasks = tasks })
    T.eq(#lines, 1); T.eq(lines[1].text, "Tötet Schmetterschwänze")
    _, lines = VM.PinTip("waypoint", { text = "Schmetterschwanz", tasks = tasks })
    local n = 0
    for _, l in ipairs(lines) do if l.text == "Lädt …" then n = n + 1 end end
    T.eq(n, 0, "Wegpunkt")
    _, lines = VM.PinTip("group", { steps = { { step = 41, data = { title = "X", tasks = tasks } } } })
    T.eq(#lines, 2, "Kopfzeile + eine Aufgabe")
  end,

  ["TargetInfo lässt noch nicht geladene Aufgaben weg"] = function()
    local VM = load()
    local _, tasks = VM.TargetInfo(nil, { title = "X", tasks = {
      { text = "Lädt …", kind = "loot", loading = true }, { text = "Tötet A", kind = "kill" } } })
    T.eq(#tasks, 1); T.eq(tasks[1].text, "Tötet A")
  end,

  ["Ziel-Tooltip: Reiseplan nach den Aufgaben, aktuelle Etappe in Gold"] = function()
    local VM = load()
    local _, lines = VM.PinTip("target", { tasks = { { text = "Sprich mit X", kind = "talk" } }, hint = "Flieg nach Y",
      plan = { { text = "1 Zu Fuß nach A", kind = "goto", current = true }, { text = "2 Flieg nach B", kind = "fly" } } })
    T.eq(#lines, 4)
    T.eq(lines[2].text, "1 Zu Fuß nach A"); T.eq(lines[2].color, "gold")
    T.eq(lines[3].color, nil)
    -- Review: Fußabschnitte haben schon ein goldenes Symbol → aktuelle Etappe auch am Text erkennbar
    T.eq(lines[2].textColor, "gold"); T.eq(lines[3].textColor, nil)
    T.eq(lines[4].text, "Flieg nach Y")
  end,

  -- Teil A: an der Anlegestelle sagen, wo es weitergeht (Klick öffnet die Karte dort)
  ["PinTip: Anlegestelle über Kontinente nennt das Ziel, Ankunft nennt die Herkunft"] = function()
    local VM = load()
    local t, lines = VM.PinTip("ship", { from = { name = "Auberdine" }, to = { name = "Menethil Harbor" },
      next = "Östliche Königreiche" })
    T.eq(t, "Anlegestelle: Auberdine")
    T.eq(#lines, 2)
    T.eq(lines[2].text, "Weiter auf Östliche Königreiche · Klick öffnet die Karte")
    local at = VM.PinTip("arrival", { by = "ship", from = { name = "Auberdine, Darkshore" } })
    T.eq(at, "Ankunft aus Auberdine")
    local _, same = VM.PinTip("ship", { from = { name = "A" }, to = { name = "B" } })
    T.eq(#same, 1, "gleicher Kontinent: keine Weiter-Zeile")
  end,

  ["PinTip: Texte für Ziel, Flugmeister, Anlegestelle, Wegpunkt, Fundgebiet"] = function()
    local VM = load()
    -- Ziel wie bei Zygor: NPC als Titel, Aufgaben (mit Art fürs Symbol), Hinweis; Fußzeile in Metern
    local t, lines, foot = VM.PinTip("target", { title = "Vincent Hyal",
      tasks = { { text = "Talk to |cFF00FF25Vincent Hyal|r", kind = "talk" }, { text = "Turn in James Hyal", kind = "turnin" } },
      hint = "Flieg nach Southshore", dist = 7, eta = 1, unit = "m" })
    T.eq(t, "Vincent Hyal")
    T.eq(lines[1].text, "Talk to Vincent Hyal"); T.eq(lines[1].kind, "talk")
    T.eq(lines[2].kind, "turnin")
    T.eq(lines[3].text, "Flieg nach Southshore"); T.eq(lines[3].kind, "fly")
    T.eq(foot, "6 m · 1 s", "Meter wie der Pfeil (7 yd ~6 m), Zeit wie der Pfeil")
    local _, _, foot2 = VM.PinTip("target", { dist = 200, eta = 90, unit = "yd" })
    T.eq(foot2, "200 yd · 1:30")
    T.eq((VM.PinTip("target", {})), "Ziel")
    local ft, fl = VM.PinTip("fly", { from = { name = "Menethil Harbor, Wetlands" }, to = { name = "Southshore, Hillsbrad" } })
    T.eq(ft, "Flugmeister: Menethil Harbor"); T.eq(fl[1].text, "Flieg nach Southshore")
    local st, sl = VM.PinTip("ship", { from = { name = "Menethil Harbor" }, to = { name = "Theramore Isle" } })
    T.eq(st, "Anlegestelle: Menethil Harbor"); T.eq(sl[1].text, "Nimm das Schiff nach Theramore Isle")
    T.eq((VM.PinTip("waypoint", { text = "|cFFFFFFFFZum Gasthaus|r" })), "Zum Gasthaus")
    -- Spieltest: „Wegpunkt“ ohne Inhalt war unverständlich → Schritt, offene Aufgaben, Nummer
    local wt, wl, wf = VM.PinTip("waypoint", { title = "Syndikat", n = 2, total = 3,
      tasks = { { text = "Tötet |cFFFF5722Syndicate Thieves|r", kind = "kill" } } })
    T.eq(wt, "Syndikat"); T.eq(wl[1].text, "Tötet Syndicate Thieves"); T.eq(wl[1].kind, "kill")
    T.eq(wf, "Wegpunkt 2 von 3 dieses Schritts")
    local _, _, wf1 = VM.PinTip("waypoint", { title = "X", n = 1, total = 1 })
    T.eq(wf1, nil, "einzelner Punkt: keine Nummer")
    T.eq((VM.PinTip("waypoint", {})), "Wegpunkt")
    -- zusammengelegter Kartenpunkt (wie RestedXP; Spieltest: Schritte getrennt zeigen): je Schritt eine
    -- Kopfzeile „Schritt 86 · Titel“ (choice = Eintrag der Auswahlliste), darunter seine Aufgaben
    local gt, gl = VM.PinTip("group", { steps = {
      { step = 86, data = { title = "Kravel", tasks = { { text = "Sprich mit |cFFFFFFFFKravel|r", kind = "talk" },
                                                         { text = "Gib ab: Teile", kind = "turnin" } } } },
      { step = 90, data = { text = "Zum Gasthaus" } } } })
    T.eq(gt, "2 Schritte hier")
    T.eq(gl[1].header, true); T.eq(gl[1].text, "Schritt 86 · Kravel"); T.eq(gl[1].choice, "86  Gib ab: Teile")
    T.eq(gl[2].text, "Sprich mit Kravel"); T.eq(gl[2].kind, "talk"); T.eq(gl[3].kind, "turnin")
    T.eq(gl[4].header, true); T.eq(gl[4].text, "Schritt 90 · Zum Gasthaus"); T.eq(gl[4].choice, "90  Zum Gasthaus")
    T.eq(gl[5], nil, "ohne Aufgaben nur die Kopfzeile")
    T.eq((VM.PinTip("area", {})), "Questziele in diesem Gebiet")
    -- Spieltest: Fundgebiet nannte nicht, was dort zu tun ist → Aufgaben des Gebiets mit Symbol
    local at, al = VM.PinTip("area", { tasks = {
      { text = "Toeten |cFFFF5555Mountain Lions|r and |cFFFF5555Hulking Mountain Lions|r", kind = "kill" } } })
    T.eq(at, "Questziele in diesem Gebiet")
    T.eq(al[1].text, "Toeten Mountain Lions and Hulking Mountain Lions"); T.eq(al[1].kind, "kill")
    -- Farbe des Gebiets steht auch am Symbol im Tooltip (Spieltest: zwei Ziele unterscheiden)
    local _, cl = VM.PinTip("area", { tasks = { { text = "Berglöwe getötet: 1/8", kind = "kill", color = "areaPink" } } })
    T.eq(cl[1].color, "areaPink")
  end,

  -- Spieltest: „welche Aufgaben gehören zu welcher Quest“ → Farbe je Quest (gleich wie Karte) und
  -- Gruppen mit Questnamen in „Nebenbei“
  ["QuestColors: Farbe je Quest mit Fundgebiet-Aufgaben, in Reihenfolge"] = function()
    local VM = load()
    local c = VM.QuestColors({
      { tasks = { { kind = "complete", questId = 564 }, { kind = "complete", questId = 564 } } },
      { tasks = { { kind = "turnin", questId = 9 } } },
      { tasks = { { kind = "complete", questId = 505 } } },
    })
    T.eq(c[564], "areaRed"); T.eq(c[505], "areaBlue"); T.eq(c[9], nil, "Abgabe: keine Gebietsfarbe")
  end,

  ["SideGroups: Schritte derselben Quest unter einem Questnamen"] = function()
    local VM = load()
    local steps = {
      { index = 30, tasks = { { kind = "note", text = "Tötet Mountain Lions" }, { kind = "complete", questId = 564, text = "Berglöwe 6/8" } } },
      { index = 31, tasks = { { kind = "complete", questId = 564, text = "Titanischer 1/10" } } },
      { index = 32, tasks = { { kind = "complete", questId = 505, text = "Schleicher 0/12" } } },
      { index = 33, tasks = { { kind = "note", text = "Ereignis" } } },
      { index = 34, tasks = { { kind = "complete", questId = 505, text = "erledigt", completed = true } } },
    }
    local titles = { [564] = "Teure Bedrohung", [505] = "Auftragsmörder des Syndikats" }
    local g = VM.SideGroups(steps, function(id) return titles[id] end, { [564] = "warn", [505] = "areaPink" })
    T.eq(#g, 3)
    T.eq(g[1].title, "Teure Bedrohung"); T.eq(g[1].color, "warn"); T.eq(#g[1].items, 3)
    T.eq(g[1].items[1].text, "Tötet Mountain Lions"); T.eq(g[1].items[3].stepIndex, 31)
    T.eq(g[2].title, "Auftragsmörder des Syndikats"); T.eq(#g[2].items, 1)
    T.eq(g[3].title, nil, "ohne Quest: keine Überschrift"); T.eq(g[3].items[1].text, "Ereignis")
  end,

  -- Fehlklick zurücknehmbar: in „Nebenbei“ abgehakte Aufgaben bleiben bis zum Schrittwechsel stehen
  ["SideGroups: keep hält abgehakte Aufgaben in der Liste"] = function()
    local VM = load()
    local a = { kind = "complete", questId = 564, text = "Berglöwe 6/8", skipped = true }
    local b = { kind = "complete", questId = 564, text = "Titanischer 1/10" }
    local steps = { { index = 30, tasks = { a } }, { index = 31, tasks = { b } } }
    local g = VM.SideGroups(steps, nil, nil)
    T.eq(#g, 1); T.eq(#g[1].items, 1, "ohne keep: abgehakt fällt weg"); T.eq(g[1].items[1].task, b)
    g = VM.SideGroups(steps, nil, nil, { [a] = true })
    T.eq(#g[1].items, 2); T.eq(g[1].items[1].task, a); T.eq(g[1].items[2].task, b)
  end,

  -- Nutzer-Kommentar: „Nebenbei“ stand zu weit unten. Oben als schmale Leiste: eingeklappt nur die
  -- Questnamen, dazu die Aufgabe, zu der der Pfeil gerade führt; ohne Quest die erste Aufgabe
  ["SideCollapsed: eingeklappt Questnamen und Pfeil-Aufgabe, aufgeklappt alles, mit Anzahl"] = function()
    local VM = load()
    local groups = {
      { title = "Teure Bedrohung", items = { { text = "a", stepIndex = 30 }, { text = "b", stepIndex = 31 } } },
      { title = "Syndikat", items = { { text = "c", stepIndex = 32 }, { text = "d", stepIndex = 32 } } },
      { items = { { text = "e", stepIndex = 33 }, { text = "f", stepIndex = 34 } } },
    }
    local open, n = VM.SideCollapsed(groups, true, 32)
    T.eq(open, groups, "aufgeklappt: unverändert"); T.eq(n, 6)
    local c, n2 = VM.SideCollapsed(groups, false, 32)
    T.eq(n2, 6, "Anzahl zählt alle Aufgaben")
    T.eq(#c, 3)
    T.eq(c[1].title, "Teure Bedrohung"); T.eq(#c[1].items, 0, "nur der Questname")
    T.eq(#c[2].items, 1, "Pfeil-Schritt: nur seine erste Aufgabe"); T.eq(c[2].items[1].text, "c")
    T.eq(#c[3].items, 1, "ohne Quest: erste Aufgabe"); T.eq(c[3].items[1].text, "e")
    T.eq(#groups[1].items, 2, "Eingabe bleibt unverändert")
    local _, zero = VM.SideCollapsed({}, false, nil)
    T.eq(zero, 0)
  end,

  -- Spieltest: in Hillsbrad fehlten die Fundgebiete der Alterac-Quests (nur die eigene Zone wurde
  -- gesammelt). Zonen: die des Spielers und die der aktiven Schritte, jede einmal
  -- Spieltest: Pfeil führte zu einem festen Punkt, obwohl man schon zwischen den Gegnern stand.
  -- Im Questgebiet = nah an einem Fundort einer Quest des Zielschritts (gleicher Kontinent)
  ["InQuestArea: nah an einem Fundort der Quests des Schritts"] = function()
    local VM = load()
    local areas = { { wx = 100, wy = 100, instance = 0, questId = 505 },
                    { wx = 900, wy = 900, instance = 0, questId = 564 } }
    local me = { wx = 150, wy = 120, instance = 0 }
    T.eq(VM.InQuestArea(areas, { [505] = true }, me, 70), true)
    T.eq(VM.InQuestArea(areas, { [564] = true }, me, 70), false, "Fundort einer anderen Quest")
    T.eq(VM.InQuestArea(areas, { [505] = true }, { wx = 300, wy = 300, instance = 0 }, 70), false, "zu weit")
    T.eq(VM.InQuestArea(areas, { [505] = true }, { wx = 100, wy = 100, instance = 1 }, 70), false, "anderer Kontinent")
    T.eq(VM.InQuestArea(areas, {}, me, 70), false)
  end,

  ["AreaMaps: Spielerzone und Zonen der aktiven Schritte, ohne Doppelte"] = function()
    local VM = load()
    local maps = VM.AreaMaps(1424, { { location = { mapID = 1416 } }, { location = { mapID = 1424 } }, {},
                                     { location = { mapID = 1416 } } })
    T.eq(table.concat(maps, ","), "1424,1416")
    T.eq(table.concat(VM.AreaMaps(nil, { { location = { mapID = 1416 } } }), ","), "1416")
  end,

  ["AreaColor: je Aufgabe eine eigene Farbe, reihum"] = function()
    local VM = load()
    local seen = {}
    for i = 1, 5 do
      local c = VM.AreaColor(i)
      T.truthy(c and not seen[c], "Farbe " .. i .. " eindeutig")
      seen[c] = true
    end
    T.eq(VM.AreaColor(1), "areaRed", "Spieltest: Orange verschwand, Rosa/Türkis passten nicht zum Design")
    T.eq(VM.AreaColor(6), VM.AreaColor(1), "danach von vorn")
  end,

  -- Spieltest: am Pfeil fehlte, was zu tun ist (RestedXP/Zygor zeigen es). Gemeinsame Quelle für
  -- Pfeil und Kartentooltip: hingeführter Vorschritt vor dem aktiven Schritt
  -- Spieltest: der Pfeil folgt RestedXP und zeigt oft auf einen Nebenbei-Schritt (der Guide stellt sie
  -- vor den aktuellen) – das muss man sehen: „Nebenbei:“ über dem Pfeil, Markierung in der Liste
  ["SideTarget: Pfeilziel gehört zu einem Nebenbei-Schritt"] = function()
    local VM = load()
    local steps = { { index = 2, sticky = true }, { index = 5 } }
    T.eq(VM.SideTarget(steps, 2, 5), 2)
    T.eq(VM.SideTarget(steps, 5, 5), nil, "aktueller Schritt")
    T.eq(VM.SideTarget(steps, nil, 5), nil)
    T.eq(VM.SideTarget({ { index = 3 } }, 3, 5), nil, "kein Nebenbei-Schritt (z. B. Vorschritt)")
    T.eq(VM.ArrowGoal(nil, { { text = "Töte die Kurierin" } }, true), "Nebenbei: Töte die Kurierin")
    T.eq(VM.ArrowGoal(nil, {}, true), nil)
  end,

  -- Nutzer-Kommentar (cralor): im Fokus sagten Pille und Pfeil dasselbe → Pfeil-Zeile nur, wenn sie etwas
  -- anderes sagt (Nebenbei-Ziel, „Hin“, Weiterreise nach dem Flug)
  ["FocusGoal: Pfeil-Zeile im Fokus nur, wenn sie nicht schon in der Pille steht"] = function()
    local VM = load()
    T.eq(VM.FocusGoal("Tötet die Kolkar", "Tötet die |cffef5a4aKolkar|r"), nil, "gleich (Farbcodes egal)")
    T.eq(VM.FocusGoal("Nebenbei: Tötet die Kurierin", "Tötet die Kolkar"), "Nebenbei: Tötet die Kurierin")
    T.eq(VM.FocusGoal("Reparieren: Christi", "Tötet die Kolkar"), "Reparieren: Christi")
    T.eq(VM.FocusGoal("Sprecht mit Bibbly", nil), "Sprecht mit Bibbly", "ohne Pille")
    T.eq(VM.FocusGoal("", "x"), nil)
    T.eq(VM.FocusGoal(nil, "x"), nil)
  end,

  ["TargetInfo und ArrowGoal: Ziel für Pfeil und Kartentooltip"] = function()
    local VM = load()
    local step = { title = "Schritt", npc = { name = "Vincent Hyal" }, tasks = {
      { kind = "talk", text = "Talk to |cFF00FF25Vincent Hyal|r" },
      { kind = "turnin", text = "Turn in James Hyal", completed = true },
      { kind = "accept", text = "Accept James Hyal" } } }
    local title, tasks = VM.TargetInfo({}, step)
    T.eq(title, "Vincent Hyal")
    T.eq(#tasks, 2, "erledigte fallen weg"); T.eq(tasks[2].kind, "accept")
    T.eq(VM.ArrowGoal(title, tasks), "Talk to Vincent Hyal")
    -- hingeführter Vorschritt hat Vorrang
    local pt, ptasks = VM.TargetInfo({ { guided = true, location = {}, starter = { name = "Connor Rivers" },
      missingName = "James Hyal" } }, step)
    T.eq(pt, "Connor Rivers"); T.eq(ptasks[1].text, "Annehmen: James Hyal"); T.eq(ptasks[1].kind, "accept")
    T.eq(VM.ArrowGoal(pt, ptasks), "Annehmen: James Hyal")
    -- nicht hingeführter Vorschritt zählt nicht; ohne Aufgaben → Titel; ohne alles → nil
    T.eq((VM.TargetInfo({ { guided = false, location = {} } }, step)), "Vincent Hyal")
    T.eq(VM.ArrowGoal("Nur Titel", {}), "Nur Titel")
    T.eq(VM.ArrowGoal(nil, nil), nil)
  end,

  -- Spieltest: am Pfeil stand ein angehefteter Nebenbei-Hinweis („… ist ein zufälliges Ereignis“) statt
  -- des Hauptschritts. Schritt des Pfeilziels, sonst der aktuelle, sonst der erste nicht angeheftete
  ["TargetStep: Schritt des Pfeilziels vor aktuellem, nie zuerst der angeheftete"] = function()
    local VM = load()
    local sticky = { index = 5, sticky = true }
    local main = { index = 18 }
    local other = { index = 19 }
    local steps = { sticky, main, other }
    T.eq(VM.TargetStep(steps, 19, 18), other, "Pfeil zeigt auf Schritt 19")
    T.eq(VM.TargetStep(steps, nil, 18), main, "sonst der aktuelle")
    T.eq(VM.TargetStep(steps, nil, nil), main, "sonst der erste nicht angeheftete")
    T.eq(VM.TargetStep({ sticky }, nil, nil), sticky, "nur angeheftete → der")
    T.eq(VM.TargetStep({}, 1, 1), nil)
  end,

  -- Spieltest: weit weg zeigt die Vorschau nur den Zielort; nah oder im selben Gebiet mit Route.
  -- Southshore → Alteracgebirge (~850 yd, 2:41) galt bei 500 yd als „weit“ – Grenze jetzt 1500 yd,
  -- mit Puffer (raus erst > 1700 yd), damit es nicht hin- und herspringt
  ["PreviewNear: Route nur nah oder im Zielgebiet, mit Puffer"] = function()
    local VM = load()
    T.eq(VM.PreviewNear(false, true, 3000), true, "im Zielgebiet")
    T.eq(VM.PreviewNear(false, false, 850), true, "Nachbargebiet, 2–3 min Weg")
    T.eq(VM.PreviewNear(false, false, 1600), false, "noch nicht nah genug")
    T.eq(VM.PreviewNear(true, false, 1600), true, "schon nah: Puffer bis 1700")
    T.eq(VM.PreviewNear(true, false, 1800), false)
    T.eq(VM.PreviewNear(false, false, nil), false, "anderer Kontinent/unbekannt")
  end,

  -- Spieltest: Vorschau selbst zoomen (Mausrad) und verschieben (Ziehen). Ansicht v = { scale, offX, offY }
  -- wie MP.Show sie nutzt: Bildpunkt = (lx·scale + offX, ly·scale − offY); Karte füllt immer den Ausschnitt
  ["ZoomView: Punkt unter der Maus bleibt stehen, Grenzen eingehalten"] = function()
    local VM = load()
    local v = { scale = 0.5, offX = -100, offY = 50 }
    local z = VM.ZoomView(v, 1.25, 140, 64, 280, 128, 1002, 668, 2)
    T.near(z.scale, 0.625)
    -- Kartenpunkt unter (140, 64) vorher: lx = (140+100)/0.5 = 480, ly = (64+50)/0.5 = 228
    T.near(480 * z.scale + z.offX, 140, 0.01, "x bleibt unter der Maus")
    T.near(228 * z.scale - z.offY, 64, 0.01, "y bleibt unter der Maus")
    T.near(z.mapW, 1002 * 0.625)
    local out = VM.ZoomView(v, 0.01, 140, 64, 280, 128, 1002, 668, 2)
    T.near(out.scale, math.max(280 / 1002, 128 / 668), 1e-6, "nicht kleiner als ganze Karte")
    T.near(out.offX, 0, 1e-6); T.near(out.offY, 0, 1e-6)
    T.near(VM.ZoomView(v, 100, 140, 64, 280, 128, 1002, 668, 2).scale, 2, 1e-6, "höchstens maxScale")
  end,

  ["PanView: verschiebt mit der Maus, Karte bleibt im Ausschnitt"] = function()
    local VM = load()
    local v = { scale = 0.5, offX = -100, offY = 50, mapW = 501, mapH = 334 }
    local p = VM.PanView(v, 30, 20, 280, 128)
    T.eq(p.offX, -70, "nach rechts gezogen"); T.eq(p.offY, 30, "nach unten gezogen")
    local edge = VM.PanView(v, 500, -1000, 280, 128)
    T.eq(edge.offX, 0, "linker Rand"); T.eq(edge.offY, 334 - 128, "unterer Rand")
  end,

  -- Spieltest: Koordinaten des Ziels in der Kartenvorschau (wie TomTom/Karte: eine Nachkommastelle)
  ["Coords: Zielkoordinaten 0–1 → „42.3, 67.1“"] = function()
    local VM = load()
    T.eq(VM.Coords(0.4234, 0.6709), "42.3, 67.1")
    T.eq(VM.Coords(0.05, 1), "5.0, 100.0")
    T.eq(VM.Coords(nil, 0.5), nil)
  end,

  -- Spieltest: Schritt ohne NPC (nur Zone) hatte oben eine Porträt-hohe Lücke
  ["HeaderHeight: Porträt nur mit Modell, sonst so hoch wie die Texte"] = function()
    local VM = load()
    T.eq(VM.HeaderHeight(true, 18, 12, 56), 56, "mit Modell: Porträthöhe")
    T.eq(VM.HeaderHeight(false, 18, 12, 56), 6 + 18 + 5 + 12, "Name + Zone")
    T.eq(VM.HeaderHeight(false, nil, 12, 56), 6 + 12, "nur Zone")
    T.eq(VM.HeaderHeight(true, 40, 40, 56), 6 + 40 + 5 + 40, "lange Texte schieben über das Porträt hinaus")
  end,

  -- Spieltest: „Im Gebäude“ fehlte vor dem Gasthaus. Gasthaus (Heimat-Schritt/Gastwirt) immer,
  -- gelernt drinnen → „Im Gebäude“, sonst wie bisher nur drinnen und nah
  ["IndoorLabel: Gasthaus, gelernt drinnen, drinnen und nah"] = function()
    local VM = load()
    T.eq(VM.IndoorLabel({ inn = true, eta = 7 }), "Im Gasthaus · 7 s")
    T.eq(VM.IndoorLabel({ inn = true, nearInside = true, eta = 3 }), "Im Gasthaus · ganz nah")
    T.eq(VM.IndoorLabel({ inn = true }), "Im Gasthaus")
    T.eq(VM.IndoorLabel({ indoor = true, eta = 95 }), "Im Gebäude · 1:35")
    T.eq(VM.IndoorLabel({ nearInside = true, eta = 3 }), "Im Gebäude · ganz nah")
    T.eq(VM.IndoorLabel({ eta = 7 }), nil, "sonst nur die Zeit (wie bisher)")
  end,

  ["IsInn: Heimat-Schritt, Gastwirt-Titel oder -Name"] = function()
    local VM = load()
    T.eq(VM.IsInn({ tasks = { { kind = "talk" }, { kind = "home" } } }), true)
    T.eq(VM.IsInn({ tasks = {}, npc = { name = "Innkeeper Anderson" } }), true)
    T.eq(VM.IsInn({ tasks = {}, npc = { name = "Anderson" } }, "Gastwirt"), true)
    T.eq(VM.IsInn({ tasks = {}, npc = { name = "Anderson" } }, "<Innkeeper>"), true)
    T.eq(VM.IsInn({ tasks = { { kind = "talk" } }, npc = { name = "Vincent Hyal" } }, "Koch"), false)
    T.eq(VM.IsInn(nil), false)
  end,

  -- Spieltest: „wenn ich fliegen muss, zeig mir wo ich hinfliegen muss“ (wie Zygor): Ziel auf der
  -- Flugkarte – Knoten aus der eigenen Route, sonst „.fly Ort“ des Guides (Name aus RestedXPs
  -- Flugdaten oder der Spielname der Flugkarte); nur erreichbare Knoten
  ["TaxiDestination: Flugziel auf der Flugkarte"] = function()
    local VM = load()
    local nodes = {
      { slot = 1, id = 6, name = "Eisenschmiede, Dun Morogh", reachable = true },
      { slot = 2, id = 7, name = "Menethil, Sumpfland", reachable = false },
      { slot = 3, id = 8, name = "Süderstade, Vorgebirge des Hügellands", reachable = true },
    }
    local fpdb = { [6] = "Ironforge, Dun Morogh", [8] = "Southshore, Hillsbrad" }
    local s, label = VM.TaxiDestination(nodes, { nodeId = 8 }, fpdb)
    T.eq(s, 3); T.eq(label, "Flieg nach Süderstade")
    T.eq((VM.TaxiDestination(nodes, { location = "IRONFORGE" }, fpdb)), 1, "Guide-Ort über RestedXPs Namen")
    T.eq((VM.TaxiDestination(nodes, { location = "EISENSCHMIEDE" }, {})), 1, "Guide-Ort über Spielnamen")
    T.eq((VM.TaxiDestination(nodes, { nodeId = 8, location = "IRONFORGE" }, fpdb)), 3, "Route vor Guide-Ort")
    T.eq(VM.TaxiDestination(nodes, { nodeId = 7 }, fpdb), nil, "nicht erreichbar")
    T.eq(VM.TaxiDestination(nodes, { location = "STORMWIND" }, fpdb), nil)
    T.eq(VM.TaxiDestination(nodes, {}, fpdb), nil)
  end,

  -- Spieltest Gadgetzan (46-47 Feralas): „.fly Feathermoon“, der Flugpunkt fehlt noch, der Guide sagt „fliegt
  -- stattdessen nach Thalanaar“ – die Flugkarte zeigte nichts. Ersatz: erst was der Guide nennt, sonst die eigene Planung
  ["TaxiDestination: Ziel unbekannt → Ersatz aus dem Guide-Text, sonst geplanter Flugpunkt"] = function()
    local VM = load()
    local nodes = {
      { slot = 1, id = 39, name = "Gadgetzan, Tanaris", reachable = false },
      { slot = 2, id = 31, name = "Thalanaar, Feralas", reachable = true },
      { slot = 3, id = 37, name = "Die Nijelspitze, Desolace", reachable = true },
    }
    local fpdb = { [31] = "Thalanaar, Feralas", [37] = "Nijel's Point, Desolace", [41] = "Feathermoon, Feralas" }
    local hint = "Falls ihr die Flugroute nach Feathermoon nicht habt, fliegt stattdessen nach Thalanaar und lauft dann dorthin"
    local s, label = VM.TaxiDestination(nodes, { location = "FEATHERMOON", hint = hint, planned = 37 }, fpdb)
    T.eq(s, 2, "was der Guide nennt, vor der eigenen Planung")
    T.eq(label, "Flieg nach Thalanaar (Ziel noch nicht gelernt)")
    s, label = VM.TaxiDestination(nodes, { location = "FEATHERMOON", planned = 37 }, fpdb)
    T.eq(s, 3, "ohne Tipp: geplanter Flugpunkt"); T.eq(label, "Flieg nach Die Nijelspitze (Ziel noch nicht gelernt)")
    T.eq((VM.TaxiDestination(nodes, { location = "THALANAAR", hint = "Nijel's Point", planned = 37 }, fpdb)), 2,
      "Ziel bekannt: der Guide-Ort gewinnt")
    T.eq((VM.TaxiDestination(nodes, { location = "FEATHERMOON", hint = "Gadgetzan" }, fpdb)), nil,
      "genannter Punkt nicht erreichbar (man steht dort)")
  end,

  -- Spieltest: Karte ohne Erkundungsgrafik = leeres Pergament. Kacheln wie die Weltkarte:
  -- 256er-Raster, Randkacheln aus Dateien mit Zweierpotenz-Größe (Texturkoordinaten kürzen)
  ["OverlayTiles: Kacheln und Texturkoordinaten einer Erkundungsgrafik"] = function()
    local VM = load()
    local t = VM.OverlayTiles({ textureWidth = 300, textureHeight = 200, offsetX = 10, offsetY = 20,
      fileDataIDs = { 101, 102 } }, 256, 256)
    T.eq(#t, 2)
    T.eq(t[1].file, 101); T.eq(t[1].x, 10); T.eq(t[1].y, 20); T.eq(t[1].w, 256); T.eq(t[1].h, 200)
    T.near(t[1].right, 1); T.near(t[1].bottom, 200 / 256)
    T.eq(t[2].file, 102); T.eq(t[2].x, 266); T.eq(t[2].w, 44)
    T.near(t[2].right, 44 / 64)
    T.eq(#VM.OverlayTiles({ textureWidth = 100, textureHeight = 100, offsetX = 0, offsetY = 0,
      fileDataIDs = {}, isShownByMouseOver = true }, 256, 256), 0, "nur bei Mausberührung → nicht zeichnen")
  end,

  -- Spieltest: Karte vollständig aufdecken (eigene Tabelle aus Forever-Daten, ns.RevealData)
  ["RevealInfos: Tabelleneintrag → Erkundungsgrafiken wie von der Spiel-API"] = function()
    local VM = load()
    local infos = VM.RevealInfos({ { 512, 256, 244, 0, 8074091, 8074092 }, { 128, 128, 464, 33, 8074096 } })
    T.eq(#infos, 2)
    T.eq(infos[1].textureWidth, 512); T.eq(infos[1].textureHeight, 256)
    T.eq(infos[1].offsetX, 244); T.eq(infos[1].offsetY, 0)
    T.eq(#infos[1].fileDataIDs, 2); T.eq(infos[1].fileDataIDs[2], 8074092)
    local tiles = VM.OverlayTiles(infos[1], 256, 256)
    T.eq(#tiles, 2); T.eq(tiles[2].x, 500)
    T.eq(#VM.RevealInfos(nil), 0)
  end,

  -- Spieltest: Popover ragte links aus dem Bildschirm (Fenster am linken Rand)
  -- Spieltest: Schnell-Einstellungen standardmäßig rechts am RestedUI-Fenster angeheftet
  ["DockSide: rechts neben dem Fenster, wenn Platz; sonst links"] = function()
    local VM = load()
    T.eq(VM.DockSide(400, 740, 300, 1920), "right")
    T.eq(VM.DockSide(1500, 1880, 300, 1920), "left", "Fenster am rechten Rand (Standardposition)")
    T.eq(VM.DockSide(100, 1700, 300, 1920), "right", "nirgends Platz: rechts, am Bildschirm festgeklemmt")
  end,

  ["PopoverSide: rechtsbündig, wenn Platz; sonst linksbündig"] = function()
    local VM = load()
    T.eq(VM.PopoverSide(600, 624, 300, 1920), "right", "genug Platz links vom Zahnrad")
    T.eq(VM.PopoverSide(260, 284, 300, 1920), "left", "Fenster am linken Rand")
    T.eq(VM.PopoverSide(1800, 1824, 300, 1920), "right")
  end,

  -- Review Teil 6: passt nicht alles hinein, bleibt das Ziel (erster Punkt) sichtbar
  ["FitViewport: zu weit verteilt → um das Ziel zentriert und als nicht passend gemeldet"] = function()
    local VM = load()
    -- Karte 1000×668 in 296×128: kleinster Maßstab 0,296 → Karte 198 px hoch
    local pts = { { x = 0.5, y = 0.05 }, { x = 0.5, y = 0.95 } }
    local s, ox, oy, fits = VM.FitViewport(1000, 668, 296, 128, pts, 18, 0.35)
    T.eq(fits, false)
    local py = 0.05 * 668 * s - oy
    T.truthy(py >= 0 and py <= 128, "Ziel im Bild " .. py)
    local _, _, _, ok = VM.FitViewport(1000, 668, 296, 128, { { x = 0.4, y = 0.5 }, { x = 0.6, y = 0.5 } }, 18, 0.35)
    T.eq(ok, true)
  end,

  ["FitViewport: oberer Rand für die Kopfzeile hält Punkte darunter"] = function()
    local VM = load()
    local pts = { { x = 0.5, y = 0.30 }, { x = 0.5, y = 0.45 } }
    local s, _, oy = VM.FitViewport(1000, 668, 296, 128, pts, 18, 0.35, 34)
    for _, p in ipairs(pts) do
      local py = p.y * 668 * s - oy
      T.truthy(py >= 34 - 1e-6 and py <= 128 - 18 + 1e-6, "unter der Kopfzeile " .. py)
    end
  end,

  ["ChooseMap: kurze Wege über Zonengrenzen bleiben auf der Zone"] = function()
    local VM = load()
    -- Spieler liegt im Rechteck der Zielzone → Zielzone
    T.eq(VM.ChooseMap({ targetMap = 1429, playerMap = 1436, playerOnTarget = true, common = 1415 }), 1429)
    -- Ziel liegt im Rechteck der Spielerzone → Spielerzone
    T.eq(VM.ChooseMap({ targetMap = 1429, playerMap = 1436, targetOnPlayer = true, common = 1415 }), 1436)
    -- sonst gemeinsame Karte, ohne die Zielzone
    T.eq(VM.ChooseMap({ targetMap = 1429, playerMap = 1437, common = 1415 }), 1415)
    T.eq(VM.ChooseMap({ targetMap = 1429 }), 1429)
  end,

  ["ZoomFrac: Zoom in Yards begrenzt, nicht als Kartenanteil"] = function()
    local VM = load()
    T.near(VM.ZoomFrac(3000, 600, 0.35), 0.2, nil, "Zone: 600 yd von 3000")
    T.near(VM.ZoomFrac(40000, 600, 0.35), 0.015, nil, "Kontinent: viel näher heran")
    T.eq(VM.ZoomFrac(nil, 600, 0.35), 0.35)
    T.eq(VM.ZoomFrac(400, 600, 0.35), 1, nil, "kleine Karte ganz")
  end,

  -- NPC-Modell blinkte (Spieltest): nur bei anderem NPC oder leerem Modell neu laden
  -- Spieltest 44-45 Flusslande Schritt 110: die Karte im Fenster zeigte den ersten Ort des Schritts (54.4, 46.8),
  -- der Pfeil führte zum Ort, der gerade dran ist (Sergeant Riftan im Westen)
  ["CardLocation: aktueller Schritt folgt dem Pfeil, sonst der Ort des Schritts"] = function()
    local VM = load()
    local first = { mapID = 1, x = 54.4, y = 46.8 }
    local arrow = { stepIndex = 110, zone = 1, x = 0.309, y = 0.48 }
    local loc = VM.CardLocation(first, 110, arrow, false)
    T.eq(loc.mapID, 1); T.near(loc.x, 30.9, 1e-9); T.near(loc.y, 48, 1e-9)
    T.eq(VM.CardLocation(first, 110, arrow, true), first, "Vorschau: Ort des Schritts")
    T.eq(VM.CardLocation(first, 111, arrow, false), first, "Pfeil gehört zu einem anderen Schritt")
    T.eq(VM.CardLocation(first, 110, nil, false), first)
    T.eq(VM.CardLocation(first, 110, { stepIndex = 110 }, false), first, "Pfeil ohne Karte")
    T.eq(VM.CardLocation(nil, 110, nil, false), nil)
  end,

  ["ModelNeedsLoad: anderer NPC oder leer → laden; Fehler/fehlende API nicht blinken lassen"] = function()
    local VM = load()
    T.eq(VM.ModelNeedsLoad(nil, 5082, true, 119940, true), true, "erstes Mal")
    T.eq(VM.ModelNeedsLoad(5082, 5082, true, 119940, true), false, "gleicher NPC, geladen")
    T.eq(VM.ModelNeedsLoad(5082, 1001, true, 119940, true), true, "anderer NPC")
    T.eq(VM.ModelNeedsLoad(5082, 5082, true, 0, true), true, "noch leer → nachladen")
    T.eq(VM.ModelNeedsLoad(5082, 5082, true, nil, true), true, "noch leer (nil)")
    T.eq(VM.ModelNeedsLoad(5082, 5082, false, "Fehlermeldung", true), false, "Abfrage-Fehler: nicht blinken")
    T.eq(VM.ModelNeedsLoad(5082, 5082, nil, nil, false), false, "ohne API: nicht blinken")
  end,

  -- Teil 6: schmaler Scrollbalken nur bei Überlauf
  ["ScrollThumb: kein Balken ohne Überlauf, proportional, oben 0 und unten am Ende"] = function()
    local VM = load()
    T.eq(VM.ScrollThumb(300, 300, 0, 300), nil)
    T.eq(VM.ScrollThumb(200, 300, 0, 300), nil)
    local h, y = VM.ScrollThumb(600, 300, 0, 300)
    T.near(h, 150); T.near(y, 0)
    h, y = VM.ScrollThumb(600, 300, 300, 300)
    T.near(y, 150, nil, "ganz unten")
    h = VM.ScrollThumb(30000, 300, 0, 300)
    T.near(h, 24, nil, "Mindesthöhe")
    local _, yy = VM.ScrollThumb(600, 300, 999, 300)
    T.near(yy, 150, nil, "über das Ende hinaus begrenzt")
  end,
  -- Spieltest Tausend Nadeln: oben viel Guide-Text, unten dieselben Ziele kurz mit Fortschritt
  -- → Ziel mit Fortschritt als Hauptzeile, passender Guide-Text klein darunter, Erledigtes zusammengefasst
  ["ObjectiveName: Name und Zähler aus dem Zieltext"] = function()
    local VM = load()
    local name, count = VM.ObjectiveName("Hohler Geierknochen: 4/10")
    T.eq(name, "Hohler Geierknochen"); T.eq(count, "4/10")
    name, count = VM.ObjectiveName("|cff00ccffSalzsteinbasilisk getötet|r: 10/10")
    T.eq(name, "Salzsteinbasilisk getötet"); T.eq(count, "10/10")
    name, count = VM.ObjectiveName("Sprich mit Thrall")
    T.eq(name, "Sprich mit Thrall"); T.eq(count, nil)
  end,

  ["ObjectiveRows: Guide-Text unter das passende Ziel, Rest bleibt oben"] = function()
    local VM = load()
    local function info(text) return { kind = "note", info = true, text = text } end
    local function obj(text, done) return { kind = "complete", questId = 1, text = text, completed = done or false } end
    local loop = info("Lauft im Kreis um die Schimmernde Ebene, bis alle Ziele abgeschlossen sind")
    local bones = info("Tötet |cffff4040Salzwüstenaasfresser|r und |cffff4040Salzwüstengeier|r. Plündert sie für ihre |cff00ccffKnochen|r")
    local meat = info("Geht nicht aus eurem Weg, um alle |cff00ccffSchildkrötenfleisch|r zu sammeln")
    local shells = info("Tötet |cffff4040Spiegelpanzerschildkröte|r. Plündert sie für ihre |cff00ccffSchildkrötenpanzer|r")
    local basil = info("Tötet |cffff4040Salzsteinbasilisk|r und |cffff4040Salzsteinstarrer|r")
    local oBones = obj("Hohler Geierknochen: 4/10")
    local oShells = obj("Gehärteter Schildkrötenpanzer: 9/9", true)
    local oBasil = obj("Salzsteinbasilisk getötet: 3/10")
    local oStarr = obj("Salzsteinstarrer getötet: 6/6", true)
    local accept = { kind = "accept", text = "Nimm an", completed = false }
    local rows, done = VM.ObjectiveRows({ loop, bones, meat, shells, basil, accept, oBones, oShells, oBasil, oStarr })
    T.eq(#rows, 5, "Kreis, Fleisch, Annehmen, Knochen, Basilisk")
    T.eq(rows[1].task, loop); T.eq(rows[2].task, meat); T.eq(rows[3].task, accept)
    T.eq(rows[4].task, oBones); T.eq(rows[4].name, "Hohler Geierknochen"); T.eq(rows[4].count, "4/10")
    T.eq(#rows[4].notes, 1); T.eq(rows[4].notes[1], bones)
    T.eq(rows[5].task, oBasil); T.eq(rows[5].notes[1], basil, "Text zu Basilisk und Starrer: beim offenen Ziel")
    T.eq(#done, 2, "Panzer und Starrer erledigt")
    T.eq(done[1].task, oShells); T.eq(done[1].notes[1], shells, "Text nur bei erledigtem Ziel: wandert mit")
  end,

  -- Nutzerwunsch (wie Zygor): erledigte Ziele bleiben abgehakt an ihrer Stelle statt in der Sammelzeile
  ["ObjectiveRows: keepDone – erledigte Ziele bleiben in der Reihenfolge stehen"] = function()
    local VM = load()
    local a = { kind = "complete", questId = 1, text = "Wolfsfell: 5/5", completed = true }
    local b = { kind = "complete", questId = 1, text = "Bärenklaue: 1/4" }
    local c = { kind = "collect", questId = 1, text = "Spinnenbein: 3/3", skipped = true }
    local rows, done = VM.ObjectiveRows({ a, b, c }, true)
    T.eq(#rows, 3); T.eq(#done, 0)
    T.eq(rows[1].task, a); T.eq(rows[1].name, "Wolfsfell"); T.eq(rows[2].task, b); T.eq(rows[3].task, c)
    local rows2, done2 = VM.ObjectiveRows({ a, b, c })
    T.eq(#rows2, 1, "ohne keepDone wie bisher"); T.eq(#done2, 2)
  end,

  -- Haken vor der Aufgabe: Anweisungen (info) haben keinen, vom Spiel erledigt ist fest,
  -- von Hand abgehakt (skipped) lässt sich zurücknehmen
  ["TickState: open, ticked, done, nil für Anweisungen"] = function()
    local VM = load()
    T.eq(VM.TickState({ kind = "complete" }), "open")
    T.eq(VM.TickState({ kind = "accept", skipped = true }), "ticked")
    T.eq(VM.TickState({ kind = "complete", completed = true }), "done")
    T.eq(VM.TickState({ kind = "complete", completed = true, skipped = true }), "done")
    T.eq(VM.TickState({ kind = "note", info = true }), nil)
    T.eq(VM.TickState({ kind = "accept" }), "open")
    T.eq(VM.TickState(nil), nil)
  end,

  -- „Danach“ zeigt einen Schritt je Zeile: sein Haken steht für alle Aufgaben des Schritts
  ["StepTickState: Schritt offen, abgehakt, erledigt oder ohne Haken"] = function()
    local VM = load()
    local info = { kind = "note", info = true }
    T.eq(VM.StepTickState({ info }), nil, "nur Anweisungen")
    T.eq(VM.StepTickState({ info, { kind = "accept" } }), "open")
    T.eq(VM.StepTickState({ { kind = "accept", skipped = true }, { kind = "complete", completed = true } }), "ticked")
    T.eq(VM.StepTickState({ { kind = "complete", completed = true }, info }), "done")
    T.eq(VM.StepTickState({ { kind = "accept", skipped = true }, { kind = "turnin" } }), "open", "eine offen")
    T.eq(VM.StepTickState(nil), nil)
  end,

  -- Abhaken trifft nur offene Aufgaben, Zurücknehmen nur von Hand abgehakte – nie Anweisungen oder vom
  -- Spiel Erledigtes
  ["TickTargets: was ein Klick ab- bzw. anhakt"] = function()
    local VM = load()
    local info = { kind = "note", info = true }
    local open = { kind = "accept" }
    local ticked = { kind = "turnin", skipped = true }
    local done = { kind = "complete", completed = true }
    local on = VM.TickTargets({ info, open, ticked, done }, true)
    T.eq(#on, 1); T.eq(on[1], open)
    local off = VM.TickTargets({ info, open, ticked, done }, false)
    T.eq(#off, 1); T.eq(off[1], ticked)
  end,

  ["ObjectiveRows: ohne Ziele oder ohne Treffer bleibt alles, wie es war"] = function()
    local VM = load()
    local a = { kind = "accept", text = "Nimm an" }
    local n = { kind = "note", info = true, text = "Lauf |cffff4040nach Süden|r" }
    local rows, done = VM.ObjectiveRows({ a, n })
    T.eq(#rows, 2); T.eq(rows[1].task, a); T.eq(rows[2].task, n); T.eq(#done, 0)
    local o = { kind = "complete", text = "Wolfsfell: 2/5" }
    rows = VM.ObjectiveRows({ n, o })
    T.eq(#rows, 2, "kein gemeinsamer Name → Text bleibt oben")
    T.eq(rows[1].task, n); T.eq(#rows[2].notes, 0)
  end,

  ["ObjectiveRows: kurze Farbwörter (unter 4 Zeichen) ordnen nichts zu"] = function()
    local VM = load()
    local n = { kind = "note", info = true, text = "Hol |cff00ccffÖl|r" }
    local o = { kind = "complete", text = "Fass Öl: 0/1" }
    local rows = VM.ObjectiveRows({ n, o })
    T.eq(#rows, 2); T.eq(rows[1].task, n)
  end,


  -- Punkt 1 und 5: Questgeber und Ziel-Zeile mit dem Namen aus dem Spiel
  ["Vorschritt und Ziel-Zeile: NPC-Name aus dem Spiel"] = function()
local function gameTips()
      local old = _G.C_TooltipInfo
      _G.TOOLTIP_UNIT_LEVEL = "Stufe %s"
      local tips = {
        [1356] = { "Ausgrabungsleiter Stormpike", "Stufe 35" },
        [2534] = { "Dunkelfelsen-Wolf", "Stufe 30 Wildtier" },
        [6740] = { "Innkeeper Allison", "<Gastwirtin>", "Stufe 30" },
      }
      _G.C_TooltipInfo = { GetHyperlink = function(link)
        local id = tonumber(link:match("(%d+)$"))
        local lines = {}
        for i, t in ipairs(tips[id] or {}) do lines[i] = { leftText = t } end
        return { lines = lines }
      end }
      return function() _G.C_TooltipInfo = old end
    end
        local restore = gameTips()
    local ok, err = pcall(function()
      _G.GetLocale = function() return "deDE" end
      local ns = {}
      T.loadAddonFile("RestedUI/Locale.lua", ns)
      T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
      T.loadAddonFile("RestedUI/Quest/CreatureCache.lua", ns)
      T.loadAddonFile("RestedUI/UI/ViewModel.lua", ns)
      local VM = ns.ViewModel
      local p = { missingName = "Brief", quest = { name = "Brief" }, chainNames = { "Brief" }, guided = true,
        starter = { kind = "npc", id = 1356, name = "Prospector Stormpike" }, location = { wx = 1 } }
      T.eq(VM.PrestepLines(p, "Eisenschmiede").lines[1], "Annehmen bei Ausgrabungsleiter Stormpike (Eisenschmiede)")
      T.eq((VM.TargetInfo({ p }, nil)), "Ausgrabungsleiter Stormpike")
      local step = { npc = { id = 1356, name = "Ausgrabungsleiter Sturmlanze" }, tasks = {} }
      T.eq((VM.TargetInfo({}, step)), "Ausgrabungsleiter Stormpike")
      -- Gegenstand als Questgeber: keine Kreatur, Name bleibt
      p.starter = { kind = "object", id = 1356, name = "Steckbrief" }
      T.eq(VM.PrestepLines(p, "Eisenschmiede").lines[1], "Annehmen bei Steckbrief (Eisenschmiede)")
    end)
    restore()
    T.truthy(ok, tostring(err))
  end,

  -- Nutzer-Kommentar: „RXP sagt, was zu tun ist, aber nicht für welche Quest“ → Questname unter der Aufgabe
  -- Neuer Aufbau: Aufgaben einer Quest unter einem Kopf mit Streifen; nur Nachbarn zusammen, nie umsortieren
  ["QuestBlocks: Folgen derselben Quest unter einem Kopf, Reihenfolge bleibt"] = function()
    local VM = load()
    local titles = { [9] = "Pläne", [11] = "Seide" }
    local function titleOf(id) return titles[id] end
    local r1, r2 = { task = { kind = "complete", questId = 9 } }, { task = { kind = "collect", questId = 9 } }
    local r3, r4 = { task = { kind = "goto" } }, { task = { kind = "complete", questId = 11 } }
    local r5 = { task = { kind = "complete", questId = 9 } }
    local b = VM.QuestBlocks({ r1, r2, r3, r4, r5 }, titleOf, { [9] = "areaRed" }, true)
    T.eq(#b, 4)
    T.eq(b[1].questId, 9); T.eq(b[1].title, "Pläne"); T.eq(b[1].color, "areaRed")
    T.eq(#b[1].rows, 2); T.eq(b[1].rows[1], r1); T.eq(b[1].rows[2], r2)
    T.eq(b[2].questId, nil); T.eq(b[2].title, nil); T.eq(b[2].rows[1], r3)
    T.eq(b[3].questId, 11); T.eq(b[3].title, "Seide"); T.eq(b[3].color, nil)
    T.eq(b[4].questId, 9); T.eq(b[4].title, nil, "Name stand schon"); T.eq(b[4].color, "areaRed")
    T.eq(b[4].rows[1], r5)
  end,

  ["QuestBlocks: Questnamen aus → keine Titel, Farben bleiben"] = function()
    local VM = load()
    local b = VM.QuestBlocks({ { task = { kind = "complete", questId = 9 } } }, function() return "Pläne" end,
      { [9] = "areaRed" }, false)
    T.eq(b[1].title, nil); T.eq(b[1].color, "areaRed"); T.eq(b[1].questId, 9)
  end,

  ["QuestBlocks: Annahme/Abgabe nennen die Quest selbst – Block ohne Titel, aber mit Farbe"] = function()
    local VM = load()
    local b = VM.QuestBlocks({ { task = { kind = "turnin", questId = 9 } } }, function() return "Pläne" end,
      { [9] = "areaRed" }, true)
    T.eq(b[1].questId, 9); T.eq(b[1].title, nil); T.eq(b[1].color, "areaRed")
    -- Abgabe, dann Ziel derselben Quest: ein Block, Titel vom Ziel; negative ID (optional) gleiche Quest
    local c = VM.QuestBlocks({ { task = { kind = "accept", questId = 9 } }, { task = { kind = "kill", questId = -9 } } },
      function() return "Pläne" end, { [-9] = "areaBlue" }, true)
    T.eq(#c, 1); T.eq(c[1].title, "Pläne"); T.eq(c[1].color, "areaBlue")
  end,

  ["QuestBlocks: Sammelzeile ist ein eigener Block ohne Quest"] = function()
    local VM = load()
    local b = VM.QuestBlocks({ { task = { kind = "complete", questId = 9 } }, { summary = true, text = "2 erledigt" } },
      function() return "Pläne" end, {}, true)
    T.eq(#b, 2); T.eq(b[2].questId, nil); T.eq(b[2].rows[1].summary, true)
    T.eq(#VM.QuestBlocks({}, nil, nil, true), 0)
    T.eq(#VM.QuestBlocks(nil, nil, nil, true), 0)
  end,

  ["NowHeading und SideHeading"] = function()
    local VM = load()
    T.eq(VM.NowHeading(50, false), "Jetzt · Schritt 50")
    T.eq(VM.NowHeading(12, true), "Schritt 12")
    T.eq(VM.NowHeading(nil, false), "Jetzt")
    T.eq(VM.SideHeading(1), "Nebenbei  ·  1 Aufgabe")
    T.eq(VM.SideHeading(3), "Nebenbei  ·  3 Aufgaben")
  end,

  ["QuestLine: Questname für Aufgaben mit Quest, nicht bei Annahme/Abgabe (steht schon im Text)"] = function()
    local VM = load()
    local title = function(id) return ({ [1382] = "Seltsame Allianz", [5] = "Kolkarzentauren" })[id] end
    local q = VM.QuestLine({ kind = "kill", questId = 5 }, title)
    T.eq(q.questId, 5); T.eq(q.title, "Kolkarzentauren")
    T.eq(VM.QuestLine({ kind = "complete", questId = -5 }, title).questId, 5, "negative ID: optional")
    T.eq(VM.QuestLine({ kind = "accept", questId = 5 }, title), nil)
    T.eq(VM.QuestLine({ kind = "turnin", questId = 5 }, title), nil)
    T.eq(VM.QuestLine({ kind = "kill" }, title), nil, "ohne Quest")
    T.eq(VM.QuestLine({ kind = "collect", questId = 99 }, title), nil, "Name unbekannt")
    T.eq(VM.QuestLine(nil, title), nil)
  end,

  -- Nutzer-Kommentar: „mit RestedUI verschwinden die Schrittnummern“ → Nummer vor „Danach“ (der aktuelle Schritt
  -- steht schon im Fortschrittsbalken; Spieltest: in der Kartenzeile doppelt)
  ["Schrittnummern: Zeilen unter „Danach“, abschaltbar"] = function()
    local VM = load()
    T.eq(VM.ChipText, nil, "Kartenzeile ohne Nummer")
    T.eq(VM.Numbered("Sprecht mit Bibbly", 39, true), "39 · Sprecht mit Bibbly")
    T.eq(VM.Numbered("Sprecht mit Bibbly", 39, false), "Sprecht mit Bibbly")
    T.eq(VM.Numbered("x", nil, true), "x")
  end,

  -- Spieltest: aufgeklapptes „Nebenbei“ schob den neuen Schritt aus dem Fenster → bei Schrittwechsel zuklappen
  -- Nutzer-Kommentar (cralor), Mockup: Kompakt zeigt Kopf, Balken, „Danach“ und Knöpfe nur bei Maus –
  -- dann außerhalb des Fensters (darüber/darunter), damit der Schritt nicht springt
  ["CompactParts: Normal innen, Kompakt ohne Maus versteckt, mit Maus außen"] = function()
    local VM = load()
    local n = VM.CompactParts("normal", false)
    T.eq(n.top, "inside"); T.eq(n.bottom, "inside"); T.eq(n.next, true)
    T.eq(VM.CompactParts("normal", true).top, "inside")
    local c = VM.CompactParts("compact", false)
    T.eq(c.top, "hidden"); T.eq(c.bottom, "hidden"); T.eq(c.next, false)
    local h = VM.CompactParts("compact", true)
    T.eq(h.top, "outside"); T.eq(h.bottom, "outside"); T.eq(h.next, true)
    T.eq(VM.CompactParts(nil, false).top, "inside", "unbekannt: wie Normal")
  end,

  -- gespeicherte Höhe meint immer die Normal-Ansicht mit Kopf und Knöpfen im Fenster; was außen oder
  -- versteckt ist, fällt weg, dafür kommt der schmale Rand dazu – und zurück beim Ziehen an der Ecke
  ["ChromeFixed/ChromeStored: Höhe ohne Kopf/Fuß und zurück"] = function()
    local VM = load()
    local d = { top = 60, footer = 44, pad = 8 }
    T.eq(VM.ChromeFixed(nil, VM.CompactParts("normal", false), d), nil, "ohne feste Höhe nichts")
    T.eq(VM.ChromeFixed(500, VM.CompactParts("normal", false), d), 500)
    T.eq(VM.ChromeFixed(500, VM.CompactParts("compact", false), d), 500 - 60 - 44 + 16)
    T.eq(VM.ChromeFixed(500, VM.CompactParts("compact", true), d), 500 - 60 - 44 + 16)
    local p = VM.CompactParts("compact", true)
    T.eq(VM.ChromeStored(VM.ChromeFixed(500, p, d), p, d), 500, "Hin und zurück")
    T.eq(VM.ChromeStored(500, VM.CompactParts("normal", false), d), 500)
  end,

  -- Nutzer-Kommentar (cralor): Fluguhr fehlte im Fenster → schmale Leiste „Flug nach … · 1:42“
  ["FlightLine: Ziel, Restzeit, „ca.“ bei Schätzung, Anteil geflogen"] = function()
    local VM = load()
    local text, frac = VM.FlightLine({ name = "Ratschet", left = 102, total = 204 }, function(s) return "T" .. s end)
    T.eq(text, "Flug nach Ratschet · T102"); T.eq(frac, 0.5)
    text, frac = VM.FlightLine({ name = "Ratschet", left = 40, approx = true }, function(s) return "T" .. s end)
    T.eq(text, "Flug nach Ratschet · ca. T40"); T.eq(frac, nil)
    text = VM.FlightLine({ left = 30, total = 60 }, function(s) return "T" .. s end)
    T.eq(text, "Im Flug · T30")
    T.eq((VM.FlightLine({ name = "Ratschet" }, function(s) return "T" .. s end)), "Flug nach Ratschet")
    T.eq(VM.FlightLine(nil), nil)
    T.eq(VM.FlightLine({}), nil, "weder Ziel noch Zeit (Reload im Flug): keine Leiste, nur „Im Flug“ sagt nichts")
  end,

  ["SideOpenAfter: bleibt offen im selben Schritt, klappt beim Wechsel zu"] = function()
    local VM = load()
    T.eq(VM.SideOpenAfter(true, 38, 38), true)
    T.eq(VM.SideOpenAfter(true, 38, 39), false, "Weiter")
    T.eq(VM.SideOpenAfter(true, 39, 38), false, "Zurück")
    T.eq(VM.SideOpenAfter(true, nil, 38), true, "nach dem Laden: gespeicherter Zustand")
    T.eq(VM.SideOpenAfter(false, 38, 39), false)
    T.eq(VM.SideOpenAfter(nil, nil, 38), false)
  end,

  -- Spieltest: RestedXP-Profil wechseln → RestedXP lädt den Guide neu, RestedUI blinkte (kurz „kein Guide“)
  ["Guide kurz weg: letzte Anzeige halten, danach wirklich „kein Guide“"] = function()
    local VM = load()
    T.eq(VM.HoldGap(nil, 10), false, "nie einen Guide gehabt")
    T.eq(VM.HoldGap(9, 10), true, "gerade noch da")
    T.eq(VM.HoldGap(10 - VM.GAP_HOLD, 10), false, "Zeit um")
  end,

  ["Kein Guide: gezogene Höhe bleibt, Inhalt mittig im freien Platz"] = function()
    local VM = load()
    local block = 56 -- Text + Abstand + Knopf
    local pad = VM.EMPTY_PAD
    -- ohne gespeicherte Höhe: so hoch wie nötig, gleich viel Luft über und unter dem Block
    local h, y = VM.EmptyLayout(nil, 44, 0, block)
    T.eq(h, 44 + pad + block + pad); T.eq(y, 44 + pad)
    -- gezogen auf 300: Fenster bleibt 300 hoch (Spieltest: schrumpfte beim Loslassen), Block genau mittig
    -- zwischen Kopf und Fensterrand (Spieltest: saß zu tief)
    h, y = VM.EmptyLayout(300, 44, 0, block)
    T.eq(h, 300)
    T.eq(y - 44, 300 - (y + block), "oben gleich viel Luft wie unten")
    -- Karte darüber: Block mittig im Rest
    h, y = VM.EmptyLayout(300, 44, 100, block)
    T.eq(h, 300); T.eq(y - 144, 300 - (y + block))
    -- gespeicherte Höhe zu klein für Karte + Block: Fenster wächst
    h, y = VM.EmptyLayout(150, 44, 100, block)
    T.eq(h, 144 + pad + block + pad); T.eq(y, 144 + pad)
  end,
}
