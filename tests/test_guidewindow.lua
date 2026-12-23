-- Rauchtest Guide-Fenster: baut das Fenster mit nachsichtigen Rahmen-Attrappen auf und zeichnet einen Schritt
-- mit Nebenbei und Danach – fehlende Variablen und nil-Zugriffe im Aufbau fallen so headless auf.
local function anyObject()
  local o = {}
  return setmetatable(o, { __index = function(_, k)
    if k:find("^%l") then return nil end -- Felder (klein) leer, Methoden (groß) nachsichtig
    -- gesetzter Text und Sichtbarkeit zum Nachprüfen
    if k == "SetText" then return function(self, t) rawset(self, "label", t) end end
    if k == "Show" then return function(self) rawset(self, "shown", true) end end
    if k == "Hide" then return function(self) rawset(self, "shown", false) end end
    if k == "SetShown" then return function(self, on) rawset(self, "shown", on and true or false) end end
    if k == "SetAlpha" then return function(self, a) rawset(self, "alpha", a) end end
    if k:find("^Get") then return function() return 0 end end
    if k:find("^Is") then return function() return false end end
    if k:find("^Create") then return function() return anyObject() end end
    return function() end
  end })
end

local function load()
  -- auch fehlende (nil) Globale zurücksetzen: pairs() übergeht nil, die Attrappe blieb sonst stehen
  local names = { "CreateFrame", "UIParent", "GetLocale", "hooksecurefunc", "C_Timer", "C_QuestLog" }
  local old = {}
  for _, k in ipairs(names) do old[k] = _G[k] end
  _G.CreateFrame = function() return anyObject() end
  _G.UIParent = anyObject()
  _G.GetLocale = function() return "deDE" end
  _G.hooksecurefunc = function() end
  _G.C_Timer = { After = function() end, NewTicker = function() return anyObject() end }
  local ns = {}
  for _, f in ipairs({ "RestedUI/Locale.lua", "RestedUI/Core.lua", "RestedUI/Theme.lua", "RestedUI/Fonts.lua",
                       "RestedUI/UI/Widgets.lua", "RestedUI/UI/ViewModel.lua", "RestedUI/UI/History.lua",
                       "RestedUI/Nav/Geo.lua", "RestedUI/Nav/Hearth.lua", "RestedUI/UI/GuideTabs.lua", "RestedUI/UI/GuideWindow.lua", "RestedUI/UI/WindowCards.lua",
                       "RestedUI/UI/SettingsPopover.lua" }) do
    T.loadAddonFile(f, ns)
  end
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  ns.cdb = ns.ApplyDefaults({}, ns.CDEFAULTS)
  ns.gdb = { npcs = {}, flights = {} }
  return ns, function() for _, k in ipairs(names) do _G[k] = old[k] end end
end

local function step(i, q, text, kind)
  return { index = i, tasks = { { kind = kind or "complete", questId = q, text = text } } }
end

-- Schritt 50 (Abgabe Quest 9) aktuell, Schritt 48 (Quest 7, Töten) nebenbei, danach 51 (Quest 7) und 52 (ohne Quest).
-- tweak(ns) ändert vor dem Aufbau Einstellungen oder Daten; → ns.GuideWindow
local function build(tweak)
  local ns, restore = load()
  local main = step(50, 9, "Sprecht mit Gryan", "turnin")
  ns.Adapter = {
    GetGuide = function() return { key = "g", displayName = "Guide", stepCount = 60 } end,
    GetCurrentIndex = function() return 50 end,
    GetActiveSteps = function() return { step(48, 7, "Töte 4/15 Defias"), main } end,
    GetUpcomingSteps = function() return { step(51, 7, "Gebt ab"), step(52, nil, "Fliegt", "fly") } end,
    GetStepAt = function(_, i) return i == 12 and step(12, 3, "Früher") or nil end,
    FindUpcomingHearth = function() return nil end,
    IsReady = function() return true end,
    HasGuide = function() return true end,
    main = main,
  }
  local ok, err = pcall(function()
    if tweak then tweak(ns) end
    ns.GuideWindow:Create()
    if tweak then tweak(ns, true) end
    ns.GuideWindow:Refresh()
  end)
  restore()
  T.truthy(ok, tostring(err))
  return ns.GuideWindow, ns
end

-- aktueller Schritt mit Quest 9 (zwei Ziele), einer Aufgabe ohne Quest und Quest 11
local function twoQuests(ns)
  ns.Adapter.main.tasks = {
    { kind = "complete", questId = 9, text = "Defias-Pläne 0/1" },
    { kind = "collect", questId = 9, text = "Rote Tücher 2/10" },
    { kind = "goto", text = "Geht zum Turm" },
    { kind = "complete", questId = 11, text = "Seidenballen 1/5" },
  }
end

-- erste benutzte Zeile im Pool, deren Feld field den Text text trägt
local function rowWith(pool, field, text)
  for i = 1, pool.used do
    local r = pool.items[i]
    if r[field] and rawget(r[field], "label") == text then return r end
  end
end

return {
  -- Spieltest: „das Fenster mit dem Aufräumen sehe ich gar nicht mehr“ – die Leiste läuft geschützt (pcall),
  -- ein Fehler im Aufbau ließe sie stumm verschwinden
  ["Aufräumen-Leiste wird gezeichnet: Rucksack, „Aufräumen“, Anzahl"] = function()
    local ns
    local GW = build(function(n, built)
      ns = n
      if not built then
        T.loadAddonFile("RestedUI/Quest/Cleanup.lua", n)
        T.loadAddonFile("RestedUI/UI/Cleanup.lua", n)
        n.CleanupUI.items = { { id = 1, name = "Ei", count = 1, places = {} } }
        n.CleanupUI.abandon = { { id = 10, name = "Alte Quest" } }
        n.CleanupUI.turnin = { { id = 12, name = "Versand", npc = "Gimblethorn", zone = "Tanaris" } }
      else
        -- Liste mit allen drei Abschnitten aufklappen (ohne pcall: Fehler fallen auf)
        n.CleanupUI:Toggle(n.GuideWindow.cleanupRow)
      end
    end)
    T.eq(#ns.errors, 0, tostring(ns.errors[1]))
    T.truthy(GW.cleanupRow, "Leiste gebaut")
    T.eq(rawget(GW.cleanupRow, "shown"), true)
    T.eq(rawget(GW.cleanupRow.count, "label"), "1 Gegenstand, 1 aufgeben, 1 abgeben")
    local p = _G.RestedUICleanup
    T.truthy(p, "Liste gebaut")
    T.eq(rawget(p.heads[3], "label"), "Fertig, lohnt sich noch abzugeben")
    T.eq(rawget(p.rows[2].act.label, "label"), "Aufgeben")
    T.eq(rawget(p.rows[3].act, "shown"), false, "abgeben: kein Knopf")
    _G.RestedUICleanup = nil
  end,

  ["Abschluss wird gezeichnet: ohne Fehler, mit nächstem Guide und Feedback"] = function()
    local ns
    local GW = build(function(n)
      ns = n
      n.Adapter.GetGuide = function()
        return { key = "g", displayName = "45-46 Tanaris", stepCount = 48, heldAtEnd = true, nextTitle = "46-47 Feralas" }
      end
      n.Adapter.Can = function() return true end
    end)
    T.eq(#ns.errors, 0, tostring(ns.errors[1]))
    T.eq(rawget(GW.finishedCard, "shown"), true)
    T.eq(rawget(GW.finishedCard.nextLine, "label"), "Weiter mit: 46-47 Feralas")
    T.eq(rawget(GW.finishedCard.feedback, "shown"), true)
  end,

  -- Spieltest: beim Skalieren rutschte das Fenster weg – die linke obere Ecke (Kopf) bleibt stehen
  -- Nutzerwunsch: mehr Tasten in der Tastenbelegung (Fenster, Weiter, Zurück, Guide wählen)
  ["Tasten: Weiter macht dasselbe wie der Fuß-Knopf"] = function()
    local n = { next = 0, loads = 0 }
    local GW = build(function(ns)
      ns.Adapter.IsReady = function() return true end
      ns.Adapter.NextStep = function() n.next = n.next + 1 end
      ns.Adapter.LoadNextGuide = function() n.loads = n.loads + 1 end
      ns.GuideMenu = { Open = function(_, anchor) n.menu = anchor end }
    end)
    GW.Refresh = function() end
    GW.previewIndex, GW.nextIsGuide, GW.endNoNext = nil, false, false
    RestedUI_Next()
    T.eq(n.next, 1, "nächster Schritt")
    GW.nextIsGuide = true
    RestedUI_Next()
    T.eq(n.loads, 1, "am Ende: nächster Guide")
    GW.nextIsGuide, GW.endNoNext = false, true
    RestedUI_Next()
    T.truthy(n.menu, "Ende ohne nächsten Guide: Guide-Menü")
    GW.endNoNext = false
    local fwd = 0
    GW.previewIndex, GW.Forward = 12, function() fwd = fwd + 1 end
    RestedUI_Next()
    T.eq(fwd, 1, "in der Vorschau: vorwärts")
    T.eq(n.next, 1)
  end,

  ["Tasten: Zurück und Guide wählen holen das Fenster aus dem Fokus-Modus"] = function()
    local n = { back = 0 }
    local GW, ns = build(function(ns)
      ns.Adapter.IsReady = function() return true end
      ns.GuideMenu = { Open = function(_, anchor) n.menu = anchor end }
      ns.FocusBar = { SetEnabled = function(_, on) ns.db.focus.enabled = on end }
    end)
    GW.Refresh = function() end
    GW.Back = function() n.back = n.back + 1 end
    local db = ns.db
    db.focus.enabled, db.window.shown = true, false
    RestedUI_Back()
    T.eq(n.back, 1)
    T.eq(db.focus.enabled, false, "Fokus-Modus aus")
    T.eq(db.window.shown, true, "Fenster wieder da")
    db.window.shown = false
    RestedUI_ChooseGuide()
    T.eq(db.window.shown, true)
    T.eq(n.menu, GW.titleButton, "Menü am Guide-Titel")
  end,

  ["Tasten: Fenster ein/aus; ohne RestedXP tun alle nichts"] = function()
    local ready, n = true, { next = 0 }
    local GW, ns = build(function(ns)
      ns.Adapter.IsReady = function() return ready end
      ns.Adapter.NextStep = function() n.next = n.next + 1 end
      ns.FocusBar = { SetEnabled = function(_, on) ns.db.focus.enabled = on end }
    end)
    GW.Refresh = function() end
    local db = ns.db
    db.window.shown = true
    RestedUI_ToggleWindow()
    T.eq(db.window.shown, false)
    RestedUI_ToggleWindow()
    T.eq(db.window.shown, true)
    -- im Fokus-Modus ist das Fenster weg: die Taste holt es zurück, statt es „auszuschalten“
    db.focus.enabled = true
    RestedUI_ToggleWindow()
    T.eq(db.focus.enabled, false, "Fokus-Modus aus")
    T.eq(db.window.shown, true, "Fenster da")
    ready = false
    RestedUI_ToggleWindow(); RestedUI_Next(); RestedUI_Back(); RestedUI_ChooseGuide()
    T.eq(db.window.shown, true)
    T.eq(n.next, 0)
  end,

  ["Tasten: jede Belegung in Bindings.xml hat einen Namen"] = function()
    local ns = load()
    local f = assert(io.open("RestedUI/Bindings.xml", "rb")); local xml = f:read("*a"); f:close()
    local count = 0
    for name, body in xml:gmatch('<Binding name="([^"]+)"[^>]*>([^<]*)') do
      count = count + 1
      T.truthy(type(_G["BINDING_NAME_" .. name]) == "string", "Name fehlt: " .. name)
      local fn = body:match("(RestedUI_%w+)%(%)")
      if not name:find("^CLICK ") then T.truthy(fn and type(_G[fn]) == "function", "Funktion fehlt: " .. name) end
    end
    T.eq(count, 6)
    T.eq(BINDING_HEADER_RESTEDUI, "RestedUI")
  end,
  ["Fenster skalieren: linke obere Ecke bleibt am selben Bildschirmort"] = function()
    local ns
    local GW = build(function(n) ns = n end)
    local G = dofile("tests/scalegeo.lua")
    for _, compact in ipairs({ 0, 26 }) do
      local f = G.Frame(300, 400, 1)
      GW.frame, GW.compactShift = f, compact
      ns.db.window.point = { "RIGHT", "UIParent", "RIGHT", -40, 0 }
      ns.db.window.scale = 1
      GW:PlaceWindow()
      local x, y = G.OnScreen(f.point, 300, 400, 1, "TOPLEFT")
      ns.db.window.scale = 0.7
      local ok, err = pcall(GW.ApplyScale, GW, true)
      T.truthy(ok, tostring(err))
      T.eq(f.scale, 0.7)
      local x2, y2 = G.OnScreen(f.point, 300, 400, 0.7, "TOPLEFT")
      T.truthy(math.abs(x - x2) < 1e-6 and math.abs(y - y2) < 1e-6, "Kompakt " .. compact .. ": " .. x .. "," .. y .. " ≠ " .. x2 .. "," .. y2)
      T.eq(ns.db.window.point[5] - compact, f.point[5], "gespeichert ist die Normal-Lage")
    end
    -- Profilwechsel: die Lage des neuen Profils gehört zu dessen Skalierung, nichts umrechnen
    ns.db.window.point = { "TOPLEFT", "UIParent", "TOPLEFT", 300, -200 }
    ns.db.window.scale = 1.4
    GW:ApplyScale()
    T.eq(GW.frame.scale, 1.4)
    T.eq(ns.db.window.point[4], 300); T.eq(ns.db.window.point[5], -200, "Profil-Lage unverändert")
  end,

  -- Gruppe einmal je Aufbau lesen (Karte: Stand je Ziel, Gruppen-Karte: wer wo ist)
  ["Gruppe wird je Aufbau einmal gelesen"] = function()
    local calls = 0
    build(function(ns, created)
      if created then
        calls = 0
        ns.Party = { Rows = function() calls = calls + 1; return {} end, TaskProgress = function() return {} end }
      end
    end)
    T.eq(calls, 1)
  end,

  -- Absicherung beim Aufteilen von Refresh: Kopf, Zurück-Knopf, Tab-Zeile in Kompakt
  ["Kopf: Guide-Titel und Schrittzahl"] = function()
    local GW = build()
    T.eq(GW.title.label, "Guide")
    T.truthy((GW.stepLabel.label or "") ~= "", "Schrittzahl gesetzt")
  end,

  ["Zurück: ohne früheren Schritt gedimmt, mit früherem bereit"] = function()
    T.eq(build().prevButton.alpha, 0.4)
    local GW = build(function(ns) ns.cdb.history = { key = "g", list = { 12, 50 } } end)
    T.eq(GW.prevButton.alpha, 1)
  end,

  ["Kompakt ohne Maus: Tab-Zeile mit dem Kopf versteckt"] = function()
    T.eq(build().tabBar.shown, true, "Normal: Tabs sichtbar")
    local GW = build(function(ns) ns.db.window.view = "compact" end)
    T.eq(GW.tabBar.shown, false)
  end,

  ["Fenster baut sich mit Schritt, Nebenbei und Danach auf"] = function()
    local GW = build()
    T.eq(GW.vm.main.index, 50)
    T.eq(GW.sideRows.used, 1, "eine Aufgabe unter Nebenbei")
    T.eq(GW.nextRows.used, 2, "zwei Zeilen unter Danach")
    T.truthy(GW.taskRows.used >= 1, "Aufgabe im Schritt")
  end,

  -- Aufbau Jetzt / Nebenbei / Danach (Nutzer 2026-12-07): jeder Block mit Überschrift
  ["Überschriften: Jetzt · Schritt 50, Nebenbei mit Anzahl, Danach"] = function()
    local GW = build()
    T.eq(GW.nowTitle.label, "Jetzt · Schritt 50")
    T.eq(GW.nowTitle.shown, true)
    T.eq(GW.sideTitle.label, "Nebenbei  ·  1 Aufgabe", "Anzahl auch unten")
    T.eq(GW.nextTitle.label, "Danach")
  end,

  ["Vorschau: Überschrift Schritt 12, kein Nebenbei"] = function()
    local GW = build(function(ns, created)
      if created then ns.GuideWindow.previewIndex, ns.GuideWindow.previewKey = 12, "g" end
    end)
    T.eq(GW.nowTitle.label, "Schritt 12")
    T.eq(GW.sideRows.used, 0)
  end,

  ["Nebenbei oben an: Leiste mit Anzahl, baut sich auf"] = function()
    local GW = build(function(ns) ns.db.window.sideTop = true end)
    T.eq(GW.sideRows.used, 1)
    T.eq(GW.sideTitle.label, "Nebenbei  ·  1 Aufgabe")
    T.eq(GW.nowTitle.label, "Jetzt · Schritt 50")
  end,

  ["Kompakt mit Maus: Danach außen baut sich auf"] = function()
    local GW = build(function(ns, created)
      ns.db.window.view = "compact"
      if created then ns.GuideWindow.hovered = true end
    end)
    T.eq(GW.nextRows.used, 2)
    T.eq(GW.nextTitle.label, "Danach")
  end,

  -- Was zusammengehört: Aufgaben einer Quest unter ihrem Namen, links ein Streifen in der Kartenfarbe
  ["Schritt mit zwei Quests: zwei Köpfe, zwei Streifen, Aufgabe ohne Quest frei"] = function()
    local GW = build(function(ns, created)
      if created then return end
      _G.C_QuestLog = { GetTitleForQuestID = function(id) return ({ [9] = "Pläne", [11] = "Seide" })[id] end }
      twoQuests(ns)
    end)
    T.eq(GW.taskRows.used, 4)
    T.eq(GW.cardHeads.used, 2)
    T.eq(GW.cardStripes.used, 2)
  end,

  ["Questnamen aus: keine Köpfe, Streifen bleiben"] = function()
    local GW = build(function(ns, created)
      if created then return end
      _G.C_QuestLog = { GetTitleForQuestID = function() return "Pläne" end }
      ns.db.window.questNames = false
      twoQuests(ns)
    end)
    T.eq(GW.cardHeads.used, 0)
    T.eq(GW.cardStripes.used, 2)
  end,

  ["ohne Questtitel (kein Questlog, kein Questie): Streifen ohne Kopf"] = function()
    local GW = build(function(ns, created)
      if created then return end
      _G.C_QuestLog = nil
      twoQuests(ns)
    end)
    T.eq(GW.cardHeads.used, 0)
    T.eq(GW.cardStripes.used, 2)
  end,
  ["Nebenbei: Kopf und Streifen je Quest, Questnamen aus → nur Streifen"] = function()
    local function titles(ns, created)
      if created then return end
      _G.C_QuestLog = { GetTitleForQuestID = function(id) return id == 7 and "Defias" or nil end }
    end
    local GW = build(titles)
    T.eq(GW.groupHeads.used, 1)
    T.eq(GW.sideStripes.used, 1)
    GW = build(function(ns, created) titles(ns, created); ns.db.window.questNames = false end)
    T.eq(GW.groupHeads.used, 0)
    T.eq(GW.sideStripes.used, 1)
  end,

  ["Danach: Streifen nur an Zeilen mit Questfarbe"] = function()
    local GW = build()
    T.eq(GW.nextStripes.used, 1, "Schritt 51 (Quest 7, Kartenfarbe), nicht Schritt 52")
  end,
  -- Review: Leiste oben eingeklappt und Questnamen aus → Gruppe ohne Kopf, ohne Aufgabe (leere Karte)
  ["Nebenbei oben eingeklappt, Questnamen aus: erste Aufgabe statt leerer Karte"] = function()
    local GW = build(function(ns, created)
      if created then return end
      _G.C_QuestLog = { GetTitleForQuestID = function(id) return id == 7 and "Defias" or nil end }
      ns.db.window.sideTop, ns.db.window.sideOpen, ns.db.window.questNames = true, false, false
    end)
    T.eq(GW.groupHeads.used, 0)
    T.eq(GW.sideRows.used, 1, "Aufgabe steht für die Quest")
    T.eq(GW.sideStripes.used, 1)
  end,

  -- Review: Trennlinie zwischen Questkopf und erster Aufgabe trennte, was zusammengehört
  ["Unter einem Questkopf keine Trennlinie über der ersten Aufgabe"] = function()
    local GW = build(function(ns, created)
      if created then return end
      _G.C_QuestLog = { GetTitleForQuestID = function(id) return ({ [9] = "Pläne", [11] = "Seide" })[id] end }
      twoQuests(ns)
    end)
    local rows = GW.taskRows.items
    T.eq(rows[1].sep.shown, false, "erste Aufgabe unter „Pläne“")
    T.truthy(rows[2].sep.shown ~= false, "zweite Aufgabe derselben Quest: Linie bleibt")
    T.truthy(rows[3].sep.shown ~= false, "Aufgabe ohne Quest: Linie bleibt")
    T.eq(rows[4].sep.shown, false, "erste Aufgabe unter „Seide“")
  end,

  -- Review: Danach-Zeilen von Quests ohne Kartenfarbe bekamen keinen Streifen (Jetzt/Nebenbei: „muted“)
  ["Danach: Streifen an jeder Zeile mit Quest, ohne Kartenfarbe gedämpft"] = function()
    local GW = build(function(ns, created)
      if created then return end
      ns.Adapter.GetUpcomingSteps = function()
        return { step(51, 7, "Gebt ab"), step(52, nil, "Fliegt", "fly"), step(53, 99, "Nehmt an", "accept") }
      end
    end)
    T.eq(GW.nextStripes.used, 2, "Quest 7 (Kartenfarbe) und Quest 99 (gedämpft), nicht der Flug")
  end,

  -- Spieltest Schlingendorntal II Schritt 54 (Rundweg): Kartenausschnitt am Gebiet, wenn es keinen Ort gibt
  ["Rundweg-Schritt: Kartenausschnitt am Gebiet"] = function()
    local shown
    build(function(ns, after)
      if after then return end
      ns.Adapter.main.area = { mapID = 1434, x = 30, y = 20 }
      ns.MapPreview = {
        Create = function() return anyObject() end, SetCardAlpha = function() end, SetTileAlpha = function() end, HEIGHT = 100,
        Show = function(_, o) shown = o; return true end,
      }
    end)
    T.truthy(shown, "Kartenausschnitt gezeigt")
    T.eq(shown and shown.mapID, 1434); T.eq(shown and shown.x, 0.3); T.eq(shown and shown.y, 0.2)
  end,
  -- Spieltest Flusslande 110: Karte im Fenster folgt dem Pfeil – auch wenn er im selben Schritt weiterspringt
  ["Kartenausschnitt folgt dem Pfeil im aktuellen Schritt"] = function()
    local shown, ns
    build(function(n, after)
      ns = n
      if after then return end
      n.Adapter.main.location = { mapID = 1, x = 54.4, y = 46.8 }
      n.Adapter.GetArrowTarget = function() return { stepIndex = 50, zone = 1, x = 0.309, y = 0.48 } end
      n.MapPreview = {
        Create = function() return anyObject() end, SetCardAlpha = function() end, SetTileAlpha = function() end, HEIGHT = 100,
        Show = function(_, o) shown = o; return true end,
      }
    end)
    T.near(shown.x, 0.309, 1e-9); T.near(shown.y, 0.48, 1e-9)
    ns.Adapter.GetArrowTarget = function() return { stepIndex = 50, zone = 1, x = 0.2, y = 0.3 } end
    ns.Fire(ns.E.NAV_CHANGED)
    T.near(shown.x, 0.2, 1e-9, "nächster Ort im selben Schritt")
  end,
  -- Profilwechsel/neue Schrift: offenes Zahnrad-Menü wird neu gebaut und wieder geöffnet, geschlossenes bleibt zu
  ["Zahnrad-Menü: Neuaufbau öffnet nur, was offen war"] = function()
    local ns, restore = load()
    local GW = ns.GuideWindow
    local opened = 0
    GW.OpenSettings = function() opened = opened + 1 end
    GW.gearButton = anyObject()
    local function popover(shown)
      return { IsShown = function() return shown end, Hide = function(self) self.hidden = true end }
    end
    local old = popover(true)
    GW.settings = old
    GW:RebuildSettings()
    T.truthy(old.hidden, "altes Menü versteckt")
    T.eq(GW.settings, nil); T.eq(opened, 1)
    GW.settings = popover(false)
    GW:RebuildSettings()
    T.eq(GW.settings, nil); T.eq(opened, 1)
    GW:RebuildSettings() -- ohne Menü: nichts zu tun
    T.eq(opened, 1)
    restore()
  end,
  -- im Fokus ist das Guide-Fenster versteckt: Einstellungen neben der Fokus-Leiste (nicht darunter, dort sitzt der Pfeil)
  ["Einstellungen docken im Fokus an die Fokus-Leiste"] = function()
    local ns, restore = load()
    local GW = ns.GuideWindow
    local at
    local function box(l, r)
      local o = anyObject()
      o.GetLeft = function() return l end; o.GetRight = function() return r end
      o.GetEffectiveScale = function() return 1 end; o.IsShown = function() return true end
      return o
    end
    _G.UIParent.GetWidth = function() return 1920 end
    GW.settings = anyObject()
    GW.settings.GetEffectiveScale = function() return 1 end
    GW.settings.GetWidth = function() return 300 end
    GW.settings.SetPoint = function(_, ...) at = { ... } end
    GW.frame = box(100, 400)
    ns.FocusBar = { frame = box(850, 1070) }
    ns.db.focus.enabled = true
    GW:DockSettings()
    T.eq(at[1], "TOPLEFT"); T.eq(at[2], ns.FocusBar.frame); T.eq(at[3], "TOPRIGHT")
    ns.db.focus.enabled = false
    GW:DockSettings()
    T.eq(at[2], GW.frame, "sonst am Fenster")
    restore()
  end,
  -- Kopf der Schrittkarte: Name wie im Spiel, Titel aus dem selbst Gelernten, Porträt geladen
  ["Kopf: Name wie im Spiel, Titel, Porträt"] = function()
    local GW = build(function(ns, created)
      if not created then return end
      ns.Adapter.main.npc = { id = 1234, name = "Sturmlanze" }
      ns.CreatureCache = { Name = function() return "Stormpike" end, Sub = function() return nil end,
                           Load = function() return true end }
      ns.NpcBook = { SubByName = function(_, n) return n == "Stormpike" and "Gastwirt" or nil end,
                     FieldStep = function() return false end, IndoorByName = function() return nil end }
    end)
    T.eq(GW.npcName.label, "Stormpike")
    T.eq(GW.chip.text.label, "Gastwirt")
    T.eq(GW.portrait.shown, true)
    T.eq(GW.modelId, 1234)
  end,

  -- Hinweiszeilen unter Aufgaben: XP-Stand mit Detail, falscher Heimatort als Titel
  ["Hinweis: XP-Stand unter dem Farmschritt"] = function()
    local GW = build(function(ns, created)
      if not created then return end
      ns.Adapter.main.tasks = { { kind = "xp", text = "Erreicht Stufe 20" } }
      ns.XPGoal = { ForTask = function() return { met = false, tone = "gold", progress = 0.5,
                                                   detail = "100 / 200 XP · about 3 mobs left" } end }
    end)
    T.truthy(rowWith(GW.taskRows, "repDetail", "100 / 200 XP · about 3 mobs left"), "XP-Zeile")
  end,

  -- Absicherung beim Aufteilen der Aufgabenzeile: erreichtes Ziel → Haken und eine Zeile, keine Leiste
  ["Hinweis: XP-Ziel erreicht → Haken, keine Leiste"] = function()
    local GW = build(function(ns, created)
      if not created then return end
      ns.Adapter.main.tasks = { { kind = "xp", text = "Erreicht Stufe 20" } }
      ns.XPGoal = { ForTask = function() return { met = true, title = "Stufe 20 erreicht", progress = 1,
                                                   detail = "200 / 200 XP" } end }
    end)
    local row = rowWith(GW.taskRows, "rep", "Stufe 20 erreicht")
    T.truthy(row, "Zeile da")
    T.eq(row.repIcon.shown, true, "Haken")
    T.eq(row.repTrack.shown, false, "keine Leiste")
    T.eq(row.repDetail.shown, false, "kein Stand")
  end,

  -- Guide-Text, der ein Ziel farbig nennt, steht als Hinweis unter diesem Ziel
  ["Ziel mit Guide-Hinweis: Hinweis unter dem Ziel"] = function()
    local hint = "|cFFFFD100Rote Tücher|r tragen die Defias"
    local GW = build(function(ns, created)
      if not created then return end
      ns.Adapter.main.tasks = {
        { kind = "collect", questId = 9, text = "Rote Tücher 2/10" },
        { kind = "complete", info = true, text = hint },
      }
    end)
    local row = rowWith(GW.taskRows, "note", hint)
    T.truthy(row, "Hinweis unter dem Ziel")
    T.eq(row.note.shown, true)
  end,

  ["Hinweis: Ruhestein zum falschen Heimatort"] = function()
    local GW = build(function(ns, created)
      if not created then return end
      ns.Adapter.main.tasks = { { kind = "hearth", text = "Ruhestein nach Die Nijelspitze" } }
      ns.Hearth.TaskWarning = function() return "Heimatort ist Beutebucht" end
    end)
    T.truthy(rowWith(GW.taskRows, "rep", "Heimatort ist Beutebucht"), "Warnzeile")
  end,

  -- Gruppe auf demselben Schritt: Stand je Ziel unter der Zielzeile
  ["Gruppe: Stand der Mitglieder unter dem Ziel"] = function()
    local GW = build(function(ns, created)
      if not created then return end
      twoQuests(ns)
      ns.Party = {
        Rows = function() return { { name = "Anna" } } end,
        TaskProgress = function(_, names)
          local out = {}
          for k = 1, #names do out[k] = k == 1 and { { name = "Anna" } } or {} end
          return out
        end,
        ProgressText = function() return "Anna 0/1" end, ClassHex = function() return "ffffff" end,
        Count = function() return "1" end, Label = function() return "Anna" end, StepLine = function() return "" end,
      }
    end)
    T.truthy(rowWith(GW.taskRows, "party", "Anna 0/1"), "Gruppenstand am ersten Ziel")
  end,
  -- Ruhestein-Hinweis unter der Karte: sichtbar und belegt Platz
  ["Ruhestein-Hinweis: sichtbar, Inhalt wird höher"] = function()
    local plain = build().scroll.contentHeight
    local GW = build(function(ns, created)
      if not created then return end
      ns.Hearth.CooldownLeft = function() return 372 end
      ns.Adapter.FindUpcomingHearth = function() return 54 end
    end)
    T.eq(GW.hearthShown, true)
    T.eq(GW.hearthText.shown, true)
    T.truthy(GW.scroll.contentHeight > plain, "Hinweis belegt Platz")
  end,

  -- im Flug: Leiste ganz oben, der Rest rückt nach unten
  ["Flugleiste: im Flug oben, Inhalt wird höher"] = function()
    local plain = build().scroll.contentHeight
    local GW = build(function(ns, created)
      if not created then return end
      ns.FlightTimes = { flying = true, Current = function() return { name = "Ratschet", left = 100, total = 200 } end }
    end)
    T.eq(GW.flightBar.shown, true)
    T.truthy(GW.scroll.contentHeight > plain, "Leiste belegt Platz")
  end,

  -- „Bevor du gehst“: Karte unter dem Schritt mit Ort im Titel und je Besorgung eine Zeile
  ["Bevor du gehst: Karte mit Ort und Besorgungen"] = function()
    local plain = build().scroll.contentHeight
    local GW = build(function(ns, created)
      if not created then return end
      ns.Departure = {
        Place = function(name) return name end,
        state = { visible = true, hub = "Beutebucht", reason = "Dein nächstes Ziel ist 665 m entfernt",
          items = { { kind = "vendor", text = "Nur 0 Taschenplätze frei", warn = true } }, ok = "Rest erledigt" },
      }
    end)
    T.eq(GW.depCard.shown, true)
    T.eq(GW.depCard.title.label, "Bevor du Beutebucht verlässt")
    T.truthy(rowWith(GW.depCard.rows, "text", "Nur 0 Taschenplätze frei"), "Besorgung als Zeile")
    T.truthy(GW.scroll.contentHeight > plain, "Karte belegt Platz")
  end,

  -- Guide-Tabs: eigene Zeile unter dem Kopf; Balken und Inhalt rücken um sie nach unten
  ["Tabs an: Balken und Inhalt rücken um die Tab-Zeile nach unten"] = function()
    local GW = build()
    local H = GW.TopHeight and GW:TopHeight()
    T.eq(H, 44 + 26 + 27)
    T.eq(GW.scrollTop, 44 + 26 + 27)
    T.eq(GW.tabBar and GW.tabBar.shown, true)
  end,

  ["Tabs aus: Lage wie bisher"] = function()
    local GW = build(function(ns, created) if not created then ns.db.window.guideTabs = false end end)
    T.eq(GW.scrollTop, 44 + 27)
    T.eq(GW.tabBar and GW.tabBar.shown, false)
  end,

  -- Schalter im Spiel umgelegt: sofort wieder die alte Lage
  ["Tabs im Spiel ausgeschaltet: Lage sofort wie bisher"] = function()
    local GW = build(function(ns, created)
      if not created then return end
      ns.GuideWindow:Refresh()
      ns.db.window.guideTabs = false
    end)
    T.eq(GW.scrollTop, 44 + 27)
  end,

  ["Ohne Guide: keine Tab-Zeile"] = function()
    local GW = build(function(ns, created)
      if created then return end
      ns.Adapter.GetGuide = function() return nil end
    end)
    T.eq(GW.tabBar and GW.tabBar.shown, false)
    T.eq(GW:TabsHeight(), 0)
  end,

  -- Kompakt (Nutzer): die Tabs sitzen oben in der abgetrennten Leiste beim Guide-Titel
  ["Kompakt: obere Leiste so hoch wie Kopf + Tabs + Balken"] = function()
    local GW = build(function(ns, created) if not created then ns.db.window.view = "compact" end end)
    T.eq(GW:ChromeDims().top, 44 + 26 + 27)
  end,

  -- letzter Schritt mit Nachfolger: Weiter-Knopf wird „Nächster Guide“
  -- Reddit: „Click here for a video guide“ tat mit RestedUI nichts. Linksklick auf die Zeile öffnet
  -- RestedXPs Fenster zum Kopieren der Adresse, die Maus darüber sagt es
  ["Link-Zeile: Linksklick öffnet die Adresse, Tooltip sagt es; andere Zeilen nicht"] = function()
    local ns, restore = load()
    local opened = {}
    ns.Adapter = { OpenLink = function(_, task) opened[#opened + 1] = task.url; return true end }
    local GW = ns.GuideWindow
    local link = { kind = "note", info = true, text = "Click here", url = "https://x" }
    GW.TaskRowClick({ task = link }, "LeftButton")
    GW.TaskRowClick({ task = { kind = "note", text = "Hinweis" } }, "LeftButton")
    GW.SmallRowClick({ ctx = { stepIndex = 3, task = link } }, "LeftButton")
    restore()
    T.eq(#opened, 2)
    T.eq(opened[1], "https://x")
    T.eq(GW.LinkTip(link), ns.L.LINK_TIP)
    T.eq(GW.LinkTip({ text = "Hinweis" }), nil)
    T.eq(GW.LinkTip(nil), nil)
    T.truthy(ns.L.LINK_TIP ~= "LINK_TIP")
  end,

  -- Gegenstände anklickbar (Spec 2026-12-11): Klick sucht im offenen Auktionshaus, mehrere → Auswahl
  ["Gegenstand: Klick bei offenem AH sucht, mehrere → Auswahl, aus → wie bisher"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/UI/Shopping.lua", ns)
    local searched, choices, opened = {}, nil, 0
    ns.Shopping.IsAHOpen = function() return true end
    ns.Shopping.Search = function(item) searched[#searched + 1] = item.id; return true end
    ns.ContextMenu = { OpenChoices = function(_, list) choices = list end }
    ns.Adapter = { OpenLink = function() opened = opened + 1; return true end }
    local GW = ns.GuideWindow
    local one = { kind = "collect", items = { { id = 21072, name = "Fisch" } } }
    local two = { kind = "note", items = { { id = 1, name = "Öl" }, { id = 2, name = "Fisch" } } }
    GW.TaskRowClick({ task = one }, "LeftButton")
    GW.TaskRowClick({ task = two }, "LeftButton")
    GW.SmallRowClick({ ctx = { stepIndex = 48, task = one } }, "LeftButton")
    ns.db.window.itemClicks = false
    GW.TaskRowClick({ task = one }, "LeftButton")
    GW.TaskRowClick({ task = { url = "https://x", items = one.items } }, "LeftButton")
    restore()
    T.eq(table.concat(searched, ","), "21072,21072", "Hauptzeile und Nebenbei suchen, aus → nicht")
    T.eq(#choices, 2)
    T.eq(opened, 1, "Link-Zeile öffnet weiter ihren Link")
  end,

  ["Gegenstand: in Danach bleibt Linksklick die Vorschau"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/UI/Shopping.lua", ns)
    local searched, preview = 0, nil
    ns.Shopping.IsAHOpen = function() return true end
    ns.Shopping.Search = function() searched = searched + 1; return true end
    local GW = ns.GuideWindow
    GW.ShowPreview = function(_, i) preview = i end
    GW.SmallRowClick({ ctx = { stepIndex = 51, preview = true, task = { items = { { id = 1 } } } } }, "LeftButton")
    restore()
    T.eq(preview, 51); T.eq(searched, 0)
  end,

  ["Kleine Zeile: Linksklick in Danach bleibt Vorschau, auch mit Adresse"] = function()
    local ns, restore = load()
    local opened, preview = 0, nil
    ns.Adapter = { OpenLink = function() opened = opened + 1; return true end }
    local GW = ns.GuideWindow
    GW.ShowPreview = function(_, i) preview = i end
    GW.SmallRowClick({ ctx = { stepIndex = 51, preview = true, task = { url = "https://x" } } }, "LeftButton")
    restore()
    T.eq(preview, 51)
    T.eq(opened, 0)
  end,

  -- Reddit: „Deckkraft macht nur die Ränder durchsichtig“. Karten liegen auf dem Fenstergrund – ihre Fläche
  -- doppelt ausblenden (wie Zygors stepbackalpha), Knöpfe/Balken/Tabs folgen über W.surface
  ["Deckkraft: Karten mit Wert², Fenster mit Wert, Knöpfe folgen"] = function()
    local fills = {}
    build(function(ns, created)
      if not created then ns.db.window.bgAlpha = 0.5; return end
      local GW = ns.GuideWindow
      GW.card.SetFill = function(_, _, a) fills.card = a end
      GW.sideCard.SetFill = function(_, _, a) fills.side = a end
      GW.frame.SetFill = function(_, _, a) fills.frame = a end
      -- Spieltest: der Rand ist eine volle Fläche unter der Füllung – blieb er deckend, blieb die Karte dunkel
      GW.card.SetBorder = function(_, tok, a) fills.cardBorder, fills.cardTok = a, tok end
      GW.nextCard.SetBorder = function(_, _, a) fills.nextBorder = a end
      local outline = GW.card.UseOutline
      GW.card.UseOutline = function(self) fills.outline = true; if outline then outline(self) end end
      GW:ApplyAppearance()
      fills.surface = ns.W.surface
      fills.hl1 = GW.HairlineAlpha and GW.HairlineAlpha(1)
      fills.followsNext = GW.nextButton._followOpacity
      fills.followsBar = GW.progress._followOpacity
    end)
    T.near(fills.frame, 0.5)
    T.near(fills.card, 0.25)
    T.near(fills.side, 0.25)
    -- Spieltest 40 %: Karten hoben sich erst ab 70 % ab → echte Umrisslinie. Dunkle Linie ging vor dunklem Gras
    -- unter (gemessen 22 gegen 19) → helle Haarlinie: 8 % bei voller Deckkraft (≈ bisheriges Grau), kräftiger je
    -- durchsichtiger das Fenster
    T.eq(fills.outline, true, "Karte mit Umrisslinie")
    T.eq(fills.cardTok, "hairline")
    T.near(fills.cardBorder or 1, 0.13, nil, "Haarlinie der Schrittkarte")
    T.near(fills.nextBorder or 1, 0.13, nil, "Haarlinie der Danach-Karte")
    T.near(fills.hl1 or 0, 0.08, nil, "volle Deckkraft wie bisher")
    T.near(fills.surface, 0.5)
    T.eq(fills.followsNext, true)
    T.eq(fills.followsBar, true)
  end,

  ["Weiter-Knopf am Guide-Ende: Nächster Guide"] = function()
    local GW = build(function(ns, created)
      if created then return end
      ns.Adapter.GetGuide = function() return { key = "g", displayName = "Guide", stepCount = 50, next = "g2" } end
    end)
    T.eq(GW.nextIsGuide, true)
    T.eq(GW.endNoNext, false)
  end,

  ["Ohne Guide: Hinweis statt Inhalt"] = function()
    local GW = build(function(ns, created)
      if created then return end
      ns.Adapter.GetGuide = function() return nil end
    end)
    T.eq(GW.empty.shown, true)
    T.eq(GW.scroll.shown, false)
  end,

  -- Spieltest Profilwechsel: Guide kurz weg → letzte Anzeige bleibt stehen
  ["Guide kurz weg: letzte Anzeige bleibt"] = function()
    local GW = build(function(ns, created)
      if not created then return end
      ns.GuideWindow:Refresh()
      ns.Adapter.GetGuide = function() return nil end
    end)
    T.eq(GW.vm.state, "ok")
    T.truthy(GW.empty.shown ~= true, "kein leerer Hinweis")
  end,
  -- Karte „Noch nicht verfügbar“ (Nutzerwunsch: wie ein kleiner Schritt) – headless durchzeichnen
  ["Wartekarte: Kopf, Gruppen, Zeilen, leise Textaktion; danach normale Karte ohne Wartereste"] = function()
    local wait = {
      kind = "wait", questId = 95183, missingName = "Step Eins: Stein", quest = { name = "Step Eins: Stein" },
      starter = { kind = "npc", name = "Hamur", uiMap = 1453 }, location = { wx = 1 },
      waitFor = {
        { name = "Macht gibt recht", ready = false, finisher = { kind = "npc", name = "Clugfist", uiMap = 1453 } },
        { name = "Unwürdig Feldherr", ready = true, finisher = { kind = "npc", name = "Clugfist", uiMap = 1453 } },
      },
      goal = { location = { wx = 2 } },
    }
    local normal = { kind = "complete", questId = 1301, missingName = "James Hyal", quest = { name = "James Hyal" },
                     chainNames = { "James Hyal" }, starter = { name = "Connor" }, location = { wx = 1 } }
    local presteps = { wait, normal }
    local GW = build(function(n, built) if built then n.QuestService = { presteps = presteps } end end)
    local ps = GW.prestep
    T.eq(rawget(ps.kicker, "label"), "Noch nicht verfügbar")
    T.eq(rawget(ps.more, "label"), "+1"); T.eq(ps.more.shown, true)
    T.eq(rawget(ps.title, "label"), "Step Eins: Stein")
    T.eq(ps.heads.used, 2, "eine Gruppe für Clugfist, eine für die Annahme")
    T.eq(ps.rows.used, 3)
    T.truthy(rowWith(ps.rows, "status", "fertig"), "Status „fertig“")
    T.truthy(rowWith(ps.rows, "name", "Step Eins: Stein"), "Annahme-Zeile")
    T.eq(ps.later.shown, true); T.eq(rawget(ps.later.label, "label"), "Später annehmen")
    T.eq(ps.guide.shown, true, "Vorquest fertig → Hinführen")
    T.eq(ps.skip.shown, false)
    -- dieselbe Karte als „Quest fehlt“: keine Reste der Wartekarte
    table.remove(presteps, 1)
    local ok, err = pcall(function() GW:Refresh() end)
    T.truthy(ok, tostring(err))
    T.eq(ps.kicker.shown, false); T.eq(ps.later.shown, false); T.eq(ps.heads.used, 0); T.eq(ps.rows.used, 0)
    T.eq(ps.skip.shown, true)
    T.truthy(tostring(rawget(ps.title, "label")):find("James Hyal", 1, true), "Titel der normalen Karte")
  end,
}
