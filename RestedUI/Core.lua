local ADDON, ns = ...

-- Event-Namen des RestedUI-Busses ----------------------------------------
ns.E = {}
for _, name in ipairs({ "GUIDE_CHANGED", "STEP_CHANGED", "TASKS_UPDATED", "ADAPTER_READY", "ADAPTER_FAILED", "WINDOW_MOVED", "APPEARANCE_CHANGED", "NAV_CHANGED", "PRESTEP_CHANGED", "VISIBILITY_CHANGED", "FLIGHT_CHANGED" }) do
  ns.E[name] = name
end

-- Event-Bus --------------------------------------------------------------
local listeners = {}

-- Letzte Fehler für /rui debug (WoW blendet Lua-Fehler standardmäßig aus)
ns.errors = {}

local function report(err)
  table.insert(ns.errors, tostring(err))
  if #ns.errors > 5 then table.remove(ns.errors, 1) end
  if type(geterrorhandler) == "function" then
    geterrorhandler()(err)
  else
    print("RestedUI error: " .. tostring(err))
  end
end
ns.ReportError = report

function ns.On(event, fn)
  local list = listeners[event]
  if not list then
    list = {}
    listeners[event] = list
  end
  for i = 1, #list do
    if list[i] == fn then return end
  end
  list[#list + 1] = fn
end

-- fn höchstens einmal pro Frame: RestedXP meldet Guide, Schritt und Aufgaben oft im selben Frame, neu
-- aufgebaut wird einmal im nächsten
function ns.Coalesce(fn)
  local queued = false
  local function run()
    queued = false
    local ok, err = pcall(fn)
    if not ok then ns.ReportError(err) end
  end
  return function()
    if queued then return end
    queued = true
    C_Timer.After(0, run)
  end
end

-- Kampfsperre des Spiels: geschützte Rahmen (sichere Knöpfe, angedockte Fenster) dürfen sich dann nicht ändern
function ns.InCombat() return InCombatLockdown and InCombatLockdown() end

-- Lage eines Punkts im Rahmen: 0 links/unten, 1 rechts/oben, 0.5 Mitte
local function pointFrac(p)
  local fx = p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5
  local fy = p:find("TOP") and 1 or p:find("BOTTOM") and 0 or 0.5
  return fx, fy
end

-- Der Versatz eines Ankers zählt in Einheiten des Rahmens: SetScale allein schiebt ihn zum Bezugspunkt hin
-- (Spieltest: Pfeil rutschte beim Verkleinern nach oben). Rechnet den Versatz so um, dass der Drehpunkt
-- (pivot, z. B. "CENTER") des Rahmens (w×h, ungeskaliert) am selben Bildschirmort bleibt; Anker bleiben gleich.
function ns.ScaledPoint(point, w, h, old, new, pivot)
  if not point then return nil end
  local q = { point[1], point[2], point[3], point[4], point[5] }
  if not (old and new and old > 0 and new > 0) or old == new then return q end
  local ax, ay = pointFrac(point[1])
  local px, py = pointFrac(pivot)
  local dx, dy = (px - ax) * w, (py - ay) * h
  local k = old / new
  q[4], q[5] = (point[4] + dx) * k - dx, (point[5] + dy) * k - dy
  return q
end

function ns.Off(event, fn)
  local list = listeners[event]
  if not list then return end
  for i = #list, 1, -1 do
    if list[i] == fn then table.remove(list, i) end
  end
end

function ns.Fire(event, ...)
  local list = listeners[event]
  if not list then return end
  -- Kopie, damit On/Off während des Feuerns nichts durcheinanderbringt
  local copy = {}
  for i = 1, #list do copy[i] = list[i] end
  for i = 1, #copy do
    local ok, err = pcall(copy[i], ...)
    if not ok then report(err) end
  end
end

-- SavedVariables ---------------------------------------------------------
local function deepCopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = deepCopy(x) end
  return t
end

-- Pfeil, Kartenlinien und Zielringe nur mit sichtbarem Guide-Fenster (wie Zygor: Fenster aus → alles weg).
-- Pfeil und Weg auf der Karte sind getrennte Schalter (wie Zygor/RestedXP); die Navigation rechnet, solange
-- einer von beiden an ist. RestedXPs eigene Navigation bleibt immer aus (Nutzer: Pfeil aus = gar kein Pfeil).
-- Schritt, zu dem der Navigator führt (state.goal: Ziel, nicht der Zwischenpunkt des Pfeils wie Flugmeister oder
-- Anleger), oder nil
function ns.NavGoalStep(state)
  local g = state and (state.goal or state.point)
  return g and g.stepIndex or nil
end

function ns.NavShown()
  local db = ns.db
  return (db and (db.nav.arrow or db.nav.mapLine) and db.window.shown ~= false) and true or false
end

function ns.ArrowShown()
  local db = ns.db
  return (db and db.nav.arrow and db.window.shown ~= false) and true or false
end

-- Questgebiete auf der Karte: eigene Option, unabhängig vom Pfeil (Nutzer-Meldung: Pfeil aus → Gebiete weg);
-- „alles ausblenden“ (Minimap-Knopf) gilt auch für sie
function ns.AreasShown()
  local db = ns.db
  return (db and db.nav.areas and db.window.shown ~= false) and true or false
end

-- Fokusleiste: schmale Form des Guides, also ebenfalls nur bei sichtbarem Guide (Fokus-Modus bleibt gemerkt)
function ns.FocusShown()
  local db = ns.db
  return (db and db.focus.enabled and db.window.shown ~= false) and true or false
end

-- Fokus an/aus (Taste, /rui focus, Pille, Profile) gleicht die Ansicht ab: Fokus merkt sich die vorige
-- Ansicht und kehrt beim Verlassen dorthin zurück. Rückgabe: neue Ansicht, gemerkte Ansicht
function ns.ViewOnFocus(enabled, view, last)
  if enabled then
    if view ~= "focus" then last = view end
    return "focus", last
  end
  if view == "focus" then return last or "normal", last end
  return view, last
end

-- Ansicht wählen (Einstellung „Ansicht“)
function ns.SetView(v)
  local db = ns.db
  if v == "focus" then
    db.window.view = db.window.lastView or "normal" -- die Auswahl hat schon „focus“ geschrieben
    if ns.FocusBar then ns.FocusBar:SetEnabled(true) end
    return
  end
  db.window.view, db.window.lastView = v, v
  if db.focus.enabled and ns.FocusBar then ns.FocusBar:SetEnabled(false) end
  if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
end

-- Guide-Fenster: sichtbar, solange der Guide gezeigt wird und der Fokus-Modus aus ist (im Fokus übernehmen
-- Pille und Pfeil; Nutzer-Kommentar: Fenster, Pille und Pfeil sagten dasselbe)
function ns.WindowShown()
  local db = ns.db
  return (db and db.window.shown ~= false and not db.focus.enabled) and true or false
end

function ns.ApplyDefaults(tbl, defaults)
  for k, v in pairs(defaults) do
    if tbl[k] == nil then
      tbl[k] = deepCopy(v)
    elseif type(v) == "table" and type(tbl[k]) == "table" then
      ns.ApplyDefaults(tbl[k], v)
    end
  end
  return tbl
end

ns.DEFAULTS = {
  window = {
    point = { "RIGHT", "UIParent", "RIGHT", -40, 0 }, scale = 1, locked = false, collapsed = false, shown = true,
    -- width/height = nil: Standardbreite und automatische Höhe
    fontSize = "normal", bgAlpha = 1, nextCount = 3, showSide = true, mapPreview = true,
    -- Aussehen und Schriftart (Spec 2026-12-07): Modern bleibt Standard, Schrift „Passend zum Aussehen“
    skin = "modern", fontFace = "auto",
    departure = true, -- „Bevor du gehst“
    party = true, -- Gruppe (Party Steps)
    -- Nutzer-Kommentare (CurseForge): Nebenbei oben (zugeklappt), Schrittnummern, Questnamen, Guide-Auswahl am Titel
    sideTop = false, sideOpen = false, stepNumbers = true, questNames = true, xpProgress = true, guideHint = true, guideTabs = true, guideProgress = true, guideReopen = true, guardPlace = true, bankSkip = true, stepState = true, travelSkip = true, cleanup = true, portrait = true,
    -- Ansicht: "normal", "compact" (Bedienung nur bei Maus) oder "focus" (Pille + Pfeil)
    view = "normal",
    -- Haken vor jeder Aufgabe, Klick hakt von Hand ab; Erledigtes bleibt abgehakt stehen (Nutzerwunsch)
    ticks = true,
    -- Flugleiste oben im Fenster während des Flugs (Nutzer-Kommentar: Fluguhr fehlte)
    flightBar = true,
    charHint = true,
    gameNames = true,
    -- Gegenstände anklickbar und Einkaufsliste am Auktionshaus (Spec 2026-12-11)
    itemClicks = true,
    shoppingList = true,
  },
  focus = { enabled = false, rightClick = true, point = { "TOP", "UIParent", "TOP", 0, -14 } },
  showRXPWindow = false,
  failNoticeForVersion = nil,
  -- Navigation; Schwellwerte gehen direkt an ns.Route.Plan
  nav = {
    arrow = true, mapLine = true, areas = true, nextPins = true, patrols = true, hearthDetour = true, arrowCurrent = true, arrowScale = 1, arrowColor = "gold",
    arrowPoint = { "TOP", "UIParent", "TOP", 0, -120 },
    minSaveSec = 0, learnRadius = 150, learnMaxDetourSec = 60,
  },
  -- Quest-Check
  quest = { enabled = true, maxTimeOnlySec = 180, fallbackMinPerLevel = 45 },
  -- Optionen
  minimap = { angle = 200, hide = false },
}
ns.CDEFAULTS = { skippedQuests = {}, hearth = {}, departure = {}, tabs = { list = {}, active = 1 } }

-- Anpassungswerte (Zahnrad-Menü schaltet zyklisch durch)
ns.FONT_SIZES = { "small", "normal", "large" }
ns.FONT_SCALE = { small = 0.9, normal = 1, large = 1.15 }
-- bis 20 % (Spieltest: darunter nicht lesbar; Textschatten sah nicht gut aus)
ns.NEXT_COUNTS = { 0, 1, 2, 3, 4, 5 }

-- Rückfrage „Oberfläche neu laden?“ (Aussehen wechselt nur per Reload): onAccept speichert vorher,
-- onCancel stellt die Anzeige zurück
function ns.AskReload(text, onAccept, onCancel)
  if not (StaticPopupDialogs and StaticPopup_Show) then return end
  StaticPopupDialogs["RESTEDUI_RELOAD"] = {
    text = "%s", button1 = ns.L.RELOAD_NOW, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    preferredIndex = 3,
    OnAccept = function()
      if onAccept then onAccept() end
      if ReloadUI then ReloadUI() end
    end,
    OnCancel = function() if onCancel then onCancel() end end,
  }
  StaticPopup_Show("RESTEDUI_RELOAD", tostring(text))
end

-- Version aus der .toc (## Version) für Info-Seite und Optionsfenster
function ns.Version()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  if not get then return "?" end
  local ok, v = pcall(get, ADDON, "Version")
  return (ok and type(v) == "string" and v ~= "") and v or "?"
end

-- Slash-Befehle ------------------------------------------------------------
local SLASH_ACTIONS = { focus = true, rxp = true, reset = true, help = true, debug = true, unskip = true, options = true,
  fonts = true }

function ns.ParseSlash(msg)
  local cmd = tostring(msg or ""):match("^%s*(%S*)") or ""
  cmd = cmd:lower()
  if cmd == "" then return "toggle" end
  if SLASH_ACTIONS[cmd] then return cmd end
  -- nur in der Entwickler-Fassung (RestedUI/Dev, nicht im Release)
  if ns.DevCommands and ns.DevCommands[cmd] then return "dev", cmd end
  return "help"
end

-- Bewusster Sprung zu einem Schritt: dessen übersprungene Quests vorher freigeben (sonst
-- springt RestedXP sofort weiter), dann RestedXP auf den Schritt setzen
function ns.JumpToStep(index)
  if ns.QuestService and ns.QuestService.deps then
    local ok, err = pcall(ns.QuestService.ReleaseForStep, ns.QuestService, index)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
  ns.Adapter:GoToStep(index)
end

function ns.SetRXPWindowShown(show)
  ns.db.showRXPWindow = show and true or false
  if ns.Adapter and ns.Adapter:IsReady() then
    ns.Adapter:SetRXPWindowVisible(ns.db.showRXPWindow)
  end
  if ns.GuideWindow and ns.GuideWindow.UpdateSettings then ns.GuideWindow:UpdateSettings() end
end

function ns.HandleSlash(msg)
  local action, cmd = ns.ParseSlash(msg)
  if action == "dev" then
    ns.DevCommands[cmd]()
    return
  end
  if action == "debug" then
    if ns.DebugDump then ns.DebugDump() end
    return
  end
  if action == "fonts" then -- Diagnose der Schriftprüfung (welche Schrift warum fehlt)
    if ns.W and ns.W.FontReport then for _, line in ipairs(ns.W.FontReport()) do print(line) end end
    return
  end
  if not (ns.Adapter and ns.Adapter:IsReady()) and action ~= "help" then
    print(string.format(ns.L.FAIL_NOTICE, ns.Adapter and ns.Adapter:GetRXPVersion() or "?"))
    return
  end
  if action == "toggle" then
    ns.GuideWindow:Toggle()
  elseif action == "focus" then
    ns.FocusBar:SetEnabled(not ns.db.focus.enabled)
  elseif action == "rxp" then
    ns.SetRXPWindowShown(not ns.db.showRXPWindow)
  elseif action == "reset" then
    ns.GuideWindow:ResetPosition()
    ns.FocusBar:ResetPosition()
  elseif action == "unskip" then
    local n = ns.QuestService and ns.QuestService.deps and ns.QuestService:Unskip() or 0
    print(string.format(ns.L.UNSKIPPED, n))
  elseif action == "options" then
    if ns.OptionsWindow then ns.OptionsWindow:Open() end
  else
    for line in tostring(ns.L.HELP):gmatch("[^\n]+") do print(line) end
  end
end

function RestedUI_ToggleFocus()
  if not (ns.Adapter and ns.Adapter:IsReady()) then return end
  if ns.FocusBar and ns.db then ns.FocusBar:SetEnabled(not ns.db.focus.enabled) end
end

-- Tastenbelegung (Bindings.xml): dieselben Wege wie die Knöpfe im Fenster; ohne RestedXP nichts tun
local function window()
  local gw = ns.Adapter and ns.Adapter:IsReady() and ns.GuideWindow
  return gw and gw.frame and gw or nil
end

-- im Fokus-Modus ist das Fenster weg: dann holt die Taste es zurück
function RestedUI_ToggleWindow()
  local gw = window()
  if not gw then return end
  if ns.db.focus.enabled then gw:Reveal() else gw:Toggle() end
end

function RestedUI_Next()
  local gw = window()
  if gw then gw:Next() end
end

function RestedUI_Back()
  local gw = window()
  if gw and gw:Reveal() then gw:Back() end
end

function RestedUI_ChooseGuide()
  local gw = window()
  if gw then gw:ChooseGuide() end
end

-- Verlauf besuchter Schritte (pro Charakter, pro Guide) für „Zurück“ -----------
function ns.RecordHistory()
  local A = ns.Adapter
  if not (A and A:IsReady() and ns.cdb and ns.History) then return end
  local guide, cur = A:GetGuide(), A:GetCurrentIndex()
  if not (guide and cur) then return end
  local h = ns.cdb.history
  if type(h) ~= "table" or h.key ~= guide.key then
    h = { key = guide.key, list = {} }
    ns.cdb.history = h
  end
  -- leere Sprungmarken/versteckte Schritte nie aufnehmen
  if A:GetStepAt(cur) then ns.History.Record(h.list, cur) end
end

-- Start ----------------------------------------------------------------------
function ns.Start()
  -- Einstellungen je Profil (wie RestedXP), Gelerntes für alle (ns.gdb), Charakterdaten (ns.cdb)
  ns.Profiles.Init()
  -- Aussehen vor dem Aufbau der Fenster (Wechsel nur per Reload, siehe ns.AskReload)
  if ns.Theme and ns.Theme.SetSkin then ns.Theme.SetSkin(ns.db.window.skin) end
  local freshChar = RestedUICharDB == nil
  RestedUICharDB = RestedUICharDB or {}
  ns.cdb = ns.ApplyDefaults(RestedUICharDB, ns.CDEFAULTS)
  ns.Profiles.MarkFresh(ns.cdb, freshChar)

  local ok, reason = ns.Adapter:Init()
  if not ok then
    local version = ns.Adapter:GetRXPVersion()
    if ns.gdb.failNoticeForVersion ~= version then
      print(string.format(ns.L.FAIL_NOTICE, version) .. " [" .. tostring(reason) .. "]")
      ns.gdb.failNoticeForVersion = version
    end
    return false
  end
  if ns.Adapter:IsRXPHiddenByUser() then
    print(ns.L.RXP_HIDDEN_HINT)
  end

  local started, err = pcall(function()
    -- Ansicht und Fokus-Schalter stimmen überein (ältere Einstellungen kannten nur den Fokus-Schalter)
    if ns.db.window.view == "focus" then ns.db.focus.enabled = true end
    ns.GuideWindow:Create()
    if ns.db.focus.enabled then ns.FocusBar:SetEnabled(true) end
    ns.Adapter:SetRXPWindowVisible(ns.db.showRXPWindow)
    ns.GuideWindow:Refresh()
  end)
  if not started then
    -- Anti-Ziel 1: niemand soll ohne Guide dastehen
    pcall(ns.Adapter.SetRXPWindowVisible, ns.Adapter, true)
    -- WoW zeigt Lua-Fehler standardmäßig nicht an, daher zusätzlich im Chat
    ns.startError = tostring(err)
    print(ns.L.START_ERROR .. " " .. ns.startError)
    report(err)
    return false
  end
  ns.On(ns.E.STEP_CHANGED, ns.RecordHistory)
  ns.On(ns.E.GUIDE_CHANGED, ns.RecordHistory)
  ns.RecordHistory()
  -- Andock-Leiste ist Zusatz: ihr Fehler darf das Guide-Fenster nicht stoppen
  if ns.Dock then
    local okDock, dockErr = pcall(ns.Dock.Start, ns.Dock)
    if not okDock then report(dockErr) end
  end
  ns.StartNavigation()
  local okQuest, questErr = pcall(ns.StartQuestCheck)
  if not okQuest then report(questErr) end
  local okOpt, optErr = pcall(ns.StartOptions)
  if not okOpt then report(optErr) end
  return true
end

-- Optionen: Minimap-Knopf und Eintrag in Blizzards AddOn-Einstellungen
function ns.StartOptions()
  if ns.MinimapButton then ns.MinimapButton:Create() end
  if not (CreateFrame and ns.W) then return end
  local panel = CreateFrame("Frame")
  panel.name = "RestedUI"
  local title = ns.W.Text(panel, 16, "semibold", "text")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("RestedUI")
  local open = ns.W.Button(panel, ns.L.OPT_OPEN, "primary", function()
    if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
    if ns.OptionsWindow then ns.OptionsWindow:Open() end
  end)
  open:SetSize(200, 30)
  open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
  -- RestedXPs compatibility.lua kann `Settings` durch einen Stub ersetzen → Funktionen prüfen
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, "RestedUI")
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end
end

-- Quest-Check: Dienst mit echten WoW-Funktionen verbinden
function ns.StartQuestCheck()
  -- Quest-Daten: Questie, wenn vorhanden – sonst aus allen RestedXP-Guides (kein Hinweis)
  local QS, QD = ns.QuestService, ns.QuestData
  if not (QS and QD and ns.QuestState and ns.XPRate) then return end
  if not QD:IsAvailable() then return end
  local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
  local rate = ns.XPRate.New()
  QS:SetDeps({
    adapter = ns.Adapter, questie = QD, state = ns.QuestState:Snapshot(),
    playerPos = function() return ns.Geo.PlayerPoint(HBD) end,
    worldOf = function(map, x, y) return ns.Geo.ZonePoint(HBD, map, x, y) end,
    travelSec = function(a, b)
      local run = ns.Geo.PlayerSpeed()
      local r = ns.Route.Plan(a, b, ns.Adapter:GetFlightNodes(),
        function(x, y) return ns.Adapter:GetFlightTime(x, y) end, (run and run > 0) and run or 7, ns.db.nav)
      return r.total or 0
    end,
    xpPerMin = function()
      return rate:PerMinute((UnitXPMax("player") or 0) / ns.db.quest.fallbackMinPerLevel)
    end,
    cdb = function() return ns.cdb end,
    settings = function() return ns.db.quest end,
    playerMasks = function()
      local q = ns.QuestieData
      return q and q.PlayerMasks and q:PlayerMasks() or nil
    end,
  })

  -- XP-Rate: kumulierte XP über Stufenaufstiege hinweg
  local total, lastXP, lastMax = 0, UnitXP("player"), UnitXPMax("player")
  rate:Sample(GetTime(), 0)
  local function onXP()
    local xp, max = UnitXP("player"), UnitXPMax("player")
    local delta = xp - lastXP
    if delta < 0 then delta = delta + lastMax end
    total, lastXP, lastMax = total + delta, xp, max
    rate:Sample(GetTime(), total)
  end

  local scheduled = false
  local function schedule()
    if scheduled then return end
    scheduled = true
    C_Timer.After(0.3, function()
      scheduled = false
      local ok, err = pcall(QS.Refresh, QS)
      if not ok then report(err) end
    end)
  end
  for _, e in ipairs({ "STEP_CHANGED", "GUIDE_CHANGED" }) do ns.On(ns.E[e], schedule) end
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("QUEST_LOG_UPDATE")
  ev:RegisterEvent("PLAYER_XP_UPDATE")
  ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_XP_UPDATE" then onXP() else schedule() end
  end)
  schedule()
end

-- Fehler abfangen und melden; true, wenn es lief
local function try(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then report(err) end
  return ok
end

-- Teil starten, falls geladen
local function startPart(name)
  local m = ns[name]
  if m then try(m.Start, m) end
end

-- Questie: NPC-Namen, Quest-NPCs und Kreaturen; Namenssuche im Hintergrund, danach neu zeichnen
-- (NPCs ohne Quest bekommen ihre Nummer)
local function connectQuestie(A)
  if not (ns.QuestieData and ns.QuestieData:IsAvailable()) then return end
  A:SetNpcNameLookup(function(id) return ns.QuestieData:GetNpcName(id) end)
  A:SetNpcResolver(function(task) return ns.QuestieData:GetTaskNpc(task) end)
  A:SetQuestCreatures(function(questId) return ns.QuestieData:GetQuestCreatures(questId) end)
  pcall(ns.QuestieData.StartNameIndex, ns.QuestieData, function()
    A:InvalidateSteps()
    if ns.GuideWindow and ns.GuideWindow.frame then pcall(ns.GuideWindow.Refresh, ns.GuideWindow) end
  end)
end

-- immer: selbst gelernte NPC-Nummern (ohne Questie die einzige Quelle für Porträts).
-- Questie hat Vorrang (Review: sonst gewänne ein gleichnamiger, zuletzt angesehener NPC gegen Questies
-- geprüfte Quest-NPC-Nummer): mit Questie dessen Namenssuche, nicht das selbst Gelernte
local function connectNpcBook(A)
  if not ns.NpcBook then return end
  pcall(ns.NpcBook.Start)
  A:SetNpcIdLookup(function(name)
    if ns.QuestData and ns.QuestData:HasQuestie() then
      return ns.QuestieData and ns.QuestieData.NpcIdByName and ns.QuestieData:NpcIdByName(name) or nil
    end
    return ns.NpcBook.IdByName(ns.gdb.npcs, name)
  end)
end

-- Pfeil mit Navigator; Karte nur mit laufendem Pfeil (sonst doppelte Pins neben RestedXPs eigenen),
-- RestedXPs Pfeil/Pins erst dann versteckt. true, wenn der Pfeil läuft.
local function startArrow(A)
  if not ns.Arrow then return false end
  if not try(function()
    ns.Arrow:ConnectNavigator()
    ns.Arrow:Create()
  end) then return false end
  startPart("MapOverlay")
  pcall(A.SetRXPNavigationVisible, A, false)
  return true
end

-- Navigation: eigener Pfeil + Karte. RestedXPs Pfeil/Pins werden nur
-- versteckt, wenn unser Pfeil wirklich läuft (sonst stünde der Spieler ohne Pfeil da).
function ns.StartNavigation()
  local A = ns.Adapter
  connectQuestie(A)
  connectNpcBook(A)
  startPart("FlightTimes") -- Flugzeiten selbst messen (auch ohne Pfeil), für Fenster, Pfeil und Wegplanung
  local arrowOk = startArrow(A)
  startPart("Gossip")      -- Heimat setzen wie Zygor: Gastwirt ansprechen → Bestätigungsdialog
  startPart("NpcMarker")   -- Stern auf dem NPC des Schritts (Taste und Knopf im Guide-Fenster)
  startPart("Departure")   -- „Bevor du gehst“: was vor dem Aufbruch noch fehlt
  startPart("RepCheck")    -- Ruf geändert: Hinweise „Abgabe erst mit …“ neu zeichnen
  startPart("XPGoal")      -- XP-Farmschritt: eigener Stand und Mobs bis zum Ziel neu zeichnen
  -- Gruppe: Schritte der Mitglieder aus RestedXP; RestedXPs eigenes Gruppenfenster dann aus
  if ns.Party then
    startPart("Party")
    pcall(A.SetRXPPartyHidden, A, ns.Party.Enabled())
  end
  startPart("TaxiHint")    -- Flugziel auf der Flugkarte markieren
  ns.navigationReady = arrowOk
end

if CreateFrame then
  local loader = CreateFrame("Frame")
  loader:RegisterEvent("PLAYER_LOGIN")
  loader:SetScript("OnEvent", function() ns.Start() end)
end

BINDING_HEADER_RESTEDUI = "RestedUI"
BINDING_NAME_RESTEDUI_FOCUS = ns.L.BINDING_FOCUS
BINDING_NAME_RESTEDUI_WINDOW = ns.L.BINDING_WINDOW
BINDING_NAME_RESTEDUI_NEXT = ns.L.BINDING_NEXT
BINDING_NAME_RESTEDUI_BACK = ns.L.BINDING_BACK
BINDING_NAME_RESTEDUI_GUIDES = ns.L.BINDING_GUIDES
_G["BINDING_NAME_CLICK RestedUIMarkNpc:LeftButton"] = ns.L.BINDING_MARK_NPC

if SlashCmdList then
  SLASH_RESTEDUI1 = "/rui"
  SLASH_RESTEDUI2 = "/restedui"
  SlashCmdList.RESTEDUI = ns.HandleSlash
end

-- /rui debug: Zustand in den Chat schreiben, damit Spieler Fehler melden können.

local debugLines -- während /rui debug: Zeilen auch für die gespeicherten Daten (lesbar ohne Screenshot)
local function out(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  local line = table.concat(parts, " ")
  if debugLines then debugLines[#debugLines + 1] = line end
  print("|cffe6b24cRestedUI|r " .. line)
end

local function num(v)
  if type(v) ~= "number" then return tostring(v) end
  return string.format("%.1f", v)
end

local function call(obj, method)
  if not (obj and obj[method]) then return "n/a" end
  local ok, a, b, c, d = pcall(obj[method], obj)
  if not ok then return "err" end
  if method == "GetTextColor" then return string.format("%.2f/%.2f/%.2f/%.2f", a or 0, b or 0, c or 0, d or 0) end
  if method == "GetFont" then return tostring(a and a:match("[^\\]+$") or a) .. "@" .. num(b) end
  return num(a)
end

local function dumpText(name, fs)
  if not fs then out(name, "= nil"); return end
  out(name, string.format("text=%q shown=%s visible=%s alpha=%s eff=%s sw=%s w=%s h=%s font=%s color=%s layer=%s",
    tostring(fs.GetText and fs:GetText()), call(fs, "IsShown"), call(fs, "IsVisible"), call(fs, "GetAlpha"),
    call(fs, "GetEffectiveAlpha"), call(fs, "GetStringWidth"), call(fs, "GetWidth"), call(fs, "GetHeight"),
    call(fs, "GetFont"), call(fs, "GetTextColor"), call(fs, "GetDrawLayer")))
end

-- Route: Ziel, Abschnitte, Guide-Punkte davor (Spieltest Sümpfe des Elends: Linie über die Berge)
local function dumpRoute()
  local N, A = ns.Navigator, ns.Adapter
  local d, r = N and N.deps, N and N.route
  local function pt(p) return p and string.format("%s/%s/%s", num(p.wx), num(p.wy), tostring(p.instance)) or "nil" end
  local okT, target = pcall(function() return d and d.target() end)
  local okP, player = pcall(function() return d and d.playerPos() end)
  out("route player=" .. pt(okP and player or nil), "target=" .. pt(okT and target or nil),
    "mode=" .. tostring(r and r.mode), "total=" .. num(r and r.total), "leg=" .. tostring(N and N.leg))
  for i, l in ipairs(r and r.legs or {}) do
    out(string.format("  leg%d %s to=%s %s sec=%s", i, tostring(l.kind), tostring(l.to and l.to.name), pt(l.to), num(l.sec)))
  end
  local okV, via = pcall(function() return d and d.via and d.via() end)
  out("via deps=" .. (okV and (via and #via or "nil") or ("err " .. tostring(via))))
  for i, p in ipairs(okV and via or {}) do out("  via" .. i .. " " .. pt(p)) end
  if okV and via and okP and player and okT and target and ns.Route then
    out("via chosen=" .. pt(ns.Route.Via(player, target, via)))
  end
  if A and A.DebugArrowStep then
    local okS, lines = pcall(A.DebugArrowStep, A)
    for _, l in ipairs(okS and lines or { "arrowstep err " .. tostring(lines) }) do out(l) end
  end
end

-- Gruppe: Mitglieder, was RestedXP über sie weiß und was RestedUI daraus macht (Nutzer seirodomo: Multibox,
-- zweiter Charakter „ohne RestedXP“)
local function dumpParty()
  local A, P = ns.Adapter, ns.Party
  out(string.format("group inGroup=%s raid=%s num=%s enabled=%s", tostring(IsInGroup and IsInGroup()),
    tostring(IsInRaid and IsInRaid()), tostring(GetNumGroupMembers and GetNumGroupMembers()),
    tostring(P and P.Enabled and P.Enabled())))
  if A and A.DebugParty then
    local ok, lines = pcall(A.DebugParty, A)
    for _, l in ipairs(ok and lines or { "party err " .. tostring(lines) }) do out(l) end
  end
  for i = 1, 4 do
    local unit = "party" .. i
    local name, realm = UnitName and UnitName(unit)
    if name then
      local own = P and P.steps and P.steps[name]
      out(string.format("  %s name=%s realm=%s ownSteps=%s ownGuide=%s", unit, tostring(name), tostring(realm),
        tostring(type(own) == "table" and #own or nil), tostring(P and P.guides and P.guides[name])))
    end
  end
  if P and P.Rows then
    local ok, rows = pcall(P.Rows, P)
    for _, r in ipairs(ok and rows or {}) do
      out(string.format("  row %s status=%s index=%s guide=%s", tostring(r.name), tostring(r.status),
        tostring(r.index), tostring(r.guide)))
    end
  end
end

local dumpAll
function ns.DebugDump()
  debugLines = {}
  local okR, errR = pcall(dumpRoute)
  if not okR then out("route err " .. tostring(errR)) end
  local okG, errG = pcall(dumpParty)
  if not okG then out("group err " .. tostring(errG)) end
  if ns.Adapter and ns.Adapter.DebugGuideSteps then
    local okS, lines = pcall(ns.Adapter.DebugGuideSteps, ns.Adapter)
    for _, l in ipairs(okS and lines or { "guide err " .. tostring(lines) }) do out(l) end
  end
  local ok, err = pcall(dumpAll)
  if not ok then out("dump err " .. tostring(err)) end
  if ns.gdb then ns.gdb.prevDebug, ns.gdb.lastDebug = ns.gdb.lastDebug, debugLines end
  debugLines = nil
end

dumpAll = function()
  local A = ns.Adapter
  out("ready=" .. tostring(A and A:IsReady()), "rxp=" .. tostring(A and A:GetRXPVersion()))
  out("startError=" .. tostring(ns.startError))
  for i, e in ipairs(ns.errors or {}) do out("error" .. i .. ": " .. e) end
  if A and A.GetDebugInfo then
    local d = A:GetDebugInfo()
    out(string.format("RXPFrame present=%s shown=%s alpha=%s eff=%s hiddenByUs=%s hiddenByUser=%s",
      tostring(d.present), tostring(d.shown), num(d.alpha), num(d.effectiveAlpha),
      tostring(d.hiddenByUs), tostring(d.hiddenByUser)))
    out(string.format("RXP list visible=%s eff=%s v2Frames=%s alphaResets=%s now=%s",
      tostring(d.bottomVisible), num(d.bottomEffAlpha), tostring(d.v2Frames), tostring(d.alphaResets),
      num(GetTime and GetTime() or 0)))
    if d.lastReset then
      out(string.format("lastReset alpha=%s time=%s", num(d.lastReset.alpha), num(d.lastReset.time)))
      for line in tostring(d.lastReset.stack):gmatch("[^\n]+") do out("  " .. line) end
    end
  end
  local GW = ns.GuideWindow
  if not (GW and GW.frame) then out("GuideWindow: nicht erstellt"); return end
  local vm = GW.vm
  if vm and vm.main then
    local m = vm.main
    out(string.format("main index=%s tasks=%d npc=%s npcId=%s mapID=%s",
      tostring(m.index), #m.tasks, tostring(m.npc and m.npc.name), tostring(m.npc and m.npc.id),
      tostring(m.location and m.location.mapID)))
  end
  dumpText("title", GW.title)
  dumpText("npcName", GW.npcName)
  dumpText("chip", GW.chip and GW.chip.text)
  dumpText("prev", GW.prevButton and GW.prevButton.label)
  dumpText("next", GW.nextButton and GW.nextButton.label)
  dumpText("collapse", GW.collapseButton and GW.collapseButton.label)
  -- Vorschritte („Quest fehlt“): woher Questgeber und Ort kommen (Spieltest: Ziel am Stadtrand)
  local QS = ns.QuestService
  for i, p in ipairs(QS and QS.presteps or {}) do
    local s, loc = p.starter or {}, p.location or {}
    local hasQ = ns.QuestData and ns.QuestData:HasQuestie()
    local fromQuestie = hasQ and ns.QuestieData and ns.QuestieData:GetQuest(p.chain and p.chain[1] or p.questId) ~= nil
    out(string.format("prestep%d quest=%s first=%s guided=%s breadcrumb=%s src=%s starter=%s npc=%s map=%s x=%s y=%s world=%s/%s/%s loc=%s/%s/%s",
      i, tostring(p.questId), tostring(p.chain and p.chain[1]), tostring(p.guided), tostring(p.breadcrumb),
      fromQuestie and "questie" or "guide", tostring(s.name), tostring(s.id or s.npcId), tostring(s.uiMap),
      num(s.x), num(s.y), num(s.world and s.world.wx), num(s.world and s.world.wy), tostring(s.world and s.world.instance),
      num(loc.wx), num(loc.wy), tostring(loc.instance)))
    local starters = p.quest and p.quest.starters or {}
    for j, o in ipairs(starters) do
      if j > 6 then break end
      out(string.format("  starter%d %s npc=%s map=%s x=%s y=%s", j, tostring(o.name), tostring(o.id or o.npcId),
        tostring(o.uiMap), num(o.x), num(o.y)))
    end
  end
  local nav = ns.Navigator and ns.Navigator:GetState()
  if nav and nav.point then
    out(string.format("nav status=%s point=%s/%s/%s text=%s", tostring(nav.status), num(nav.point.wx), num(nav.point.wy),
      tostring(nav.point.instance), tostring(nav.point.text or nav.point.name)))
  end
  -- Flug laut RestedXP (Ziel, Flugzeit, Sekunden seit Abflug) und eigener Haken als Rückfall
  local okF, fi = pcall(ns.Adapter.GetFlightInfo, ns.Adapter)
  out(string.format("flight dest=%s sec=%s age=%s own=%s", tostring(okF and fi and fi.dest),
    tostring(okF and fi and fi.sec), okF and fi and string.format("%.0f", GetTime() - fi.started) or "-",
    tostring(ns.TaxiHint and ns.TaxiHint:DestId())))
  if ns.MapOverlay and ns.MapOverlay.DebugInfo then
    local okO, info = pcall(ns.MapOverlay.DebugInfo, ns.MapOverlay)
    out(okO and info or ("overlay error: " .. tostring(info)))
    if ns.MapOverlay.DebugDetail then
      local okD, detail = pcall(ns.MapOverlay.DebugDetail, ns.MapOverlay)
      out(okD and detail or ("overlay2 error: " .. tostring(detail)))
    end
    if ns.MapOverlay.DebugSegs then
      local okG, segsText = pcall(ns.MapOverlay.DebugSegs, ns.MapOverlay)
      out(okG and segsText or ("segs error: " .. tostring(segsText)))
    end
    if ns.MapOverlay.DebugPins then
      local okP, pins = pcall(ns.MapOverlay.DebugPins, ns.MapOverlay)
      out(okP and pins or ("pins error: " .. tostring(pins)))
    end
  end
  local gm = ns.GuideMenu and ns.GuideMenu.trace
  out("guidemenu " .. (gm and #gm > 0 and table.concat(gm, " | ") or "none"))
  local mc = ns.MapOverlay and ns.MapOverlay.lastClick
  out(mc and string.format("mapclick button=%s map=%s step=%s ok=%s did=%s err=%s", mc.button, tostring(mc.map),
    tostring(mc.step), tostring(mc.ok), tostring(mc.did), tostring(mc.err)) or "mapclick none")
  -- Porträt und Kartenvorschau
  if GW.portrait then
    out(string.format("portrait shown=%s visible=%s model=%s",
      call(GW.portrait, "IsShown"), call(GW.portrait, "IsVisible"), tostring(GW.model and GW.model.GetModelFileID
        and select(2, pcall(GW.model.GetModelFileID, GW.model)))))
  end
  local mp = GW.mapPreview
  if mp then
    local info = mp.info or {}
    out(string.format("map shown=%s visible=%s mapID=%s tiles=%s layer=%sx%s tile=%sx%s view=%sx%s holder=%sx%s map=%sx%s",
      call(mp, "IsShown"), call(mp, "IsVisible"), tostring(mp.mapID), tostring(info.count),
      tostring(info.layerW), tostring(info.layerH), tostring(info.tileW), tostring(info.tileH),
      call(mp, "GetWidth"), call(mp, "GetHeight"), call(mp.holder, "GetWidth"), call(mp.holder, "GetHeight"),
      num(mp.mapW), num(mp.mapH)))
    local hl, ht = mp.holder:GetLeft(), mp.holder:GetTop()
    local fl, ft = mp:GetLeft(), mp:GetTop()
    out(string.format("map holderOff=%s/%s level=%s/%s ringVisible=%s",
      num(hl and fl and hl - fl), num(ht and ft and ht - ft), call(mp, "GetFrameLevel"),
      call(mp.holder, "GetFrameLevel"), call(mp.ring, "IsVisible")))
    local t = mp.tiles and mp.tiles[1]
    if t then
      out(string.format("tile1 tex=%s shown=%s visible=%s w=%s h=%s alpha=%s",
        tostring(t:GetTexture()), call(t, "IsShown"), call(t, "IsVisible"), call(t, "GetWidth"),
        call(t, "GetHeight"), call(t, "GetAlpha")))
    end
  end
  -- Ruf-Hinweis: jede Station je Abgabe/Annahme der aktiven Schritte
  out("RepCheck=" .. tostring(ns.RepCheck ~= nil))
  if ns.RepCheck and A then
    local okS, steps = pcall(A.GetActiveSteps, A)
    for _, s in ipairs(okS and steps or {}) do
      for _, t in ipairs(s.tasks or {}) do
        if t.kind == "turnin" or t.kind == "accept" or t.kind == "complete" or t.repGoal then
          local ok, line = pcall(ns.RepCheck.Diagnose, ns.RepCheck, t)
          out("#" .. tostring(s.index), ok and line or ("rep err " .. tostring(line)))
        end
      end
    end
  end
end
