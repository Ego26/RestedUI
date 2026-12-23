local S = dofile("tests/stubs.lua")

local function setup(opts)
  opts = opts or {}
  opts.rxp = opts.rxp == nil and S.newRXP() or opts.rxp
  if opts.rxp == false then opts.rxp = nil end
  local ctl = S.install(opts)
  local ns = S.loadAdapter()
  local fired = {}
  for _, e in pairs(ns.E) do
    ns.On(e, function(...) fired[e] = fired[e] or {}; table.insert(fired[e], { ... }) end)
  end
  return ns, ctl, fired, opts.rxp
end

local function indices(steps)
  local t = {}
  for i, s in ipairs(steps) do t[i] = s.index end
  return table.concat(t, ",")
end

return {
  ["Init mit vollständiger RestedXP liefert true und feuert ADAPTER_READY"] = function()
    local ns, ctl, fired = setup()
    local ok, reason = ns.Adapter:Init()
    T.eq(ok, true); T.eq(reason, nil)
    T.eq(#(fired.ADAPTER_READY or {}), 1)
    S.uninstall()
  end,

  ["Init ohne RXPFrame.activeSteps schlägt fehl ohne Hooks"] = function()
    local rxp = S.newRXP()
    rxp.RXPFrame.activeSteps = nil
    local ns, ctl, fired = setup({ rxp = rxp })
    local ok, reason = ns.Adapter:Init()
    T.eq(ok, false)
    T.eq(reason, "missing: RXPFrame.activeSteps")
    T.eq(fired.ADAPTER_FAILED[1][1], "missing: RXPFrame.activeSteps")
    T.eq(ctl.hooks, 0)
    S.uninstall()
  end,

  ["Init ohne RestedXP meldet missing: RXPGuides"] = function()
    local ns = setup({ rxp = false })
    local ok, reason = ns.Adapter:Init()
    T.eq(ok, false); T.eq(reason, "missing: RXPGuides")
    S.uninstall()
  end,

  ["Init ohne AceEvent meldet missing: AceEvent-3.0"] = function()
    local ns = setup({ noAceEvent = true })
    local ok, reason = ns.Adapter:Init()
    T.eq(ok, false); T.eq(reason, "missing: AceEvent-3.0")
    S.uninstall()
  end,

  ["GetActiveSteps liefert gemappte aktive Schritte sortiert"] = function()
    local ns = setup()
    ns.Adapter:Init()
    local steps = ns.Adapter:GetActiveSteps()
    T.eq(indices(steps), "2,3")
    T.eq(steps[2].tasks[1].text, "Quest 3")
    S.uninstall()
  end,

  ["GetUpcomingSteps liefert die nächsten nicht aktiven Schritte"] = function()
    local ns = setup()
    ns.Adapter:Init()
    T.eq(indices(ns.Adapter:GetUpcomingSteps(3, 2)), "4,5")
    T.eq(indices(ns.Adapter:GetUpcomingSteps(1, 2)), "4,5") -- 2 und 3 sind aktiv
    T.eq(indices(ns.Adapter:GetUpcomingSteps(5, 3)), "")
    S.uninstall()
  end,

  -- Spieltest: „Danach“ zeigte „48 ·“ ohne Text (letzter Schritt ohne anzeigbare Aufgabe)
  ["GetUpcomingSteps: Schritte ohne anzeigbaren Text fehlen"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide.steps[4].elements = {}
    rxp.currentGuide.steps[5].elements = { { tag = "unknownTag" } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(indices(ns.Adapter:GetUpcomingSteps(3, 2)), "", "4 ohne Aufgabe, 5 ohne Text")
    S.uninstall()
  end,

  -- Vorschau (Spieltest: erledigte Schritte ließen sich auf der Karte nicht mehr prüfen): ab einem Schritt,
  -- auch erledigte und aktive
  ["GetStepsFrom liefert Schritte ab einem Index, auch erledigte"] = function()
    local ns, _, _, rxp = setup()
    ns.Adapter:Init()
    rxp.currentGuide.steps[1].completed = true
    T.eq(indices(ns.Adapter:GetStepsFrom(0, 3)), "1,2,3")
    T.eq(indices(ns.Adapter:GetStepsFrom(3, 5)), "4,5")
    S.uninstall()
  end,

  -- Spieltest: Schritt „Sprich mit Gyll · Fliegt nach Westfall“, im Flug kein Landeplatz bekannt → keine Linie.
  -- RestedXPs .fly-Element trägt das Ziel (location); der aktuelle oder einer der zwei Schritte davor zählt
  ["GetRecentFlyLocation: Ziel des letzten .fly-Elements um den aktuellen Schritt"] = function()
    local ns, _, _, rxp = setup()
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetRecentFlyLocation(), nil, "kein Flug im Guide")
    table.insert(rxp.currentGuide.steps[2].elements,
      { tag = "fly", text = "Fliegt nach Westfall", location = "WESTFALL", completed = true })
    rxp.currentIndex = 3
    T.eq(ns.Adapter:GetRecentFlyLocation(), "WESTFALL", "Flug-Schritt schon erledigt, RestedXP ist weiter")
    rxp.currentIndex = 5
    T.eq(ns.Adapter:GetRecentFlyLocation(), nil, "zu weit zurück")
    S.uninstall()
  end,


  ["NextStep ruft RestedXP NextStep"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:NextStep()
    T.eq(rxp.calls.NextStep, 1)
    S.uninstall()
  end,

  -- „Schritt als erledigt markieren“: alle offenen echten Aufgaben über RestedXP abhaken; reine
  -- Anzeigezeilen (textOnly) nicht; Zeilen ohne tag (manuelle Haken) direkt
  ["CompleteStep hakt offene Aufgaben des Schritts ab"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    local done = {}
    rxp.SetElementComplete = function(el) done[#done + 1] = el; el.completed = true end
    local els = rxp.currentGuide.steps[3].elements
    els[2] = { tag = "home", text = "Bindet euren Ruhestein" }
    els[3] = { text = "Sprecht mit Anderson", textOnly = true }
    els[4] = { text = "Optional: Honigmet kaufen" }
    els[5] = { tag = "turnin", questId = 9, completed = true }
    ns.Adapter:CompleteStep(3)
    T.eq(#done, 2, "accept + home")
    T.eq(els[3].completed, nil, "Anzeigezeile bleibt")
    T.eq(els[4].completed, true, "manueller Haken gesetzt")
    T.eq(rxp.updateSteps, true)
    S.uninstall()
  end,

  ["SetTaskSkipped setzt skip, updateSteps und ruft UpdateMap"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    local task = ns.Adapter:GetActiveSteps()[2].tasks[1]
    ns.Adapter:SetTaskSkipped(task, true)
    T.eq(task.ref.skip, true)
    T.eq(rxp.updateSteps, true)
    T.eq(rxp.calls.UpdateMap, 1)
    S.uninstall()
  end,

  ["mehrere SetElementComplete im selben Frame ergeben ein TASKS_UPDATED"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    rxp.SetElementComplete({}); rxp.SetElementComplete({}); rxp.SetElementComplete({})
    T.eq(fired.TASKS_UPDATED, nil)
    ctl.flush()
    T.eq(#fired.TASKS_UPDATED, 1)
    S.uninstall()
  end,

  ["RestedXP-Nachrichten werden übersetzt"] = function()
    local ns, ctl, fired = setup()
    ns.Adapter:Init()
    ctl.send("RXP_GUIDE_LOADED", {})
    ctl.send("RXP_STEP_ACTIVATED", {}, {})
    ctl.send("RXP_OBJECTIVE_COMPLETE", {}, {})
    ctl.flush()
    T.eq(#fired.GUIDE_CHANGED, 1)
    T.eq(#fired.STEP_CHANGED, 1)
    T.eq(#fired.TASKS_UPDATED, 1)
    S.uninstall()
  end,

  ["SetStep-Hook und UpdateText-Hook feuern"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    rxp.SetStep(4)
    rxp.RXPFrame.CurrentStepFrame.UpdateText()
    ctl.flush()
    T.eq(#fired.STEP_CHANGED, 1)
    T.eq(#fired.TASKS_UPDATED, 1)
    S.uninstall()
  end,

  ["GetGuide ohne currentGuide ist nil, empty wird erkannt"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    local g = ns.Adapter:GetGuide()
    T.eq(g.stepCount, 5); T.eq(g.isEmpty, false); T.eq(g.next, "33-34 Thousand Needles")
    T.eq(g.displayName, "32-33 Hillsbrad/Arathi")
    rxp.currentGuide.empty = true
    T.eq(ns.Adapter:GetGuide().isEmpty, true)
    rxp.currentGuide = nil
    T.eq(ns.Adapter:GetGuide(), nil)
    T.eq(ns.Adapter:GetCurrentIndex(), nil)
    T.eq(#ns.Adapter:GetActiveSteps(), 2) -- activeSteps-Liste bleibt unabhängig lesbar
    S.uninstall()
  end,

  ["Mausrad der unsichtbaren RestedXP-Frames wird ab- und wieder angeschaltet"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    local scroll = rxp.RXPFrame._children[2]
    ns.Adapter:SetRXPWindowVisible(false)
    T.eq(scroll:IsMouseWheelEnabled(), false)
    ns.Adapter:SetRXPWindowVisible(true)
    T.eq(scroll:IsMouseWheelEnabled(), true)
    T.eq(rxp.RXPFrame._children[1]:IsMouseWheelEnabled(), false) -- war vorher aus
    S.uninstall()
  end,

  ["TASKS_UPDATED läuft nur den aktuellen Schritt ab, STEP_CHANGED den ganzen Baum"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    local child = rxp.RXPFrame._children[1]
    local current = rxp.RXPFrame.CurrentStepFrame
    local before = child.childCalls
    rxp.SetElementComplete({})
    ctl.flush()
    T.eq(child.childCalls, before, "TASKS_UPDATED fasst andere Zweige nicht an")
    T.truthy(current.childCalls > 0)
    current.elementNew = S.newFrame("neu")
    table.insert(current._children, current.elementNew)
    rxp.SetElementComplete({})
    ctl.flush()
    T.eq(current.elementNew:IsMouseEnabled(), false)
    rxp.SetStep(4)
    ctl.flush()
    T.truthy(child.childCalls > before, "STEP_CHANGED läuft den ganzen Baum")
    S.uninstall()
  end,

  ["versteckte Schritte (hidewindow/hidetip) erscheinen nicht"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    rxp.currentGuide.steps[2].hidewindow = true
    rxp.currentGuide.steps[4].hidetip = true
    T.eq(indices(ns.Adapter:GetActiveSteps()), "3")
    T.eq(indices(ns.Adapter:GetUpcomingSteps(3, 2)), "5")
    S.uninstall()
  end,

  ["IsRXPHiddenByUser erkennt ausgeblendetes RestedXP-Fenster"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    T.eq(ns.Adapter:IsRXPHiddenByUser(), false)
    rxp.settings.profile.hideGuideWindow = true
    T.eq(ns.Adapter:IsRXPHiddenByUser(), true)
    rxp.settings.profile.hideGuideWindow = nil
    rxp.RXPFrame._shown = false
    T.eq(ns.Adapter:IsRXPHiddenByUser(), true)
    S.uninstall()
  end,

  ["Start weist auf ausgeblendetes RestedXP-Fenster hin"] = function()
    local ns, ctl, fired, rxp = setup()
    rxp.settings.profile.hideGuideWindow = true
    ns.GuideWindow = { Create = function() end, Refresh = function() end }
    ns.FocusBar = { SetEnabled = function() end }
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local printed = {}
    local oldPrint = print
    print = function(s) printed[#printed + 1] = s end
    ns.Start()
    print = oldPrint
    T.eq(#printed, 1)
    T.eq(printed[1], ns.L.RXP_HIDDEN_HINT)
    S.uninstall()
  end,

  ["Fokus-Taste tut nichts, wenn der Adapter nicht bereit ist"] = function()
    local rxp = S.newRXP()
    rxp.RXPFrame.activeSteps = nil
    local ns = setup({ rxp = rxp })
    local calls = 0
    ns.FocusBar = { SetEnabled = function() calls = calls + 1 end }
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local oldPrint = print
    print = function() end
    ns.Start()
    RestedUI_ToggleFocus()
    print = oldPrint
    T.eq(calls, 0)
    S.uninstall()
  end,

  ["GetGuideList lässt Farm-Gruppen (+) weg"] = function()
    local ns = setup()
    ns.Adapter:Init()
    for _, grp in ipairs(ns.Adapter:GetGuideList()) do
      T.truthy(grp.display:sub(1, 1) ~= "+", "Farm-Gruppe sichtbar: " .. grp.display)
    end
    S.uninstall()
  end,

  -- Spieltest: im Guide-Menü fehlte „Guide importieren“ wie bei RestedXP
  ["Guide-Import und RestedXP-Option „Ungenutzte Guides“"] = function()
    local rxp = S.newRXP()
    local opened = 0
    rxp.guideImporter = { Open = function() opened = opened + 1 end }
    rxp.settings.profile.showUnusedGuides = true
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:CanImport(), true)
    ns.Adapter:OpenImport()
    T.eq(opened, 1)
    T.eq(ns.Adapter:ShowUnusedGuides(), true)
    rxp.settings.profile.showUnusedGuides = false
    T.eq(ns.Adapter:ShowUnusedGuides(), false)
    rxp.guideImporter = nil
    T.eq(ns.Adapter:CanImport(), false)
    S.uninstall()
  end,

  ["GetGuideList lässt inaktive Guides weg"] = function()
    local ns = setup()
    ns.Adapter:Init()
    local list = ns.Adapter:GetGuideList()
    T.eq(#list, 1)
    T.eq(list[1].display, "RestedXP Alliance 30-40")
    T.eq(list[1].weight, 3)
    T.eq(#list[1].guides, 1)
    T.eq(list[1].guides[1].name, "32-33 Hillsbrad/Arathi")
    T.eq(list[1].guides[1].subgroup, "30-40")
    T.eq(list[1].guides[1].displayName, "32-33 Hillsbrad/Arathi")
    S.uninstall()
  end,

  ["LoadGuide und LoadNextGuide rufen RestedXP"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:LoadGuide("RestedXP Alliance 30-40", "32-33 Hillsbrad/Arathi")
    T.eq(rxp.calls.LoadGuide[1].name, "32-33 Hillsbrad/Arathi")
    ns.Adapter:LoadGuide("X", "unbekannt")
    T.eq(#rxp.calls.LoadGuide, 1)
    ns.Adapter:LoadNextGuide()
    T.eq(rxp.calls.next, 1)
    S.uninstall()
  end,

  -- Guide-Tabs: gespeicherte Tabs, deren Guide es nicht mehr gibt, verschwinden still
  ["HasGuide: bekannter und unbekannter Guide"] = function()
    local ns = setup()
    ns.Adapter:Init()
    T.eq(ns.Adapter:HasGuide("RestedXP Alliance 30-40", "32-33 Hillsbrad/Arathi"), true)
    T.eq(ns.Adapter:HasGuide("X", "unbekannt"), false)
    T.eq(ns.Adapter:GuideKey("X", "unbekannt"), nil)
    T.truthy(ns.Adapter:GuideKey("RestedXP Alliance 30-40", "32-33 Hillsbrad/Arathi") ~= nil, "Schlüssel bekannt")
    S.uninstall()
  end,

  ["Begruessungsfenster beim Einloggen bleibt zu, solange RestedUI RestedXP ersetzt"] = function()
    local ns, ctl, fired, rxp = setup()
    local opened = {}
    rxp.ui = { v2 = { configurator = { Open = function(self, login) opened[#opened + 1] = login and "login" or "hand" end } } }
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    rxp.ui.v2.configurator:Open(true)
    rxp.ui.v2.configurator:Open()
    T.eq(table.concat(opened, ","), "hand")
    ns.Adapter:SetRXPWindowVisible(true)
    rxp.ui.v2.configurator:Open(true)
    T.eq(table.concat(opened, ","), "hand,login")
    S.uninstall()
  end,

  -- Spieltest 08.12.: RestedXPs Flugbalken (LibCandyBar an UIParent) stand neben dem unsichtbaren Fenster
  ["Flug: RestedXPs Flugbalken unsichtbar, solange RestedUI ersetzt und die eigene Flugleiste an ist"] = function()
    local ns, ctl, fired, rxp = setup()
    local oldTime, oldData = _G.GetTime, _G.RXPCData
    local now = 100.5
    _G.GetTime = function() return now end
    _G.RXPCData = { flightPaths = { [7] = "Späherkuppe, Westfall" } }
    rxp.flightInfo = { dest = 7, startFlight = 100 }
    rxp.StartTimer = function(duration, label)
      local bar = { alpha = 1, label = label }
      function bar:SetAlpha(v) self.alpha = v end
      return bar
    end
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    local bar = rxp.StartTimer(120, "Späherkuppe, Westfall")
    T.eq(bar.label, "Späherkuppe, Westfall", "RestedXP startet ihn wie immer")
    T.eq(bar.alpha, 0)
    T.eq(rxp.StartTimer(28, "Rollenspiel").alpha, 1, "andere RestedXP-Timer bleiben")
    now = 130
    T.eq(rxp.StartTimer(120, "Späherkuppe, Westfall").alpha, 1, "gleicher Name, aber kein Abflug")
    -- RestedXP-Fenster sichtbar: sein Balken gehört dazu
    now, rxp.flightInfo.startFlight = 200.2, 200
    ns.Adapter:SetRXPWindowVisible(true)
    T.eq(rxp.StartTimer(120, "Späherkuppe, Westfall").alpha, 1)
    -- eigene Flugleiste aus: RestedXPs Balken bleibt
    ns.Adapter:SetRXPWindowVisible(false)
    ns.db = { window = { flightBar = false } }
    T.eq(rxp.StartTimer(120, "Späherkuppe, Westfall").alpha, 1)
    _G.GetTime, _G.RXPCData = oldTime, oldData
    S.uninstall()
  end,

  ["SetRXPWindowVisible(false) macht unsichtbar ohne Hide"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    local f = rxp.RXPFrame
    local child = f._children[1]
    T.eq(f:GetAlpha(), 0)
    T.eq(f:IsMouseEnabled(), false)
    T.eq(child:IsMouseEnabled(), false)
    T.eq(f.hideCalls, 0)
    T.eq(f:IsShown(), true)
    S.uninstall()
  end,

  ["V2-Oberfläche: Guide-Fenster und Schritt-Rahmen werden ebenfalls unsichtbar"] = function()
    local rxp = S.newRXP()
    local v2win, active, party = S.newFrame("v2win"), S.newFrame("active"), S.newFrame("party")
    rxp.player = { name = "Ego" }
    rxp.v2 = { state = { guideWindow = { frame = v2win }, player = { Ego = { activeStepFrame = active } },
                         activePartyStepFrame = party } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    for _, f in ipairs({ v2win, active }) do
      T.eq(f:GetAlpha(), 0, f._name .. " alpha")
      T.eq(f:IsMouseEnabled(), false, f._name .. " Maus")
      T.eq(f.hideCalls, 0, f._name .. " nie Hide()")
    end
    T.eq(party:GetAlpha(), 1, "Gruppenfenster hängt an „Gruppe zeigen“, nicht am Guide-Fenster")
    ns.Adapter:SetRXPWindowVisible(true)
    for _, f in ipairs({ v2win, active }) do
      T.eq(f:GetAlpha(), 1, f._name .. " wieder sichtbar")
      T.eq(f:IsMouseEnabled(), true, f._name .. " Maus zurück")
    end
    S.uninstall()
  end,

  ["Gruppenfenster: immer aus, solange RestedUI die Gruppe zeigt – auch bei sichtbarem RestedXP"] = function()
    local rxp = S.newRXP()
    local party = S.newFrame("party")
    rxp.v2 = { state = { activePartyStepFrame = party } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(true)
    ns.Adapter:SetRXPPartyHidden(true)
    T.eq(party:GetAlpha(), 0)
    T.eq(party:IsMouseEnabled(), false)
    T.eq(party.hideCalls, 0, "nie Hide()")
    ns.Adapter:SetRXPWindowVisible(true)
    T.eq(party:GetAlpha(), 0, "Guide-Fenster einblenden holt es nicht zurück")
    ns.Adapter:SetRXPPartyHidden(false)
    T.eq(party:GetAlpha(), 1)
    T.eq(party:IsMouseEnabled(), true)
    S.uninstall()
  end,

  ["V2-Rahmen, die erst später entstehen, werden beim nächsten Schrittwechsel unsichtbar"] = function()
    local rxp = S.newRXP()
    rxp.player = { name = "Ego" }
    rxp.v2 = { state = { player = {} } }
    local ns, ctl = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    local late = S.newFrame("late")
    rxp.v2.state.guideWindow = { frame = late }
    rxp.SetStep(4)
    ctl.flush()
    T.eq(late:GetAlpha(), 0)
    T.eq(late:IsMouseEnabled(), false)
    S.uninstall()
  end,

  ["V2-Fenster wird unsichtbar, sobald RestedXP es anlegt oder aktualisiert"] = function()
    local rxp = S.newRXP()
    rxp.player = { name = "Ego" }
    local late = S.newFrame("late")
    rxp.v2 = { state = { player = {} } }
    function rxp.v2:UpdateGuideWindow()
      self.state.guideWindow = { frame = late }
    end
    local ns, ctl = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    rxp.v2:UpdateGuideWindow()
    ctl.flush()
    T.eq(late:GetAlpha(), 0)
    S.uninstall()
  end,

  ["ohne V2-Zustand läuft alles wie bisher"] = function()
    local rxp = S.newRXP()
    rxp.v2 = {}
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    T.eq(rxp.RXPFrame:GetAlpha(), 0)
    S.uninstall()
  end,

  ["Diagnose merkt sich, wer RestedXP trotz Ausblenden wieder sichtbar macht"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    rxp.RXPFrame:SetAlpha(1)
    local d = ns.Adapter:GetDebugInfo()
    T.eq(d.alphaResets, 1)
    T.eq(d.lastReset.alpha, 1)
    ns.Adapter:SetRXPWindowVisible(false)
    T.eq(ns.Adapter:GetDebugInfo().alphaResets, 1, "eigenes SetAlpha(0) zählt nicht")
    S.uninstall()
  end,

  ["SetRXPWindowVisible(true) stellt vorherigen Mauszustand wieder her"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    ns.Adapter:SetRXPWindowVisible(true)
    local f = rxp.RXPFrame
    local child, grand = f._children[1], f._children[1]._children[1]
    T.eq(f:GetAlpha(), 1)
    T.eq(f:IsMouseEnabled(), true)
    T.eq(child:IsMouseEnabled(), true)
    T.eq(grand:IsMouseEnabled(), false)
    S.uninstall()
  end,

  ["neue Kind-Frames werden nach STEP_CHANGED ebenfalls unsichtbar"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:SetRXPWindowVisible(false)
    local newChild = S.newFrame("new")
    table.insert(rxp.RXPFrame._children, newChild)
    rxp.SetStep(4)
    ctl.flush()
    T.eq(newChild:IsMouseEnabled(), false)
    S.uninstall()
  end,

  ["Start: Selbsttest scheitert -> genau ein Hinweis, kein Fenster, RestedXP bleibt sichtbar"] = function()
    local rxp = S.newRXP()
    rxp.RXPFrame.activeSteps = nil
    local ns = setup({ rxp = rxp })
    local created, hidden, printed = 0, 0, {}
    ns.GuideWindow = { Create = function() created = created + 1 end, Refresh = function() end }
    local orig = ns.Adapter.SetRXPWindowVisible
    ns.Adapter.SetRXPWindowVisible = function(self, v) if v == false then hidden = hidden + 1 end end
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local oldPrint = print
    print = function(s) printed[#printed + 1] = s end
    ns.Start()
    print = oldPrint
    T.eq(#printed, 1)
    T.truthy(printed[1]:find("v4.11.40", 1, true), "Hinweis nennt Version")
    T.eq(_G.RestedUIDB.global.failNoticeForVersion, "v4.11.40", "Hinweis gilt für alle Profile")
    T.eq(created, 0)
    T.eq(hidden, 0)
    ns.Adapter.SetRXPWindowVisible = orig
    S.uninstall()
  end,

  ["Start: zweiter Start mit gleicher Version schweigt"] = function()
    local rxp = S.newRXP()
    rxp.RXPFrame.activeSteps = nil
    local ns = setup({ rxp = rxp })
    ns.GuideWindow = { Create = function() end, Refresh = function() end }
    _G.RestedUIDB = { failNoticeForVersion = "v4.11.40" }
    local printed = 0
    local oldPrint = print
    print = function() printed = printed + 1 end
    ns.Start()
    print = oldPrint
    T.eq(printed, 0)
    S.uninstall()
  end,

  ["Start: Erfolg erstellt Fenster und macht RestedXP unsichtbar"] = function()
    local ns = setup()
    local created, hiddenCalls = 0, 0
    ns.GuideWindow = { Create = function() created = created + 1 end, Refresh = function() end }
    ns.FocusBar = { SetEnabled = function() end }
    local orig = ns.Adapter.SetRXPWindowVisible
    ns.Adapter.SetRXPWindowVisible = function(self, v) if v == false then hiddenCalls = hiddenCalls + 1 end end
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local ok = ns.Start()
    T.eq(ok, true)
    T.eq(created, 1)
    T.eq(hiddenCalls, 1)
    T.eq(_G.RestedUIDB.profiles.Default.showRXPWindow, false)
    ns.Adapter.SetRXPWindowVisible = orig
    S.uninstall()
  end,

  ["Start: Fehler beim Aufbau macht RestedXP wieder sichtbar"] = function()
    local ns = setup()
    local shown = 0
    ns.GuideWindow = { Create = function() error("kaputt") end, Refresh = function() end }
    local orig = ns.Adapter.SetRXPWindowVisible
    ns.Adapter.SetRXPWindowVisible = function(self, v) if v == true then shown = shown + 1 end end
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local oldPrint = print
    print = function() end
    local ok = ns.Start()
    print = oldPrint
    T.eq(ok, false)
    T.eq(shown, 1)
    ns.Adapter.SetRXPWindowVisible = orig
    S.uninstall()
  end,

  ["Start: Fehler beim Aufbau steht im Chat und bleibt für /rui debug gespeichert"] = function()
    local ns = setup()
    ns.GuideWindow = { Create = function() error("kaputt") end, Refresh = function() end }
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local printed = {}
    local oldPrint = print
    print = function(s) printed[#printed + 1] = tostring(s) end
    ns.Start()
    print = oldPrint
    local found = false
    for _, line in ipairs(printed) do
      if line:find("kaputt", 1, true) then found = true end
    end
    T.truthy(found, "Fehlertext erscheint im Chat")
    T.truthy(tostring(ns.startError):find("kaputt", 1, true), "Fehler gespeichert")
    S.uninstall()
  end,

  ["GetRXPVersion liefert release"] = function()
    local ns = setup()
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetRXPVersion(), "v4.11.40")
    S.uninstall()
  end,

  ["GetDockPanels liefert targets und items"] = function()
    local ns = setup({ rxp = S.newRXPWithDock() })
    ns.Adapter:Init()
    local p = ns.Adapter:GetDockPanels()
    T.eq(#p, 2)
    T.eq(p[1].key, "targets")
    T.eq(p[2].key, "items")
    T.truthy(p[1].frame and p[1].title and p[1].titleText, "Felder vorhanden")
    S.uninstall()
  end,

  ["PrepareDockPanels schaltet RestedXP-Hintergrund ab und hält ihn aus"] = function()
    local rxp = S.newRXPWithDock()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local ok = ns.Adapter:PrepareDockPanels(function() end)
    T.eq(ok, true)
    local w = rxp.targeting.activeTargetWindow
    T.eq(S.lastBackdrop(rxp, w.frame), false)
    T.eq(S.lastBackdrop(rxp, w.title), false)
    rxp.backdropCalls = {}
    w:UpdateSubTheme()
    T.eq(S.lastBackdrop(rxp, w.frame), false, "nach UpdateSubTheme wieder aus")
    S.uninstall()
  end,

  ["PrepareDockPanels verhindert Ziehen außerhalb des Kampfs"] = function()
    local rxp = S.newRXPWithDock()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:PrepareDockPanels(function() end)
    local w = rxp.activeItemWindow
    T.eq(w.frame:IsMouseEnabled(), false)
    T.eq(w.title:IsMouseEnabled(), false)
    T.eq(w.frame.hideCalls, 0)
    S.uninstall()
  end,

  ["im Kampf wird die Maus erst nach Kampfende abgeschaltet"] = function()
    local rxp = S.newRXPWithDock()
    local ns, ctl = setup({ rxp = rxp })
    ns.Adapter:Init()
    ctl.combat = true
    ns.Adapter:PrepareDockPanels(function() end)
    local w = rxp.targeting.activeTargetWindow
    T.eq(w.frame:IsMouseEnabled(), true)
    ctl.combat = false
    ctl.fireEvent("PLAYER_REGEN_ENABLED")
    T.eq(w.frame:IsMouseEnabled(), false)
    S.uninstall()
  end,

  ["Show, Hide und Größe melden onChange"] = function()
    local rxp = S.newRXPWithDock()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local n = 0
    ns.Adapter:PrepareDockPanels(function() n = n + 1 end)
    local f = rxp.targeting.activeTargetWindow.frame
    f:Show(); f:Hide(); f:SetSize(100, 50)
    T.eq(n, 3)
    S.uninstall()
  end,

  ["PrepareDockPanels zweimal hängt nichts doppelt ein"] = function()
    local rxp = S.newRXPWithDock()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local n = 0
    ns.Adapter:PrepareDockPanels(function() n = n + 1 end)
    ns.Adapter:PrepareDockPanels(function() n = n + 1 end)
    rxp.targeting.activeTargetWindow.frame:Show()
    T.eq(n, 1)
    S.uninstall()
  end,

  ["ohne SetFrameBackdropShown: false und Grund, nichts verändert"] = function()
    local rxp = S.newRXPWithDock()
    rxp.ui = nil
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local ok, reason = ns.Adapter:PrepareDockPanels(function() end)
    T.eq(ok, false)
    T.truthy(reason, "Grund")
    T.eq(rxp.targeting.activeTargetWindow.frame:IsMouseEnabled(), true)
    S.uninstall()
  end,

  ["UpdateSubTheme von RestedXP meldet onChange (Titel neu stylen)"] = function()
    local rxp = S.newRXPWithDock()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local n = 0
    ns.Adapter:PrepareDockPanels(function() n = n + 1 end)
    rxp.activeItemWindow:UpdateSubTheme()
    T.eq(n, 1)
    S.uninstall()
  end,

  ["Start: Fehler in der Andock-Leiste lässt das Guide-Fenster laufen"] = function()
    local ns = setup()
    local dockStarted = 0
    ns.GuideWindow = { Create = function() end, Refresh = function() end }
    ns.FocusBar = { SetEnabled = function() end }
    ns.Dock = { Start = function() dockStarted = dockStarted + 1; error("leiste kaputt") end }
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local ok = ns.Start()
    T.eq(ok, true)
    T.eq(dockStarted, 1)
    T.truthy(tostring(ns.errors[#ns.errors]):find("leiste kaputt", 1, true), "Fehler gemerkt")
    S.uninstall()
  end,

  ["GetStepAt liefert nil für leeren Sprungmarken-Schritt"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide.steps[4].elements = {}
    rxp.currentGuide.steps[5].elements = { { tag = "goto", zone = 1437, x = 1, y = 2 } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetStepAt(4), nil)
    T.eq(ns.Adapter:GetStepAt(5), nil)
    T.eq(ns.Adapter:GetStepAt(3).index, 3)
    T.eq(ns.Adapter:GetStepAt(99), nil)
    S.uninstall()
  end,

  ["GetAllSteps lässt leere und versteckte weg und behält index"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide.steps[2].elements = {}
    rxp.currentGuide.steps[4].hidewindow = true
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(indices(ns.Adapter:GetAllSteps()), "1,3,5")
    S.uninstall()
  end,

  ["GoToStep ruft SetStep(n)"] = function()
    local rxp = S.newRXP()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:GoToStep(2)
    T.eq(rxp.calls.SetStep[#rxp.calls.SetStep], 2)
    S.uninstall()
  end,

  ["ReloadGuide ruft ReloadGuide(true)"] = function()
    local rxp = S.newRXP()
    local got
    function rxp:ReloadGuide(keep) got = keep end
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:Can("reload"), true)
    ns.Adapter:ReloadGuide()
    T.eq(got, true)
    S.uninstall()
  end,

  ["Can(feedback) false ohne comms.OpenBugReport, Optionen und Feedback rufen RestedXP"] = function()
    local rxp = S.newRXP()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:Can("feedback"), false)
    T.eq(ns.Adapter:Can("options"), false)
    local opened, fb
    rxp.settings.OpenSettings = function() opened = true end
    rxp.comms = { OpenBugReport = function(n) fb = n end }
    T.eq(ns.Adapter:Can("feedback"), true)
    ns.Adapter:OpenOptions()
    ns.Adapter:OpenFeedback(7)
    T.eq(opened, true)
    T.eq(fb, 7)
    S.uninstall()
  end,

  ["OpenLink: RestedXPs Fenster zum Kopieren der Adresse, ohne Adresse nichts"] = function()
    local rxp = S.newRXP()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:OpenLink({ url = "https://x" }), false, "RestedXP ohne comms.OpenLink")
    local opened
    rxp.comms = { OpenLink = function(url) opened = url end }
    T.eq(ns.Adapter:OpenLink({ url = "https://www.youtube.com/watch?v=abc" }), true)
    T.eq(opened, "https://www.youtube.com/watch?v=abc")
    opened = nil
    T.eq(ns.Adapter:OpenLink({ text = "keine Adresse" }), false)
    T.eq(ns.Adapter:OpenLink(nil), false)
    T.eq(opened, nil)
    S.uninstall()
  end,

  ["Überspringen ruft OnComplete einmal"] = function()
    local rxp = S.newRXP()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local n = 0
    local el = { tag = "accept", text = "x", OnComplete = function() n = n + 1 end }
    ns.Adapter:SetTaskSkipped({ ref = el }, true)
    ns.Adapter:SetTaskSkipped({ ref = el }, true)
    T.eq(n, 1)
    T.eq(el.skip, true)
    ns.Adapter:SetTaskSkipped({ ref = el }, false)
    T.eq(el.skip, false)
    S.uninstall()
  end,

  ["Verlauf zeichnet nur sichtbare Schritte auf, neuer Guide beginnt neu"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide.steps[4].elements = {}
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/UI/History.lua", ns)
    ns.Adapter:Init()
    ns.cdb = {}
    rxp.currentIndex = 3; ns.RecordHistory()
    rxp.currentIndex = 4; ns.RecordHistory()
    rxp.currentIndex = 5; ns.RecordHistory()
    T.eq(table.concat(ns.cdb.history.list, ","), "3,5")
    rxp.currentGuide = { key = "other", steps = rxp.currentGuide.steps }
    ns.RecordHistory()
    T.eq(table.concat(ns.cdb.history.list, ","), "5")
    T.eq(ns.cdb.history.key, "other")
    S.uninstall()
  end,

  ["Pfeilziel aus arrowFrame.element"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.Adapter:Init()
    local t = ns.Adapter:GetArrowTarget()
    T.eq(t.wx, 100); T.eq(t.wy, 200); T.eq(t.instance, 0); T.eq(t.zone, 1437)
    T.near(t.x, 0.5); T.near(t.y, 0.6)
    T.eq(t.text, "Vincent"); T.eq(t.radius, 5); T.eq(t.stepIndex, 3)
    S.uninstall()
  end,

  -- Spieltest: Linie ging gerade zum nächsten Punkt; der Guide hat aber eine Kette von Zwischenpunkten
  -- (.goto mit Radius). Die restlichen Punkte desselben Schritts in Reihenfolge, erreichte ohne.
  ["GetArrowChain: restliche Wegpunkte des Schritts nach dem Pfeilziel"] = function()
    local rxp = S.newRXPWithNav()
    local step = { index = 3, active = true }
    local function wp(wx, extra)
      local e = { arrow = true, wx = wx, wy = 0, instance = 0, step = step }
      for k, v in pairs(extra or {}) do e[k] = v end
      return e
    end
    local a, b, c, d = wp(10), wp(20, { hidePin = true }), wp(30, { skip = true }), wp(40)
    local other = { arrow = true, wx = 99, wy = 0, instance = 0, step = { index = 4, active = true } }
    rxp.activeWaypoints = { a, b, c, d, other }
    rxp.arrowFrame.element = a
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local chain = ns.Adapter:GetArrowChain()
    T.eq(#chain, 2, "b (Zwischenpunkt) und d; c schon erreicht, other anderer Schritt")
    T.eq(chain[1].wx, 20); T.eq(chain[2].wx, 40); T.eq(chain[1].instance, 0)
    -- Rundgang (loop) und „nächster Punkt“ (dynamic) sind keine Wege
    step.loop = true
    T.eq(#ns.Adapter:GetArrowChain(), 0)
    step.loop = nil
    d.dynamic = true
    T.eq(#ns.Adapter:GetArrowChain(), 0)
    d.dynamic = nil
    rxp.arrowFrame.element = d
    T.eq(#ns.Adapter:GetArrowChain(), 0, "letzter Punkt: keine Kette")
    rxp.arrowFrame.element = nil
    T.eq(#ns.Adapter:GetArrowChain(), 0)
    S.uninstall()
  end,

  -- Spieltest „Reist zu den Sümpfen des Elends“: RestedXPs Pfeil zeigt schon aufs Ziel, der Punkt davor (Osten des
  -- Dämmerwalds, der Pass) gibt den Weg vor. Frühere Punkte desselben Schritts in Reihenfolge, auch erreichte und
  -- reine Wegmarken ohne Pfeil (ob einer noch vor einem liegt, entscheidet die Wegsuche); übersprungene nicht
  ["GetArrowVia: frühere Wegpunkte des Schritts vor dem Pfeilziel"] = function()
    local rxp = S.newRXPWithNav()
    local step = { index = 3, active = true }
    local function wp(wx, extra)
      local e = { arrow = true, wx = wx, wy = 0, instance = 0, step = step }
      for k, v in pairs(extra or {}) do e[k] = v end
      return e
    end
    local a, b, c, d = wp(10, { text = "Reist …", completed = true }), wp(20, { arrow = false }), wp(30, { skip = true }),
      wp(40)
    local other = { arrow = true, wx = 99, wy = 0, instance = 0, step = { index = 2, active = true } }
    rxp.activeWaypoints = { other, a, b, c, d }
    rxp.arrowFrame.element = d
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local via = ns.Adapter:GetArrowVia()
    T.eq(#via, 2, "a und b; c übersprungen, other anderer Schritt")
    T.eq(via[1].wx, 10); T.eq(via[2].wx, 20); T.eq(via[1].instance, 0)
    step.loop = true
    T.eq(#ns.Adapter:GetArrowVia(), 0, "Rundgang")
    step.loop = nil
    b.dynamic = true
    T.eq(#ns.Adapter:GetArrowVia(), 0, "nächster aus mehreren")
    b.dynamic = nil
    rxp.arrowFrame.element = a
    T.eq(#ns.Adapter:GetArrowVia(), 0, "erster Punkt: nichts davor")
    rxp.arrowFrame.element = nil
    T.eq(#ns.Adapter:GetArrowVia(), 0)
    S.uninstall()
  end,

  -- Spieltest Stormwind → Behüter Biggs (/rui debug): der Weg über den Pass gehört zum mitlaufenden Reise-Schritt 13
  -- („Reist zu den Sümpfen des Elends“, #completewith), RestedXPs Pfeil zeigt dorthin; RestedUIs Pfeil folgt dem
  -- aktuellen Schritt 16. Dessen Wegpunkte zählen als Zwischenpunkte – nur bei reinen Reise-Schritten, nicht bei
  -- Nebenaufgaben („Töte … unterwegs“)
  ["GetArrowVia: Wegpunkte des mitlaufenden Reise-Schritts vor dem aktuellen Ziel"] = function()
    local rxp = S.newRXPWithNav()
    local travel = { index = 13, active = true, sticky = true, elements = { { tag = "goto" }, { tag = "goto" } } }
    local cur = { index = 16, active = true, elements = { { tag = "accept" } } }
    local function wp(wx, step, extra)
      local e = { arrow = true, wx = wx, wy = 0, instance = 0, step = step, zone = 1, x = 1, y = 1 }
      for k, v in pairs(extra or {}) do e[k] = v end
      return e
    end
    local t1, t2, goal = wp(10, travel, { text = "Reist …" }), wp(20, travel), wp(40, cur, { text = "Biggs" })
    rxp.activeWaypoints = { t1, t2, goal }
    rxp.arrowFrame.element = t2
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.db = { nav = {} }
    T.eq(ns.Adapter:GetArrowTarget().stepIndex, 16, "Pfeil folgt dem aktuellen Schritt")
    local via = ns.Adapter:GetArrowVia()
    T.eq(#via, 2); T.eq(via[1].wx, 10); T.eq(via[2].wx, 20)
    -- Nebenaufgabe statt Reise: keine Zwischenpunkte
    travel.elements[2] = { tag = "mob" }
    T.eq(#ns.Adapter:GetArrowVia(), 0, "Nebenaufgabe")
    travel.elements[2] = { tag = "goto" }
    -- Pfeil wie RestedXP (Einstellung aus): der Reise-Schritt ist selbst das Ziel, davor liegt t1
    ns.db.nav.arrowCurrent = false
    via = ns.Adapter:GetArrowVia()
    T.eq(#via, 1); T.eq(via[1].wx, 10)
    S.uninstall()
  end,

  -- Spieltest: im Flug nur „Im Flug“, kein Ziel. RestedXP merkt sich jeden Flug (Timers.lua:122ff,
  -- flightInfo: Ziel, Start, Flugzeit) und zeigt daraus seine Leiste „Southshore 0:23“
  ["GetFlightInfo: Ziel und Flugzeit aus RestedXPs flightInfo"] = function()
    local rxp = S.newRXPWithNav()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetFlightInfo(), nil, "kein flightInfo")
    rxp.flightInfo = { startFlight = 0 }
    T.eq(ns.Adapter:GetFlightInfo(), nil, "noch nie geflogen")
    rxp.flightInfo = { startFlight = 100, lastFlightDest = 7, lastFlightSrc = 2, dest = 9, timer = 125 }
    local fi = ns.Adapter:GetFlightInfo()
    T.eq(fi.dest, 7, "Ziel des begonnenen Flugs vor dem zuletzt angesehenen Knoten")
    T.eq(fi.src, 2); T.eq(fi.sec, 125); T.eq(fi.started, 100)
    rxp.flightInfo = { startFlight = 100, dest = 9 }
    T.eq(ns.Adapter:GetFlightInfo().dest, 9); T.eq(ns.Adapter:GetFlightInfo().sec, nil)
    S.uninstall()
  end,

  ["kein Pfeilziel ohne Weltkoordinaten"] = function()
    local rxp = S.newRXPWithNav()
    rxp.arrowFrame.element = { text = "nur Text" }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetArrowTarget(), nil)
    rxp.arrowFrame.element = nil
    T.eq(ns.Adapter:GetArrowTarget(), nil)
    S.uninstall()
  end,

  ["Kartenwegpunkte ohne versteckte, mit Ziel-Markierung"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.Adapter:Init()
    local w = ns.Adapter:GetMapWaypoints()
    T.eq(#w, 2)
    T.eq(w[1].isTarget, true)
    T.eq(w[2].isTarget, false)
    T.eq(w[2].active, false)
    -- Kartentooltip und Klick → Schritt (Spieltest): Text und Schrittnummer mitgeben
    T.eq(w[1].text, "Vincent"); T.eq(w[1].stepIndex, 3)
    T.eq(w[1].loop, false)
    S.uninstall()
    -- Rundgang (RestedXP `#loop`): Karte nummeriert ihn nur einmal
    local rxp = S.newRXPWithNav()
    rxp.activeWaypoints[1].step.loop = true
    local ns2 = setup({ rxp = rxp })
    ns2.Adapter:Init()
    T.eq(ns2.Adapter:GetMapWaypoints()[1].loop, true)
    S.uninstall()
    -- Runde aus einzelnen Wegen ohne `#loop` (Spieltest Sümpfe des Elends, Schritt 25): Wegpunkte ohne
    -- Kartenpunkt bilden den Weg, nur der Endpunkt hat einen Punkt → auch das ist ein Rundgang
    local rxp3 = S.newRXPWithNav()
    local st = rxp3.activeWaypoints[1].step
    table.insert(rxp3.activeWaypoints, 1, { wx = 1, wy = 2, instance = 0, step = st, hidePin = true })
    local ns3 = setup({ rxp = rxp3 })
    ns3.Adapter:Init()
    local w3 = ns3.Adapter:GetMapWaypoints()
    T.eq(w3[1].stepIndex, 3)
    T.eq(w3[1].loop, true)
    T.eq(w3[2].loop, false)
    S.uninstall()
  end,

  -- Heimat setzen: RestedXPs Schalter „Ruhestein automatisch binden“ (Standard an) gilt auch für uns
  ["Ruhestein-Automatik folgt RestedXPs Einstellung"] = function()
    local rxp = S.newRXPWithNav()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    rxp.settings = { profile = {} }
    T.eq(ns.Adapter:IsBindAutomationEnabled(), true, "nicht gesetzt = an (RestedXP-Standard)")
    rxp.settings.profile.enableBindAutomation = false
    T.eq(ns.Adapter:IsBindAutomationEnabled(), false)
    rxp.settings = nil
    T.eq(ns.Adapter:IsBindAutomationEnabled(), true)
    S.uninstall()
  end,

  -- Guide-Fortschritt im Menü (Spieltest 45-46 Tanaris): Abgaben aus RestedXPs aufbereitetem Guide – ungeparste Guides
  -- über FetchGuide, Schritte nach RestedXPs Regeln (ProcessGuideTable), „falls du sie hast“ zählt nicht
  ["Abgaben eines Guides aus RestedXPs Aufbereitung"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k" }
    local parsed = { steps = {} }
    local fetched, processed = 0, 0
    rxp.GetGuideTable = function(group, name) if group == "R" and name == "45-46 Tanaris" then return raw end end
    function rxp:FetchGuide(g) fetched = fetched + 1; return g == raw and parsed or nil end
    rxp.ProcessGuideTable = function(g)
      processed = processed + 1
      T.eq(g, parsed)
      return { steps = {
        { elements = { { tag = "accept", questId = 9 }, { tag = "turnin", questId = 1, text = "Turn in A" } } },
        { elements = { { tag = "turninmultiple", ids = { 2, 3 }, text = "Turn in B, C" },
                       { tag = "turnin", questId = 4, skipIfMissing = true },
                       { tag = "turnin", questId = 1, text = "Turn in A" } } },
      } }
    end
    rxp.GetQuestId = function(id) return id == 3 and 30 or id end
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local list = ns.Adapter:GetGuideTurnins("R", "45-46 Tanaris")
    local ids = {}
    for _, q in ipairs(list) do ids[#ids + 1] = q.id end
    T.eq(table.concat(ids, ","), "1,2,30", "Abgaben, einmal je Quest, ohne „falls du sie hast“")
    T.eq(list[1].text, "Turn in A")
    T.eq(fetched, 1); T.eq(processed, 1)
    T.eq(ns.Adapter:GetGuideTurnins("R", "Fehlt"), nil, "unbekannter Guide")
    S.uninstall()
  end,

  -- /rui debug (Spieltest Tanaris: 52 Schritte im Spiel, 48 nach /reload): welche Schritte RestedXP ausblendet und warum
  ["Diagnose: ausgeblendete Schritte des Guides mit Grund, Dungeon-Freigaben"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide = { name = "43-44 Tanaris", group = "R", steps = { {}, {} } }
    local parsed = { steps = {
      { stepId = 1, elements = { { tag = "accept", questId = 7, text = "Dunemaul Dues" } } },
      { stepId = 2, dungeon = "ZF", elements = { { tag = "accept", questId = 8, text = "Divino-matic Rod" } } },
      { stepId = 3, elements = {} },
    } }
    rxp.GetGuideTable = function() return parsed end
    rxp.IsStepShown = function(step) return step.dungeon == nil end
    rxp.dungeonOverride = { R = { ZF = true } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local lines = table.concat(ns.Adapter:DebugGuideSteps(), "\n")
    T.truthy(lines:find("guide 43%-44 Tanaris group=R shown=2 parsed=3"), lines)
    T.truthy(lines:find("hidden 2 id=2 dungeon=ZF"), lines)
    T.truthy(lines:find("Divino%-matic Rod"), lines)
    T.truthy(lines:find("override R ZF=true"), lines)
    T.eq(lines:find("hidden 1"), nil)
    S.uninstall()
  end,

  -- Spieltest Tanaris: nach /reload mal 76, mal 80 eingelesene Schritte – jedes Laden kurz mitschreiben
  ["Guide-Laden wird mitgeschrieben: Schritte, Version, Stelle, höchstens 20 Einträge"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide = { name = "43-44 Tanaris", group = "R", version = 7, steps = { {}, {}, {} } }
    local ns = setup({ rxp = rxp })
    ns.gdb = {}
    ns.Adapter:Init()
    for _ = 1, 22 do ns.Adapter:LogGuideLoad() end
    T.eq(#ns.gdb.guideLoads, 20)
    local last = ns.gdb.guideLoads[20]
    T.truthy(last:find("43%-44 Tanaris steps=3 version=7 step=3"), last)
    S.uninstall()
  end,

  -- Platz schützen (Spieltest Tanaris, auch ohne RestedUI: zwei Fassungen nach /reload, Sprung bis Feralas)
  ["Platz: jeder Schrittwechsel wird mit Inhalt gemerkt, beim Laden nicht"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide = { group = "R", name = "T", steps = {
      { stepId = 11, elements = { { tag = "nil", text = "Sprich mit Pozzik" } } },
      { stepId = 22, elements = { { tag = "accept", questId = 7, text = "Dunemaul Dues" } } },
    } }
    rxp.currentIndex = 2
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/Quest/GuidePlace.lua", ns)
    ns.cdb = {}
    function rxp:LoadGuide() rxp.currentIndex = 1; rxp.SetStep(1) end
    ns.Adapter:Init()
    rxp.SetStep(2)
    local place = ns.cdb.places["R||T"]
    T.eq(place.stepId, 22); T.eq(place.index, 2); T.truthy(place.sig:find("Dunemaul"))
    rxp:LoadGuide({ name = "T" })
    T.eq(ns.cdb.places["R||T"].stepId, 22, "Setzen beim Laden überschreibt den Platz nicht")
    S.uninstall()
  end,

  ["Platz: andere Fassung nach dem Laden → derselbe Schritt, kein Sprung in den nächsten Guide"] = function()
    local rxp = S.newRXP()
    local A = {
      { stepId = 101, elements = { { tag = "nil", text = "Sprich mit Pozzik" } } },
      { stepId = 111, elements = { { tag = "accept", questId = 7, text = "Dunemaul Dues" } } },
      { stepId = 122, elements = { { tag = "nil", text = "Sprich mit Gimblethorn" } } },
    }
    local B = {
      { stepId = 201, elements = { { tag = "nil", text = "Sprich mit Pozzik" } } },
      { stepId = 214, elements = { { tag = "nil", text = "Sprich mit Gimblethorn" } } },
    }
    rxp.currentGuide = { group = "R", name = "T", steps = A }
    rxp.currentIndex = 3
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/Quest/GuidePlace.lua", ns)
    ns.cdb = {}
    ns.db = { window = {} }
    function rxp:LoadGuide()
      -- RestedXP: Kennung 122 fehlt in B → Nummer 3, auf 2 begrenzt, erledigt → nächster Guide
      rxp.currentGuide = { group = "R", name = "T", steps = B }
      rxp.currentIndex = 2
      rxp.SetStep(2)
      rxp.functions.next()
    end
    ns.Adapter:Init()
    rxp.SetStep(3)
    rxp.calls.SetStep = {}
    rxp:LoadGuide({ name = "T" })
    T.eq(rxp.calls.next, 0, "kein Sprung in den nächsten Guide")
    T.eq(#rxp.calls.SetStep, 1, "nur RestedXPs eigenes Setzen: Gimblethorn ist in B schon Schritt 2")
    -- Platz war Dunemaul (nur in A): in B zum Vorgänger Pozzik
    rxp.currentGuide.steps, rxp.currentIndex = A, 2
    rxp.SetStep(2)
    rxp.calls.SetStep = {}
    rxp:LoadGuide({ name = "T" })
    T.eq(rxp.calls.SetStep[#rxp.calls.SetStep], 1)
    T.eq(ns.cdb.places["R||T"].stepId, 111, "das Zurückstellen selbst ändert den Platz nicht")
    S.uninstall()
  end,

  ["Platz: Schalter aus = RestedXP wie gewohnt"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide = { group = "R", name = "T", steps = {
      { stepId = 1, elements = { { tag = "nil", text = "A" } } } } }
    rxp.currentIndex = 1
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/Quest/GuidePlace.lua", ns)
    ns.cdb = { places = { ["R||T"] = { stepId = 9, sig = "nil::A", index = 1, total = 1 } } }
    ns.db = { window = { guardPlace = false } }
    function rxp:LoadGuide() rxp.currentGuide = { group = "R", name = "T", steps = {
      { stepId = 2, elements = { { tag = "nil", text = "B" } } }, { stepId = 3, elements = { { tag = "nil", text = "A" } } } } }
      rxp.functions.next() end
    ns.Adapter:Init()
    rxp.calls.SetStep = {}
    rxp:LoadGuide({ name = "T" })
    T.eq(rxp.calls.next, 1); T.eq(#rxp.calls.SetStep, 0)
    S.uninstall()
  end,

  ["Questzeile wie RestedXPs Fenster: nur mit dessen Einstellung, Spielwort und Questname aus dem Spiel"] = function()
    local rxp = S.newRXP()
    rxp.settings = { profile = { activeStepsV2RenderQuestName = true } }
    rxp.EnsureQuestData = function(id) return id ~= 9 end
    local ns = setup({ rxp = rxp })
    _G.ACCEPT, _G.TURN_IN_QUEST = "Annehmen", "Abgeben"
    ns.Adapter:Init()
    local f = ns.Adapter.QuestActionText
    T.eq(f({ tag = "accept", questId = 7, title = "Was die Dünenbrecher stahlen" }), "Annehmen [Was die Dünenbrecher stahlen]")
    T.eq(f({ tag = "turnin", questId = 8, title = "Stoleys Schuld" }), "Abgeben [Stoleys Schuld]")
    T.eq(f({ tag = "turnin", questId = 9, title = "X" }), nil, "Questdaten fehlen")
    T.eq(f({ tag = "accept", questId = 7, title = "" }), nil)
    T.eq(f({ tag = "complete", questId = 7, title = "X" }), nil)
    rxp.settings.profile.activeStepsV2RenderQuestName = false
    T.eq(f({ tag = "accept", questId = 7, title = "X" }), nil, "RestedXP zeigt den Guide-Text")
    _G.ACCEPT, _G.TURN_IN_QUEST = nil, nil
    S.uninstall()
  end,

  -- Nutzerwunsch Gimblethorn: nichts dabei → kein Weg zur Bank
  -- Spieltest 43-44 Tanaris Schritt 13: Flug nach Tanaris, man stand schon in Tanaris
  ["Reise-Schritt: schon im Zielgebiet → Name des Gebiets; Schalter aus, anderes Gebiet oder nicht aktiv → nichts"] = function()
    local rxp = S.newRXP()
    rxp.player = { faction = "Alliance" }
    rxp.FPDB = { Alliance = { [39] = { name = "Gadgetzan, Tanaris" }, [12] = { name = "Theramore, Dustwallow Marsh" } } }
    rxp.GetMapId = function(zone) return ({ Tanaris = 1446, ["Dustwallow Marsh"] = 1445 })[zone] end
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/Quest/TravelStep.lua", ns)
    ns.db = { window = {} }
    local here = 1446
    local oldMap = _G.C_Map
    _G.C_Map = {
      GetBestMapForUnit = function() return here end,
      GetMapInfo = function(id) return ({ [1446] = { name = "Tanaris", parentMapID = 1414 },
        [1445] = { name = "Düstermarschen", parentMapID = 1414 }, [1414] = { name = "Kalimdor", parentMapID = 947 } })[id] end,
    }
    ns.Adapter:Init()
    local step = { active = true, elements = { { tag = "hs" }, { tag = "fly", location = "TANARIS" } } }
    T.eq(ns.Adapter:AlreadyThere(step), "Tanaris")
    here = 1445
    T.eq(ns.Adapter:AlreadyThere(step), nil, "noch in den Düstermarschen")
    here = 1446
    step.active = nil
    T.eq(ns.Adapter:AlreadyThere(step), nil, "nur der aktuelle Schritt")
    step.active = true
    ns.db.window.travelSkip = false
    T.eq(ns.Adapter:AlreadyThere(step), nil, "Schalter aus")
    _G.C_Map = oldMap
    S.uninstall()
  end,

  ["Aufräumen: Taschen, Questlog und kommende Guide-Schritte werden zusammengetragen"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide.steps[5].elements = { { tag = "collect", id = 30, questId = 105 } }
    rxp.questItemList = { [40] = 999 }
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/Quest/Cleanup.lua", ns)
    ns.QuestState = { IsCompleted = function(_, q) return q == 999 end, IsInLog = function() return false end }
    local old = { C_Container = _G.C_Container, C_Item = _G.C_Item, GetNumQuestLogEntries = _G.GetNumQuestLogEntries,
      GetQuestLogTitle = _G.GetQuestLogTitle, GetNumQuestLeaderBoards = _G.GetNumQuestLeaderBoards,
      GetQuestLogLeaderBoard = _G.GetQuestLogLeaderBoard, GetQuestLogSelection = _G.GetQuestLogSelection,
      SelectQuestLogEntry = _G.SelectQuestLogEntry, GetQuestLogQuestText = _G.GetQuestLogQuestText }
    local bag = { [1] = 10, [2] = 20, [3] = 30, [4] = 40, [5] = 50 }
    local names = { [10] = "Altes Ei", [20] = "Roc-Magen", [30] = "Feder", [40] = "Zahn", [50] = "Brief" }
    _G.C_Container = {
      GetContainerNumSlots = function(b) return b == 0 and 5 or 0 end,
      GetContainerItemInfo = function(b, s) return bag[s] and { itemID = bag[s], stackCount = 1 } end,
      GetContainerItemQuestInfo = function() return { isQuestItem = true } end,
    }
    _G.C_Item = {
      GetItemInfoInstant = function(id) return id, "Quest", "", "", 1, 12, 0 end,
      GetItemNameByID = function(id) return names[id] end,
    }
    _G.GetNumQuestLogEntries = function() return 2 end
    _G.GetQuestLogTitle = function(i) return "Q" .. i, 40, nil, false end
    _G.GetNumQuestLeaderBoards = function(i) return i == 1 and 1 or 0 end
    _G.GetQuestLogLeaderBoard = function() return "Roc-Magen: 1/3", "item", false end
    local sel = 2
    _G.GetQuestLogSelection = function() return sel end
    _G.SelectQuestLogEntry = function(i) sel = i end
    _G.GetQuestLogQuestText = function() return sel == 2 and "Bringt diesen Brief zu Gimblethorn." or "", "" end
    ns.Adapter:Init()
    local ok, err = pcall(function()
      local list = ns.Adapter:CleanupItems()
      local got = {}
      for _, e in ipairs(list) do got[#got + 1] = e.id end
      T.eq(table.concat(got, ","), "40", "Ei: keine bekannte Quest; Magen: Ziel; Feder: kommt im Guide; Brief: Questtext; Zahn: Quest 999 abgegeben")
      T.eq(sel, 2, "Auswahl im Questlog bleibt")
    end)
    for k, v in pairs(old) do _G[k] = v end
    S.uninstall()
    if not ok then error(err, 0) end
  end,

  ["Bank-Schritt ohne etwas zum Einlagern: weiter, einmal je Schritt, Schalter aus = bleibt"] = function()
    local rxp = S.newRXP()
    local step = { stepId = 49, active = true, elements = {
      { tag = "goto" }, { tag = "bankdeposit", items = { 8684 } } } }
    rxp.currentGuide = { name = "T", group = "R", steps = { [49] = step } }
    rxp.currentIndex = 49
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/Quest/BankStep.lua", ns)
    ns.db = { window = {} }
    local have = 0
    _G.GetItemCount = function() return have end
    ns.Adapter:Init()
    have = 1
    ns.Adapter:CheckBankStep()
    T.eq(rxp.calls.NextStep, 0, "Gegenstand dabei: zur Bank")
    have = 0
    ns.Adapter:CheckBankStep()
    T.eq(rxp.calls.NextStep, 1)
    ns.Adapter:CheckBankStep()
    T.eq(rxp.calls.NextStep, 1, "nur einmal")
    step.stepId = 50
    ns.db.window.bankSkip = false
    ns.Adapter:CheckBankStep()
    T.eq(rxp.calls.NextStep, 1, "Schalter aus")
    -- Spieltest: fertigen Guide neu geöffnet, Bank-Schritt blieb stehen – die Sperre galt noch von vorher
    ns.db.window.bankSkip = nil
    step.stepId = 49
    ns.Fire(ns.E.GUIDE_CHANGED)
    ns.Adapter:CheckBankStep()
    T.eq(rxp.calls.NextStep, 2, "Guide neu geladen: wieder einmal")
    _G.GetItemCount = nil
    S.uninstall()
  end,

  -- Alten Guide öffnen (Spieltest 45-46 Tanaris: gemerkt 48, offen 38 → RestedXP sprang zum nächsten Guide)
  ["Schrittstand je Schritt aus dem Spiel, Quest-Kennung über RestedXP"] = function()
    local rxp = S.newRXP()
    rxp.currentGuide = { name = "T", steps = {
      { elements = { { tag = "turnin", questId = 1 } } },
      { elements = { { tag = "goto" } } },
      { elements = { { tag = "accept", questId = 2 } } },
    } }
    rxp.GetQuestId = function(id) return id + 100 end
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/Quest/GuideOpen.lua", ns)
    ns.QuestState = { IsCompleted = function(_, id) return id == 101 end, IsInLog = function() return false end }
    ns.Adapter:Init()
    local st = ns.Adapter:GetStepStates()
    T.eq(st[1], "done"); T.eq(st[2], nil); T.eq(st[3], "open")
    S.uninstall()
  end,

  ["Guide aus dem Menü: beginnt bei der ersten offenen Quest"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k", name = "43-44 Tanaris" }
    local saved
    rxp.GetGuideTable = function(group, name) if name == "43-44 Tanaris" then return raw end end
    function rxp:FetchGuide(g) return { key = "k", name = g.name, steps = {} } end
    rxp.ProcessGuideTable = function() return { steps = {
      { stepId = 11, elements = { { tag = "turnin", questId = 1 } } },
      { stepId = 22, elements = { { tag = "accept", questId = 2 } } },
      { stepId = 33, elements = { { tag = "goto" } } },
    } } end
    rxp.GetGuideProgress = function(g) if g == raw then return 3, 33 end return rxp.currentIndex end
    rxp.SaveGuideProgress = function(g, step, id) saved = { g = g, step = step, id = id } end
    local ns = setup({ rxp = rxp })
    ns.GuideOpen = { Plan = function(steps, at, isDone, inLog, how)
      T.eq(at, 3); T.eq(how, "menu"); T.eq(isDone(1), true); T.eq(inLog(2), false)
      return { step = 2, hold = false }
    end }
    ns.QuestState = { IsCompleted = function(_, id) return id == 1 end, IsInLog = function() return false end }
    ns.Adapter:Init()
    ns.gdb = {}
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "menu")
    T.eq(saved.g, raw); T.eq(saved.step, 2); T.eq(saved.id, 22)
    T.eq(ns.gdb.guideLoads[1], "  opened 43-44 Tanaris (menu) at first open step 2: accept 2", "im Verlauf belegt, mit Grund")
    T.eq(rxp.calls.LoadGuide[1], raw)
    S.uninstall()
  end,

  -- Spieltest 43-44 Tanaris: RestedUI hielt Schritt 17 für offen, RestedXP übersprang ihn und alles danach und
  -- lud gleich Feralas. Läuft ein selbst geöffneter Guide direkt nach dem Öffnen bis ans Ende, bleibt er dort stehen.
  ["Guide läuft gleich nach dem Öffnen durch: bleibt am Ende stehen"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k", name = "43-44 Tanaris" }
    rxp.GetGuideTable = function() return raw end
    rxp.ProcessGuideTable = function() return { steps = { { stepId = 1, elements = {} } } } end
    raw.steps = {}
    rxp.SaveGuideProgress = function() end
    local now = 100
    local oldTime = _G.GetTime
    _G.GetTime = function() return now end
    local ns = setup({ rxp = rxp })
    ns.GuideOpen = { Plan = function() return { step = 1, hold = false } end }
    ns.QuestState = { IsCompleted = function() return false end, IsInLog = function() return false end }
    ns.Adapter:Init()
    ns.gdb = {}
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "menu")
    rxp.currentGuide = { key = "k", name = "43-44 Tanaris", steps = {} }
    now = 102
    rxp.functions.next()
    T.eq(rxp.calls.next, 0, "nicht gleich in den nächsten Guide")
    T.eq(ns.Adapter:GetGuide().heldAtEnd, true, "Abschlusskarte")
    T.eq(ns.gdb.guideLoads[#ns.gdb.guideLoads], "  held 43-44 Tanaris at the end right after opening")
    ns.Adapter:LoadNextGuide()
    T.eq(rxp.calls.next, 1, "„Nächster Guide“ lädt weiter")
    -- später selbst zu Ende gespielt: RestedXP springt weiter wie gewohnt
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "menu")
    now = 400
    rxp.functions.next()
    T.eq(rxp.calls.next, 2, "zu Ende gespielt: weiter wie gewohnt")
    _G.GetTime = oldTime
    S.uninstall()
  end,

  -- Spieltest: am angehaltenen Ende bot RestedUI „6 Quests aufräumen“ an, RestedXP sagte „für diesen Guide nicht
  -- verfügbar“ – seine Route geht erst im nächsten Guide weiter
  -- Spieltest: fertiges Tanaris angehalten, /reload → RestedXP lud Tanaris am Ende, sprang zu Feralas, Tab weg
  ["Angehaltener Guide bleibt auch nach /reload am Ende stehen"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k", name = "43-44 Tanaris" }
    rxp.GetGuideTable = function() return raw end
    rxp.ProcessGuideTable = function() return { steps = { { elements = {} } } } end
    raw.steps = {}
    local ns = setup({ rxp = rxp })
    ns.cdb = ns.cdb or {}
    ns.GuideOpen = { Plan = function() return { hold = true, step = 1, finished = true } end }
    ns.QuestState = { IsCompleted = function() return true end, IsInLog = function() return false end }
    rxp.SaveGuideProgress = function() end
    ns.Adapter:Init()
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "menu")
    T.eq(ns.cdb.heldGuide, "43-44 Tanaris", "gemerkt")
    -- „Reload“: Laufzeitstand weg, Charakterdaten bleiben
    ns.Adapter.hold, ns.Adapter.heldAtEnd, ns.Adapter.opened = nil, false, nil
    rxp.currentGuide = { key = "k", name = "43-44 Tanaris", steps = {} }
    rxp.functions.next()
    T.eq(rxp.calls.next, 0, "springt nach dem Reload nicht weiter")
    T.eq(ns.Adapter:GetGuide().heldAtEnd, true, "Abschluss wieder da")
    ns.Adapter:LoadNextGuide()
    T.eq(ns.cdb.heldGuide, nil, "„Nächster Guide“ vergisst es")
    T.eq(rxp.calls.next, 1)
    S.uninstall()
  end,

  ["Annehmbar: Vorquest aus Questie oder RestedXP, fehlt nur, wenn weder abgegeben noch im Log"] = function()
    local rxp = S.newRXP()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local done, log = {}, {}
    ns.QuestState = { IsCompleted = function(_, id) return done[id] == true end,
      IsInLog = function(_, id) return log[id] == true end }
    ns.QuestieData = { GetPrereqs = function(_, id)
      if id == 1189 then return { preSingle = {}, preGroup = { 1188 } } end
      if id == 7 then return { preSingle = { 3, 4 }, preGroup = {} } end
    end }
    T.eq(ns.Adapter:CanTakeQuest(1189), false, "1188 fehlt")
    log[1188] = true
    T.eq(ns.Adapter:CanTakeQuest(1189), true, "1188 im Log: kommt im Guide")
    T.eq(ns.Adapter:CanTakeQuest(7), false, "keine der Alternativen")
    done[4] = true
    T.eq(ns.Adapter:CanTakeQuest(7), true)
    T.eq(ns.Adapter:CanTakeQuest(99), nil, "unbekannt")
    ns.QuestieData = nil
    rxp.currentGuide.group = "*RestedXP Forever"
    rxp.QuestDB = { ["RestedXP Forever"] = { [50] = { previousQuest = 49 }, [51] = { previousQuest = { 1, 2 }, preQuestAny = true } } }
    T.eq(ns.Adapter:CanTakeQuest(50), false, "RestedXPs Daten: 49 fehlt")
    done[2] = true
    T.eq(ns.Adapter:CanTakeQuest(51), true, "eine von beiden reicht")
    T.eq(ns.Adapter:CanTakeQuest(52), nil)
    S.uninstall()
  end,

  -- Spieltest: bei jedem Tab-Wechsel lief Tanaris ab einem anderen Schritt (33, 39 …) sichtbar bis ans Ende
  ["Einmal von selbst ans Ende gelaufen: bei gleichem Quest-Stand gleich am Ende öffnen"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k", name = "43-44 Tanaris" }
    rxp.GetGuideTable = function() return raw end
    rxp.ProcessGuideTable = function() return { steps = { { stepId = 1, elements = {} }, { stepId = 2, elements = {} },
      { stepId = 3, elements = {} } } } end
    raw.steps = {}
    local saved
    rxp.SaveGuideProgress = function(_, step, id) saved = { step = step, id = id } end
    local now, fp = 100, "fp1"
    local oldTime = _G.GetTime
    _G.GetTime = function() return now end
    local ns = setup({ rxp = rxp })
    ns.cdb = ns.cdb or {}
    ns.GuideOpen = { Plan = function() return { step = 1, hold = false } end, Fingerprint = function() return fp end }
    ns.QuestState = { IsCompleted = function() return false end, IsInLog = function() return false end }
    -- Spieltest: kurz war noch der letzte Schritt zu sehen, dann erst der Abschluss
    local heldWhileLoading
    rxp.LoadGuide = function() heldWhileLoading = ns.Adapter.heldAtEnd end
    ns.Adapter:Init()
    ns.gdb = {}
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "tab")
    T.eq(saved.step, 1, "erstes Mal: erste offene Stelle")
    T.eq(heldWhileLoading, false, "noch nicht als fertig bekannt")
    rxp.currentGuide = { key = "k", name = "43-44 Tanaris", steps = {} }
    now = 101
    rxp.functions.next()
    T.eq(ns.cdb.finishedAt["43-44 Tanaris"], "fp1", "RestedXP hat es bewiesen")
    ns.Adapter:LoadNextGuide()
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "tab")
    T.eq(saved.step, 3, "gleicher Stand: gleich am Ende"); T.eq(saved.id, 3)
    T.eq(heldWhileLoading, true, "Abschluss schon beim Laden, kein Aufblitzen des letzten Schritts")
    T.eq(ns.Adapter:GetGuide().heldAtEnd, true, "Abschluss sofort")
    T.eq(ns.gdb.guideLoads[#ns.gdb.guideLoads], "  opened 43-44 Tanaris (tab) finished, at the end")
    fp = "fp2"
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "tab")
    T.eq(saved.step, 1, "Quest-Stand geändert: wieder prüfen")
    _G.GetTime = oldTime
    S.uninstall()
  end,

  ["Quest-Aufräumen nicht am angehaltenen Guide-Ende"] = function()
    local rxp = S.newRXP()
    rxp.orphans = { CanCleanup = function() return true end, ShowCleanup = function() end }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:CanQuestCleanup(), true)
    ns.Adapter.heldAtEnd = true
    T.eq(ns.Adapter:CanQuestCleanup(), false)
    ns.Adapter.heldAtEnd = false
    S.uninstall()
  end,

  ["Fertiger Guide bleibt am Ende stehen, „Nächster Guide“ lädt weiter"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k", name = "43-44 Tanaris" }
    rxp.GetGuideTable = function() return raw end
    rxp.ProcessGuideTable = function() return { steps = { { elements = {} } } } end
    raw.steps = {}
    rxp.SaveGuideProgress = function() error("darf nicht verschoben werden") end
    local ns = setup({ rxp = rxp })
    ns.GuideOpen = { Plan = function() return { hold = true } end }
    ns.QuestState = { IsCompleted = function() return true end, IsInLog = function() return false end }
    ns.Adapter:Init()
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "menu")
    rxp.currentGuide = { key = "k", name = "43-44 Tanaris", steps = {} }
    rxp.functions.next()
    T.eq(rxp.calls.next, 0, "RestedXP springt nicht weiter")
    T.eq(ns.Adapter:GetGuide().heldAtEnd, true)
    rxp.currentGuide.next = "46-47 Feralas"
    rxp.GetGuideTable = function(_, name) if name == "46-47 Feralas" then return { name = name } end return raw end
    rxp.GetGuideName = function(g) return "Anzeige " .. g.name end
    T.eq(ns.Adapter:GetGuide().nextTitle, "Anzeige 46-47 Feralas", "Abschlusskarte nennt den nächsten Guide")
    -- Spieltest: letzter Schritt ist RestedXPs „.next“ (Element ruft next(self-Tabelle) auf) → lud trotzdem weiter
    local nextStep = { active = true }
    rxp.functions.next({ step = nextStep, element = { next = "46-47 Feralas" } })
    T.eq(rxp.calls.next, 0, "„.next“-Schritt des gehaltenen Guides lädt nicht weiter")
    rxp.functions.next(false) -- Abfrage des Nachfolgers
    T.eq(rxp.calls.next, 1, "Abfragen gehen durch")
    rxp.functions.next("Text", nil, "x") -- Aufrufe mit Werten gehen durch
    T.eq(rxp.calls.next, 2)
    ns.Adapter:LoadNextGuide()
    T.eq(rxp.calls.next, 3, "Knopf lädt den nächsten Guide")
    T.eq(ns.Adapter:GetGuide().heldAtEnd, false)
    S.uninstall()
  end,

  ["Fertiger Guide aus dem Menü: am Ende, gleich „abgeschlossen“; Zurückblättern zeigt wieder Schritte"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k", name = "43-44 Tanaris", steps = {} }
    local saved
    rxp.GetGuideTable = function() return raw end
    rxp.ProcessGuideTable = function() return { steps = { { stepId = 1 }, { stepId = 2 }, { stepId = 3 } } } end
    rxp.SaveGuideProgress = function(_, step) saved = step end
    local ns = setup({ rxp = rxp })
    ns.GuideOpen = { Plan = function() return { hold = true, step = 3, finished = true } end }
    ns.QuestState = { IsCompleted = function() return true end, IsInLog = function() return false end }
    ns.gdb = {}
    ns.Adapter:Init()
    ns.Adapter:OpenGuide("R", "43-44 Tanaris", "menu")
    T.eq(saved, 3)
    T.eq(ns.Adapter.heldAtEnd, true, "gleich abgeschlossen, auch wenn RestedXP am Ende nicht weiterwill")
    T.eq(ns.gdb.guideLoads[1], "  opened 43-44 Tanaris (menu) finished, at the end")
    rxp.currentGuide = { key = "k", name = "43-44 Tanaris", steps = { {}, {}, {} } }
    rxp.GetGuideProgress = function() return 1 end
    rxp.SetStep(1)
    T.eq(ns.Adapter.heldAtEnd, false, "zurückgeblättert")
    S.uninstall()
  end,

  ["Halten endet, sobald ein anderer Guide geladen wird; Schalter aus = wie RestedXP"] = function()
    local rxp = S.newRXP()
    local raw = { key = "k", name = "A", steps = {} }
    rxp.GetGuideTable = function() return raw end
    rxp.ProcessGuideTable = function() return { steps = {} } end
    local ns = setup({ rxp = rxp })
    ns.GuideOpen = { Plan = function() return { hold = true } end }
    ns.QuestState = { IsCompleted = function() return true end, IsInLog = function() return false end }
    ns.Adapter:Init()
    ns.Adapter:OpenGuide("R", "A", "menu")
    rxp:LoadGuide({ name = "B" })
    rxp.currentGuide = { name = "A", steps = {} }
    rxp.functions.next()
    T.eq(rxp.calls.next, 1, "nach dem Wechsel gilt wieder RestedXPs Verhalten")
    ns.db = { window = { guideReopen = false } }
    local planned = false
    ns.GuideOpen.Plan = function() planned = true; return { hold = true } end
    ns.Adapter:OpenGuide("R", "A", "menu")
    T.eq(planned, false)
    rxp.functions.next()
    T.eq(rxp.calls.next, 2)
    S.uninstall()
  end,

  -- Flugkarte (Spieltest „zeig mir wo ich hinfliegen muss“): „.fly Ort“ des aktiven Schritts und
  -- RestedXPs Flugpunkt-Namen je Knoten
  ["Flugziel des Schritts und Flugpunkt-Namen"] = function()
    local rxp = S.newRXPWithNav()
    rxp.RXPFrame = rxp.RXPFrame or {}
    rxp.RXPFrame.activeSteps = { { elements = {
      { tag = "fly", location = "STORMWIND", completed = true },
      { tag = "goto" },
      { tag = "fly", location = "IRONFORGE" },
    } } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetFlyLocation(), "IRONFORGE", "erledigte zählen nicht")
    -- Spieltest Feathermoon: Texte des Schritts für den Ersatz („fliegt stattdessen nach Thalanaar“)
    rxp.RXPFrame.activeSteps = { { elements = {
      { tag = "goto", text = "Sprich mit Bera" },
      { text = "Falls ihr die Flugroute nach Feathermoon nicht habt, fliegt nach Thalanaar" },
      { tag = "fly", location = "FEATHERMOON", text = "Fliege nach Festung Feathermoon" },
    } } }
    local loc, text = ns.Adapter:GetFlyLocation()
    T.eq(loc, "FEATHERMOON")
    T.truthy(text and text:find("fliegt nach Thalanaar", 1, true), tostring(text))
    local names = ns.Adapter:GetFlightNames()
    T.eq(names[2], "Stormwind, Elwynn"); T.eq(names[7], "Menethil Harbor, Wetlands")
    rxp.RXPFrame.activeSteps = {}
    T.eq(ns.Adapter:GetFlyLocation(), nil)
    S.uninstall()
  end,

  ["Flugknoten tauschen wx/wy, filtern Fraktion, kennen bekannte"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.Adapter:Init()
    local nodes = ns.Adapter:GetFlightNodes()
    local byId = {}
    for _, n in ipairs(nodes) do byId[n.id] = n end
    T.eq(byId[5], nil, "Horde-Knoten fehlt")
    T.eq(byId[2].wx, -8840.56); T.eq(byId[2].wy, 489.7)
    T.eq(byId[2].known, true); T.eq(byId[7].known, false)
    T.eq(byId[2].enName, "Stormwind, Elwynn")
    T.eq(byId[2].instance, 0)
    S.uninstall()
  end,

  -- Nutzer: Flugpunkte so, wie das Spiel sie zeigt („Dunkelhain, Dämmerwald“, aber „Stormwind, Elwynn“ und
  -- „Southshore, Hillsbrad“ bleiben so). RestedXP speichert je Charakter die Namen der Flugkarte; der englische Name
  -- aus RestedXPs Tabelle bleibt für die Flug-Schritte des Guides („.fly Darkshire“)
  ["Flugknoten: Name wie auf der Flugkarte des Spiels, englischer zum Zuordnen"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.Adapter:Init()
    local old = _G.RXPCData
    _G.RXPCData = { flightPaths = { [2] = "Stormwind, Elwynn", [7] = "Hafen von Menethil, Sumpfland" } }
    local byId = {}
    for _, n in ipairs(ns.Adapter:GetFlightNodes()) do byId[n.id] = n end
    _G.RXPCData = { flightPaths = { [7] = true } }
    local odd = {}
    for _, n in ipairs(ns.Adapter:GetFlightNodes()) do odd[n.id] = n end
    _G.RXPCData = old
    T.eq(byId[7].name, "Hafen von Menethil, Sumpfland"); T.eq(byId[7].enName, "Menethil Harbor, Wetlands")
    T.eq(byId[2].name, "Stormwind, Elwynn")
    T.eq(odd[7].name, "Menethil Harbor, Wetlands", "kein Text gespeichert: englischer Name")
    T.eq(odd[2].name, "Stormwind, Elwynn", "unbekannter Punkt: englischer Name")
    S.uninstall()
  end,

  ["Flugzeit aus FPDB, fehlend nil"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetFlightTime(2, 7), 120)
    T.eq(ns.Adapter:GetFlightTime(2, 99), nil)
    T.eq(ns.Adapter:GetFlightTime(99, 2), nil)
    S.uninstall()
  end,

  -- Nutzer-Kommentar (Fluguhr): Strecken, die RestedXP nicht kennt, aus der eigenen Messung
  ["Flugzeit: unbekannte Strecke aus selbst gemessener Dauer"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.Adapter:Init()
    T.loadAddonFile("RestedUI/Nav/FlightTimes.lua", ns)
    ns.gdb = { flights = {} }
    ns.FlightTimes.Record(ns.gdb.flights, _G.UnitFactionGroup("player"), 2, 99, 77)
    T.eq(ns.Adapter:GetFlightTime(2, 99), 77)
    T.eq(ns.Adapter:GetFlightTime(2, 7), 120, "RestedXPs Zeit hat Vorrang")
    S.uninstall()
  end,

  ["RestedXP-Pfeil bleibt unsichtbar, Pins werden nach UpdateMap entfernt"] = function()
    local rxp = S.newRXPWithNav()
    local pins = S.newPins()
    local ns = setup({ rxp = rxp, libs = { ["HereBeDragons-Pins-2.0"] = pins } })
    ns.Adapter:Init()
    ns.Adapter:SetRXPNavigationVisible(false)
    T.eq(rxp.arrowFrame:GetAlpha(), 0)
    rxp.arrowFrame:SetAlpha(1) -- RestedXPs DrawArrow
    T.eq(rxp.arrowFrame:GetAlpha(), 0)
    T.eq(rxp.arrowFrame:IsMouseEnabled(), false)
    rxp.UpdateMap(true)
    T.eq(pins.removedWorld[#pins.removedWorld], rxp)
    T.eq(pins.removedMini[#pins.removedMini], rxp)
    S.uninstall()
  end,

  ["sichtbar schalten stellt RestedXPs Pfeil her und entfernt nichts mehr"] = function()
    local rxp = S.newRXPWithNav()
    local pins = S.newPins()
    local ns = setup({ rxp = rxp, libs = { ["HereBeDragons-Pins-2.0"] = pins } })
    ns.Adapter:Init()
    ns.Adapter:SetRXPNavigationVisible(false)
    ns.Adapter:SetRXPNavigationVisible(true)
    T.eq(rxp.arrowFrame:GetAlpha(), 1)
    T.eq(rxp.arrowFrame:IsMouseEnabled(), true)
    local before = #pins.removedWorld
    rxp.UpdateMap(true)
    T.eq(#pins.removedWorld, before)
    T.truthy(rxp.updateMapCalls >= 2, "Kartenneuaufbau angestoßen")
    S.uninstall()
  end,

  ["Ruhestein in den nächsten Schritten"] = function()
    local rxp = S.newRXPWithNav()
    rxp.currentGuide.steps[5].elements = { { tag = "hs", text = "Ruhestein" } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:FindUpcomingHearth(3, 8), 5)
    T.eq(ns.Adapter:FindUpcomingHearth(3, 1), nil)
    S.uninstall()
  end,

  ["Start: Fehler in der Navigation stoppt Fenster nicht, RestedXP-Navigation bleibt sichtbar"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.GuideWindow = { Create = function() end, Refresh = function() end }
    ns.FocusBar = { SetEnabled = function() end }
    ns.Arrow = { ConnectNavigator = function() end, Create = function() error("pfeil kaputt") end }
    local navVisible
    local orig = ns.Adapter.SetRXPNavigationVisible
    ns.Adapter.SetRXPNavigationVisible = function(self, v) navVisible = v end
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    local ok = ns.Start()
    T.eq(ok, true)
    T.truthy(navVisible ~= false, "RestedXP-Pfeil nicht versteckt")
    T.truthy(tostring(ns.errors[#ns.errors]):find("pfeil kaputt", 1, true), "Fehler gemerkt")
    ns.Adapter.SetRXPNavigationVisible = orig
    S.uninstall()
  end,

  ["Start: Pfeil läuft, RestedXP-Navigation wird unsichtbar"] = function()
    local ns = setup({ rxp = S.newRXPWithNav() })
    ns.GuideWindow = { Create = function() end, Refresh = function() end }
    ns.FocusBar = { SetEnabled = function() end }
    ns.Arrow = { ConnectNavigator = function() end, Create = function() end }
    local navVisible
    local orig = ns.Adapter.SetRXPNavigationVisible
    ns.Adapter.SetRXPNavigationVisible = function(self, v) navVisible = v end
    _G.RestedUIDB, _G.RestedUICharDB = nil, nil
    ns.Start()
    T.eq(navVisible, false)
    ns.Adapter.SetRXPNavigationVisible = orig
    S.uninstall()
  end,

  -- Nutzer (wie Zygor): Pfeil und Linie zum aktuellen Schritt, nicht zum Nebenbei-Ziel, das RestedXP voranstellt
  -- (Spieltest: Linie zu „Lauf zur schimmernden Ebene“, an derselben Stelle stand zufällig Schritt 89)
  ["Pfeilziel: aktueller Schritt vor Nebenbei-Schritt, abschaltbar"] = function()
    local rxp = S.newRXPWithNav()
    local side = { wx = 900, wy = 900, instance = 0, zone = 1441, x = 70, y = 70, arrow = true, text = "Lauf",
                   step = { index = 84, active = true, sticky = true } }
    local cur = { wx = 800, wy = 800, instance = 0, zone = 1441, x = 77, y = 77, arrow = true, text = "Kravel",
                  step = { index = 86, active = true } }
    rxp.activeWaypoints = { side, cur }
    rxp.arrowFrame.element = side
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.db = { nav = {} }
    T.eq(ns.Adapter:GetArrowTarget().stepIndex, 86)
    local isTarget = {}
    for _, w in ipairs(ns.Adapter:GetMapWaypoints()) do isTarget[w.stepIndex] = w.isTarget end
    T.eq(isTarget[86], true); T.eq(isTarget[84], false, "Nebenbei-Ziel bekommt einen eigenen Punkt")
    cur.skip = true
    T.eq(ns.Adapter:GetArrowTarget().stepIndex, 84, "aktueller Schritt ohne offenen Wegpunkt: wie RestedXP")
    cur.skip = nil
    ns.db.nav.arrowCurrent = false
    T.eq(ns.Adapter:GetArrowTarget().stepIndex, 84, "aus: wie RestedXP")
    S.uninstall()
  end,

  ["Pfeilziel nur, solange RestedXPs Element noch aktiv ist"] = function()
    local rxp = S.newRXPWithNav()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local el = rxp.arrowFrame.element
    table.remove(rxp.activeWaypoints, 1) -- RestedXP hat es nicht mehr in activeWaypoints
    T.eq(ns.Adapter:GetArrowTarget(), nil, "nicht mehr in activeWaypoints")
    table.insert(rxp.activeWaypoints, 1, el)
    el.skip = true
    T.eq(ns.Adapter:GetArrowTarget(), nil, "übersprungen")
    el.skip = nil
    el.step.active = false
    T.eq(ns.Adapter:GetArrowTarget(), nil, "Schritt nicht mehr aktiv")
    el.step.active = true
    T.truthy(ns.Adapter:GetArrowTarget(), "wieder gültig")
    S.uninstall()
  end,

  ["Flugzeit fällt auf Gegenrichtung zurück"] = function()
    local rxp = S.newRXPWithNav()
    rxp.FPDB.Alliance[7][2] = nil
    rxp.FPDB.Alliance[2][7] = 120
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetFlightTime(7, 2), 120)
    S.uninstall()
  end,

  ["RestedXPs Weltkarten-Linien bleiben auch nach Kartenwechsel unsichtbar"] = function()
    local rxp = S.newRXPWithNav()
    local line = S.newFrame("rxpLine")
    line.lineData = {}
    local canvas = S.newFrame("canvas")
    canvas._children = { line }
    _G.WorldMapFrame = { GetCanvas = function() return canvas end }
    local ns = setup({ rxp = rxp, libs = { ["HereBeDragons-Pins-2.0"] = S.newPins() } })
    ns.Adapter:Init()
    ns.Adapter:SetRXPNavigationVisible(false)
    line:Show() -- RestedXPs DisplayLines → SetShown(true)
    T.eq(line:GetAlpha(), 0)
    T.eq(line:IsMouseEnabled(), false)
    _G.WorldMapFrame = nil
    S.uninstall()
  end,

  ["Quest-IDs des aktuellen Guides"] = function()
    local ns = setup()
    ns.Adapter:Init()
    local ids = ns.Adapter:GetGuideQuestIds()
    for i = 1, 5 do T.eq(ids[100 + i], true) end
    T.eq(ns.Adapter:GetGuideKey(), "G|S|N")
    S.uninstall()
  end,

  ["Überspringen setzt skip nur für betroffene Quests"] = function()
    local rxp = S.newRXP()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local n = ns.Adapter:ApplyQuestSkips({ [103] = true, [999] = true })
    T.eq(n, 1)
    T.eq(rxp.currentGuide.steps[3].elements[1].skip, true)
    T.eq(rxp.currentGuide.steps[2].elements[1].skip, nil)
    T.eq(rxp.updateSteps, true)
    T.truthy(rxp.calls.UpdateMap > 0, "Karte aktualisiert")
    T.eq(ns.Adapter:ApplyQuestSkips({}), 0)
    S.uninstall()
  end,

  -- Teil 7: Quest-Check ohne Questie – RestedXPs geparste Guides (echte Struktur: Metadaten-
  -- Einträge ohne steps, geparste Guides mit steps; derselbe Guide unter mehreren Schlüsseln)
  ["GetParsedGuides: nur geparste Guides mit Schritten, jeder einmal"] = function()
    local rxp = S.newRXP()
    local parsed = { name = "32-33", steps = { { elements = { { tag = "accept", questId = 1 } } } } }
    rxp.guides = { ["A"] = { name = "meta", length = 1234 }, ["B"] = parsed, ["B2"] = parsed, ["C"] = "kaputt" }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local list = ns.Adapter:GetParsedGuides()
    T.eq(#list, 1)
    T.eq(list[1], parsed)
    S.uninstall()
  end,

  -- Folgequests in den nächsten Guides (#next, auch „a;b“ und „Gruppe\Name“)
  ["GetUpcomingGuideQuestIds: Quests der nächsten Guides entlang #next"] = function()
    local rxp = S.newRXP()
    local grp = rxp.currentGuide.group
    rxp.currentGuide.next = "Gibtsnicht;33-35 Arathi"
    rxp.guideTables = rxp.guideTables or {}
    rxp.guideTables[grp .. "||33-35 Arathi"] = { name = "33-35 Arathi", group = grp, next = "Andere\\35-37 STV",
      steps = { { elements = { { tag = "accept", questId = 1303 } } } } }
    rxp.guideTables["Andere||35-37 STV"] = { name = "35-37 STV", group = "Andere",
      steps = { { elements = { { tag = "turnin", questId = 1304 } } } } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local ids = ns.Adapter:GetUpcomingGuideQuestIds(3)
    T.eq(ids[1303], true); T.eq(ids[1304], true)
    T.eq(ids[1301], nil, "nicht der aktuelle Guide")
    S.uninstall()
  end,

  ["RestedXP-Optionen über die AceConfig-Registry"] = function()
    local tables = { ["RestedXP Guides"] = { type = "group", args = {} } }
    local registry = { callbacks = {} }
    function registry:GetOptionsTable(app, uiType, uiName)
      if uiType ~= "dialog" or uiName ~= "RestedUI-1.0" then return nil end
      return tables[app]
    end
    function registry.RegisterCallback(target, event, fn) registry.callbacks[event] = { target = target, fn = fn } end
    local notified
    function registry:NotifyChange(app) notified = app end
    local ns = setup({ libs = { ["AceConfigRegistry-3.0"] = registry } })
    ns.Adapter:Init()
    local app, opts = ns.Adapter:GetRXPOptions()
    T.eq(app, "RestedXP Guides")
    T.eq(opts, tables["RestedXP Guides"])
    ns.Adapter:NotifyRXPOptions()
    T.eq(notified, "RestedXP Guides")
    local hits = 0
    ns.Adapter:OnRXPOptionsChanged(function() hits = hits + 1 end)
    local cb = registry.callbacks.ConfigTableChange
    T.truthy(cb, "Callback registriert")
    local fn = type(cb.fn) == "function" and cb.fn or cb.target[cb.fn]
    fn(cb.target, "ConfigTableChange", "Questie")
    T.eq(hits, 0, "fremde Tabelle ignoriert")
    fn(cb.target, "ConfigTableChange", "RestedXP Guides")
    T.eq(hits, 1)
    S.uninstall()
  end,

  ["ohne Registry oder Tabelle keine Optionen"] = function()
    local ns = setup()
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetRXPOptions(), nil)
    S.uninstall()
  end,

  ["Freigeben nimmt skip an RestedXPs Elementen zurück"] = function()
    local rxp = S.newRXP()
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    ns.Adapter:ApplyQuestSkips({ [103] = true })
    rxp.updateSteps = nil
    ns.Adapter:ClearQuestSkips({ [103] = true })
    T.eq(rxp.currentGuide.steps[3].elements[1].skip, nil)
    T.eq(rxp.updateSteps, true)
    S.uninstall()
  end,

  ["Pfeilziel: Zielzone aus dem „.zone“ des Schritts"] = function()
    local rxp = S.newRXPWithNav()
    local el = rxp.arrowFrame.element
    el.step.elements = { el, { tag = "zone", map = 1455, step = el.step } }
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetArrowTarget().goalMap, 1455)
    el.step.elements = { el }
    T.eq(ns.Adapter:GetArrowTarget().goalMap, nil)
    S.uninstall()
  end,

  ["Questziele einer Quest (Art, Text, erfüllt) aus RestedXP"] = function()
    local rxp = S.newRXP()
    rxp.GetQuestObjectives = function(id)
      return id == 1382 and { { type = "reputation", text = "Gelkisklan: Neutral / Freundlich", finished = false } } or nil
    end
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local list = ns.Adapter:GetQuestObjectives(1382)
    T.eq(#list, 1); T.eq(list[1].type, "reputation"); T.eq(list[1].finished, false)
    T.eq(list[1].text, "Gelkisklan: Neutral / Freundlich")
    T.eq(#ns.Adapter:GetQuestObjectives(5), 0)
    S.uninstall()
  end,

  ["Gruppe: Meldungen und Schritte der Mitglieder aus RestedXPs Nachrichten, ohne selbst zu senden"] = function()
    local rxp = S.newRXP()
    local received = {}
    rxp.comms = { _commPrefix = "RXPGComms", players = { Mira = { isRxp = true, xpPercentage = 82, class = "HUNTER" } } }
    function rxp.comms:OnCommReceived(prefix, data, dist, sender) received[#received + 1] = data end
    function rxp.comms:Deserialize(data) return true, data end -- Attrappe: Tabelle geht durch
    rxp.v2 = { state = { player = { Mira = { pendingActivePartySteps = { { index = 7 } } } } } }
    function rxp.v2:DecodePlayerActiveSteps(payload) return payload == "enc" and { { index = 30, text = "x" } } or nil end
    local ns = setup({ rxp = rxp })
    ns.Adapter:Init()
    local got = {}
    T.eq(ns.Adapter:HookParty(function(kind, sender, data) got[#got + 1] = { kind, sender, data } end), true)
    rxp.comms:OnCommReceived("RXPGComms", { command = "REPLY", player = { name = "Mira" }, guide = { name = "35-37 Desolace" } },
      "PARTY", "Mira-Forever")
    rxp.comms:OnCommReceived("RXPGComms", { command = "STEP", encodedPayload = "enc" }, "PARTY", "Mira-Forever")
    rxp.comms:OnCommReceived("Other", { command = "STEP", encodedPayload = "enc" }, "PARTY", "Mira")
    T.eq(#received, 3, "RestedXP bekommt alles wie bisher")
    T.eq(#got, 2)
    T.eq(got[1][1], "announce"); T.eq(got[1][2], "Mira"); T.eq(got[1][3].guide, "35-37 Desolace")
    T.eq(got[2][1], "steps"); T.eq(got[2][2], "Mira-Forever"); T.eq(got[2][3][1].index, 30)
    local p = ns.Adapter:GetPartyPlayer("Mira")
    T.eq(p.isRxp, true); T.eq(p.xp, 82)
    T.eq(ns.Adapter:GetPartySteps("Mira")[1].index, 7, "schon empfangene Schritte (nach /reload)")
    T.eq(ns.Adapter:GetPartyPlayer("Niemand"), nil)
    -- /rui debug (Nutzer seirodomo, Multibox: zweiter Charakter „ohne RestedXP“): was ankommt, was RestedXP weiß
    local lines = ns.Adapter:DebugParty()
    local all = table.concat(lines, "\n")
    T.truthy(lines[1]:find("hooked=true", 1, true), lines[1])
    T.truthy(lines[1]:find("msgs=2 announce=1 steps=1", 1, true), lines[1])
    T.truthy(all:find("rxpPlayer Mira isRxp=true", 1, true), all)
    T.truthy(all:find("rxpState Mira pending=1", 1, true), all)
    S.uninstall()
  end,

  -- Nutzerwunsch: Namen im Guide-Text in Spielsprache (RestedXP lässt sie in deutschen Guides englisch)
  ["Guide-Text: NPC-Namen über RestedXPs eigene Namensliste in Spielsprache"] = function()
    local savedLocale = _G.GetLocale
    _G.GetLocale = function() return "deDE" end
    local rxp = S.newRXP()
    rxp.GetCreatureName = function(n) return n == "Smeed Scrabblescrew" and "Smeed Schraubenbuddel" or n end
    rxp.RXPFrame.activeSteps[1].elements[1].text = "Sprecht mit |cRXP_FRIENDLY_Smeed Scrabblescrew|r"
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/GuideNames.lua", ns)
    local ok, err = pcall(function()
      ns.Adapter:Init()
      local text
      for _, st in ipairs(ns.Adapter:GetActiveSteps()) do
        if st.index == 3 then text = st.tasks[1].text end
      end
      T.eq(text, "Sprecht mit |cRXP_FRIENDLY_Smeed Schraubenbuddel|r")
      T.eq(ns.Adapter:CreatureName("Smeed Scrabblescrew"), "Smeed Schraubenbuddel")
    end)
    _G.GetLocale = savedLocale
    S.uninstall()
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest: im aktiven Schritt hat RestedXP die Marken schon in Farbcodes umgewandelt
  ["Guide-Text: Namen auch in schon eingefärbtem Text (Farbe nach RestedXPs Farbtabelle)"] = function()
    local savedLocale = _G.GetLocale
    _G.GetLocale = function() return "deDE" end
    local rxp = S.newRXP()
    rxp.GetCreatureName = function(n) return n == "Aged Kodo" and "Gealterter Kodo" or n end
    rxp.guideTextColors = { ["RXP_ENEMY_"] = "FFFF5722", ["RXP_LOOT_"] = "FF00BCD4" }
    rxp.RXPFrame.activeSteps[1].elements[1].text = "Tötet |cFFFF5722Aged Kodos|r"
    local ns = setup({ rxp = rxp })
    T.loadAddonFile("RestedUI/GuideNames.lua", ns)
    local ok, err = pcall(function()
      ns.Adapter:Init()
      local text
      for _, st in ipairs(ns.Adapter:GetActiveSteps()) do
        if st.index == 3 then text = st.tasks[1].text end
      end
      T.eq(text, "Tötet |cFFFF5722Gealterter Kodo|r")
    end)
    _G.GetLocale = savedLocale
    S.uninstall()
    T.truthy(ok, tostring(err))
  end,
  -- Performance: Pfeil, Fenster, Karte und Ruhestein fragen dieselben Schritte mehrmals pro Sekunde ab;
  -- übersetzt wird nur einmal, bis RestedXP etwas meldet, jemand leert oder die halbe Sekunde um ist
  ["Schritte: wiederholt gefragt, einmal übersetzt; neu nach Meldung, Leeren oder Ablauf"] = function()
    local ns, ctl, fired, rxp = setup()
    local now = 100
    local savedTime = _G.GetTime
    _G.GetTime = function() return now end
    local ok, err = pcall(function()
      ns.Adapter:Init()
      local calls, orig = 0, ns.Mapping.MapStep
      ns.Mapping.MapStep = function(...) calls = calls + 1; return orig(...) end
      ns.Adapter:GetActiveSteps(); ns.Adapter:GetActiveSteps()
      T.eq(calls, 2, "zwei aktive Schritte, je einmal")
      local first = ns.Adapter:GetActiveSteps()[1]
      T.eq(calls, 2)
      rxp.SetElementComplete()
      T.eq(ns.Adapter:GetActiveSteps()[1] ~= first, true, "nach Meldung von RestedXP neu")
      T.eq(calls, 4)
      ns.Adapter:InvalidateSteps()
      ns.Adapter:GetActiveSteps()
      T.eq(calls, 6, "nach Leeren neu")
      now = now + 0.6
      ns.Adapter:GetActiveSteps()
      T.eq(calls, 8, "nach Ablauf neu")
    end)
    _G.GetTime = savedTime
    S.uninstall()
    T.truthy(ok, tostring(err))
  end,
}
