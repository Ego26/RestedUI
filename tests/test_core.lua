local function newCore()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  return ns
end

-- Navigation starten mit Attrappen: jede Teilfunktion trägt sich ins Protokoll ein; fail = Name, der Fehler wirft
local function startNav(fail, questie)
  local ns = newCore()
  local log = {}
  local function mod(name, extra)
    local m = { Start = function()
      log[#log + 1] = name
      if fail == name then error(name .. " kaputt") end
    end }
    for k, v in pairs(extra or {}) do m[k] = v end
    ns[name] = m
    return m
  end
  local lookups = {}
  ns.Adapter = setmetatable({
    SetRXPNavigationVisible = function(_, on) log[#log + 1] = "rxpNav=" .. tostring(on) end,
    SetRXPPartyHidden = function(_, on) log[#log + 1] = "rxpParty=" .. tostring(on) end,
    InvalidateSteps = function() end,
  }, { __index = function(_, k)
    if k:find("^Set") then return function(_, fn) lookups[k] = fn end end
  end })
  for _, n in ipairs({ "FlightTimes", "MapOverlay", "Gossip", "NpcMarker", "Departure", "RepCheck", "XPGoal",
                       "TaxiHint" }) do mod(n) end
  mod("Party", { Enabled = function() return true end })
  mod("NpcBook", { IdByName = function(_, name) return "book:" .. name end })
  ns.gdb = { npcs = {} }
  ns.Arrow = {
    ConnectNavigator = function() log[#log + 1] = "connect"; if fail == "Arrow" then error("Pfeil kaputt") end end,
    Create = function() log[#log + 1] = "create" end,
  }
  if questie then
    ns.QuestieData = { IsAvailable = function() return true end, StartNameIndex = function() log[#log + 1] = "names" end,
      NpcIdByName = function(_, name) return "questie:" .. name end }
    ns.QuestData = { HasQuestie = function() return true end }
  end
  local errs, oldEh = {}, _G.geterrorhandler
  _G.geterrorhandler = function() return function(e) errs[#errs + 1] = tostring(e) end end
  ns.StartNavigation()
  _G.geterrorhandler = oldEh
  return ns, log, errs, lookups
end

return {
  ["StartNavigation: alles in fester Reihenfolge, RestedXPs Pfeil erst aus, wenn unserer läuft"] = function()
    local ns, log, errs = startNav()
    T.eq(table.concat(log, ","), "NpcBook,FlightTimes,connect,create,MapOverlay,rxpNav=false,Gossip,NpcMarker,"
      .. "Departure,RepCheck,XPGoal,Party,rxpParty=true,TaxiHint")
    T.eq(#errs, 0); T.eq(ns.navigationReady, true)
  end,

  ["StartNavigation: Pfeil kaputt → keine Karte, RestedXPs Pfeil bleibt, der Rest startet"] = function()
    local ns, log, errs = startNav("Arrow")
    T.eq(table.concat(log, ","), "NpcBook,FlightTimes,connect,Gossip,NpcMarker,Departure,RepCheck,XPGoal,Party,"
      .. "rxpParty=true,TaxiHint")
    T.eq(#errs, 1); T.truthy(errs[1]:find("Pfeil kaputt"))
    T.eq(ns.navigationReady, false)
  end,

  ["StartNavigation: ein Teil kaputt → gemeldet, die übrigen starten trotzdem"] = function()
    for _, name in ipairs({ "FlightTimes", "MapOverlay", "Gossip", "NpcMarker", "Departure", "RepCheck", "XPGoal",
                            "Party", "TaxiHint" }) do
      local ns, log, errs = startNav(name)
      T.eq(#errs, 1, name); T.truthy(errs[1]:find(name .. " kaputt"), name)
      T.eq(log[#log], "TaxiHint", name .. ": bis zum Ende")
      T.eq(ns.navigationReady, true, name)
    end
    local _, log, errs = startNav("NpcBook")
    T.eq(#errs, 0, "NpcBook still"); T.eq(log[#log], "TaxiHint")
  end,

  ["StartNavigation: NPC-Nummern aus Questie, ohne Questie selbst gelernt"] = function()
    local _, log, _, lookups = startNav(nil, true)
    T.eq(log[1], "names", "Namenssuche zuerst")
    T.eq(lookups.SetNpcIdLookup("Gryan"), "questie:Gryan")
    for _, k in ipairs({ "SetNpcNameLookup", "SetNpcResolver", "SetQuestCreatures" }) do T.truthy(lookups[k], k) end
    local _, _, _, own = startNav()
    T.eq(own.SetNpcIdLookup("Gryan"), "book:Gryan")
    T.eq(own.SetNpcResolver, nil, "ohne Questie kein Auflöser")
  end,

  -- Spieltest: beim Skalieren rutschte der Pfeil nach oben – der Versatz zählt in Einheiten des Rahmens
  ["ScaledPoint: Drehpunkt bleibt beim Skalieren am selben Bildschirmort"] = function()
    local ns, G = newCore(), dofile("tests/scalegeo.lua")
    for _, c in ipairs({
      { { "TOP", "UIParent", "TOP", 0, -120 }, "CENTER" },
      { { "RIGHT", "UIParent", "RIGHT", -40, 0 }, "TOPLEFT" },
      { { "TOPLEFT", "UIParent", "TOPLEFT", 300, -200 }, "TOPLEFT" },
      { { "BOTTOMRIGHT", "UIParent", "CENTER", 15, 40 }, "CENTER" },
    }) do
      local p, pivot = c[1], c[2]
      for _, s in ipairs({ { 1, 0.5 }, { 0.8, 1.6 }, { 1.3, 1 } }) do
        local x, y = G.OnScreen(p, 160, 96, s[1], pivot)
        local q = ns.ScaledPoint(p, 160, 96, s[1], s[2], pivot)
        local x2, y2 = G.OnScreen(q, 160, 96, s[2], pivot)
        local what = p[1] .. " " .. s[1] .. "→" .. s[2]
        T.truthy(math.abs(x - x2) < 1e-6 and math.abs(y - y2) < 1e-6, what .. ": " .. x .. "," .. y .. " ≠ " .. x2 .. "," .. y2)
        T.eq(q[1], p[1], "Anker bleibt"); T.eq(q[3], p[3], "Bezugspunkt bleibt")
      end
    end
  end,

  ["ScaledPoint: ohne gültige Skalierung bleibt der Punkt unverändert"] = function()
    local ns = newCore()
    local p = { "TOP", "UIParent", "TOP", 0, -120 }
    for _, s in ipairs({ { nil, 1 }, { 1, nil }, { 0, 1 }, { 1, 0 } }) do
      local q = ns.ScaledPoint(p, 160, 96, s[1], s[2], "CENTER")
      T.eq(q[4], 0); T.eq(q[5], -120)
    end
    T.eq(ns.ScaledPoint(nil, 1, 1, 1, 2, "CENTER"), nil)
  end,

  -- Performance: RestedXP meldet Guide, Schritt und Aufgaben oft im selben Frame → einmal neu aufbauen
  ["Coalesce: mehrere Aufrufe im selben Frame → einmal ausgeführt, Fehler gemeldet"] = function()
    local ns = newCore()
    local timers, savedTimer = {}, _G.C_Timer
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local runs = 0
    local f = ns.Coalesce(function() runs = runs + 1 end)
    f(); f(); f()
    T.eq(#timers, 1, "ein Timer"); T.eq(runs, 0, "erst im nächsten Frame")
    timers[1]()
    T.eq(runs, 1)
    f()
    T.eq(#timers, 2, "danach wieder planbar")
    local reported
    ns.ReportError = function(e) reported = e end
    local bad = ns.Coalesce(function() error("kaputt") end)
    bad(); timers[3]()
    _G.C_Timer = savedTimer
    T.truthy(reported and tostring(reported):find("kaputt"), "Fehler gemeldet")
  end,

  -- Info-Seite und Optionsfenster zeigen die Version aus der .toc (## Version)
  ["Version: aus der .toc (C_AddOns, sonst alte API, sonst ?)"] = function()
    local ns = newCore()
    _G.C_AddOns = { GetAddOnMetadata = function(a, k) return (a == "RestedUI" and k == "Version") and "1.0.0" or nil end }
    T.eq(ns.Version(), "1.0.0")
    _G.C_AddOns = nil
    _G.GetAddOnMetadata = function(a, k) return (a == "RestedUI" and k == "Version") and "1.0.1" or nil end
    T.eq(ns.Version(), "1.0.1")
    _G.GetAddOnMetadata = nil
    T.eq(ns.Version(), "?")
  end,

  ["bus ruft alle Listener mit Argumenten"] = function()
    local ns = newCore()
    local got = {}
    ns.On("X", function(a, b) got[#got + 1] = a .. b end)
    ns.On("X", function(a, b) got[#got + 1] = b .. a end)
    ns.Fire("X", "1", "2")
    T.eq(#got, 2)
    -- Reihenfolge der Listener ist die Registrierungsreihenfolge
    T.eq(got[1], "12")
    T.eq(got[2], "21")
  end,

  ["Off entfernt Listener"] = function()
    local ns = newCore()
    local calls = 0
    local fn = function() calls = calls + 1 end
    ns.On("X", fn)
    ns.Off("X", fn)
    ns.Fire("X")
    T.eq(calls, 0)
  end,

  ["Fehler in einem Listener stoppt die anderen nicht"] = function()
    local ns = newCore()
    local calls = 0
    local oldPrint = print
    print = function() end
    ns.On("X", function() error("boom") end)
    ns.On("X", function() calls = calls + 1 end)
    ns.Fire("X")
    print = oldPrint
    T.eq(calls, 1)
  end,

  ["ApplyDefaults ergänzt rekursiv ohne zu überschreiben"] = function()
    local ns = newCore()
    local t = { window = { scale = 1.2 } }
    ns.ApplyDefaults(t, { window = { scale = 1, locked = false }, focus = false })
    T.eq(t.window.scale, 1.2)
    T.eq(t.window.locked, false)
    T.eq(t.focus, false)
  end,

  ["ApplyDefaults kopiert Tabellen statt sie zu teilen"] = function()
    local ns = newCore()
    local defaults = { point = { "TOP", 0 } }
    local a, b = {}, {}
    ns.ApplyDefaults(a, defaults)
    ns.ApplyDefaults(b, defaults)
    a.point[2] = 99
    T.eq(b.point[2], 0)
    T.eq(defaults.point[2], 0)
  end,

  ["ParseSlash erkennt Befehle unabhängig von Groß-/Kleinschreibung"] = function()
    local ns = newCore()
    T.eq(ns.ParseSlash(""), "toggle")
    T.eq(ns.ParseSlash("fonts"), "fonts", "Diagnose der Schriftprüfung")
    T.eq(ns.ParseSlash(nil), "toggle")
    T.eq(ns.ParseSlash("focus"), "focus")
    T.eq(ns.ParseSlash("rxp"), "rxp")
    T.eq(ns.ParseSlash("reset"), "reset")
    T.eq(ns.ParseSlash("FOCUS "), "focus")
    T.eq(ns.ParseSlash("  Rxp"), "rxp")
    T.eq(ns.ParseSlash("xyz"), "help")
    T.eq(ns.ParseSlash("help"), "help")
    T.eq(ns.ParseSlash("debug"), "debug")
  end,

  ["Event-Konstanten existieren"] = function()
    local ns = newCore()
    for _, k in ipairs({ "GUIDE_CHANGED", "STEP_CHANGED", "TASKS_UPDATED", "ADAPTER_READY", "ADAPTER_FAILED" }) do
      T.eq(ns.E[k], k)
    end
  end,


  ["Defaults haben Anpassungswerte"] = function()
    local ns = newCore()
    local db = ns.ApplyDefaults({}, ns.DEFAULTS)
    T.eq(db.window.fontSize, "normal")
    T.eq(db.window.bgAlpha, 1)
    T.eq(db.window.nextCount, 3)
    T.eq(db.window.showSide, true)
    T.eq(db.window.width, nil)
    T.eq(db.window.height, nil)
  end,

  ["Pfeil und Kartenlinien nur bei sichtbarem Guide-Fenster"] = function()
    -- Spieltest: Fenster per Minimap-Knopf ausgeblendet → Pfeil und Linien blieben stehen (wie Zygor: alles weg)
    local ns = newCore()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    T.eq(ns.NavShown(), true)
    T.eq(ns.ArrowShown(), true)
    ns.db.window.shown = false
    T.eq(ns.NavShown(), false)
    T.eq(ns.ArrowShown(), false)
  end,

  -- Pfeil, Weg auf der Karte und Gebiete sind getrennte Schalter (wie Zygor/RestedXP). Pfeil aus = gar kein
  -- Pfeil (Nutzer); die Navigation rechnet weiter, solange der Weg auf der Karte an ist.
  ["Pfeil aus, Weg an: Navigation läuft ohne Pfeil"] = function()
    local ns = newCore()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    ns.db.nav.arrow = false
    T.eq(ns.ArrowShown(), false)
    T.eq(ns.NavShown(), true, "Weg auf der Karte braucht die Navigation")
    ns.db.nav.mapLine = false
    T.eq(ns.NavShown(), false, "weder Pfeil noch Weg: nichts zu rechnen")
  end,

  -- Nutzer-Meldung: „RestedUI arrow“ aus, „Areas on map“ an → die Gebiete verschwanden mit dem Pfeil.
  -- Gebiete hängen nur an ihrer eigenen Option; der Minimap-Knopf („alles ausblenden“) gilt weiter für beides.
  ["Questgebiete unabhängig vom Pfeil, aber weg mit dem Guide-Fenster"] = function()
    local ns = newCore()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    T.eq(ns.AreasShown(), true)
    ns.db.nav.arrow = false
    T.eq(ns.AreasShown(), true, "Pfeil aus: Gebiete bleiben")
    ns.db.window.shown = false
    T.eq(ns.AreasShown(), false, "alles ausgeblendet")
    ns.db.window.shown = true
    ns.db.nav.areas = false
    T.eq(ns.AreasShown(), false, "Gebiete selbst aus")
  end,

  ["Fokusleiste nur bei Fokus-Modus und sichtbarem Guide"] = function()
    -- Guide ausgeblendet → Leiste weg; Fokus-Modus bleibt gemerkt und kommt mit dem Guide zurück
    local ns = newCore()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    T.eq(ns.FocusShown(), false)
    ns.db.focus.enabled = true
    T.eq(ns.FocusShown(), true)
    ns.db.window.shown = false
    T.eq(ns.FocusShown(), false)
    T.eq(ns.db.focus.enabled, true)
  end,

  -- Nutzer-Kommentar (cralor): im Fokus standen Fenster, Pille und Pfeil mit denselben Angaben da →
  -- im Fokus ist das Fenster ganz weg (nicht mehr eingeklappt), nur Pille und Pfeil bleiben
  -- drei Ansichten (Normal, Kompakt, Fokus): Fokus an/aus über Taste, /rui focus, Pille, Profile →
  -- zurück in die zuletzt benutzte Ansicht
  ["ViewOnFocus: Fokus merkt sich die vorige Ansicht und kehrt dorthin zurück"] = function()
    local ns = newCore()
    T.eq(ns.DEFAULTS.window.view, "normal")
    local v, last = ns.ViewOnFocus(true, "compact", nil)
    T.eq(v, "focus"); T.eq(last, "compact")
    v, last = ns.ViewOnFocus(false, v, last)
    T.eq(v, "compact"); T.eq(last, "compact")
    T.eq((ns.ViewOnFocus(false, "focus", nil)), "normal", "ohne gemerkte Ansicht: Normal")
    T.eq((ns.ViewOnFocus(false, "compact", "normal")), "compact", "Fokus war nicht an: Ansicht bleibt")
    v, last = ns.ViewOnFocus(true, "focus", "compact")
    T.eq(v, "focus"); T.eq(last, "compact", "schon im Fokus: Gemerktes bleibt")
  end,

  ["Fenster sichtbar nur ohne Fokus-Modus und wenn der Guide gezeigt wird"] = function()
    local ns = newCore()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    T.eq(ns.WindowShown(), true)
    ns.db.focus.enabled = true
    T.eq(ns.WindowShown(), false, "Fokus: nur Pille und Pfeil")
    T.eq(ns.NavShown(), true, "Pfeil und Karte laufen im Fokus weiter")
    ns.db.focus.enabled = false
    ns.db.window.shown = false
    T.eq(ns.WindowShown(), false)
  end,

  ["Fenster ein-/ausblenden meldet sich auf dem Bus"] = function()
    local ns = newCore()
    T.truthy(ns.E.VISIBILITY_CHANGED, "Ereignis fehlt")
  end,

  ["ParseSlash kennt options und unskip"] = function()
    local ns = newCore()
    T.eq(ns.ParseSlash("options"), "options")
    T.eq(ns.ParseSlash("OPTIONS"), "options")
    T.eq(ns.ParseSlash("unskip"), "unskip")
    -- Release ohne Dev-Datei: kein Testbefehl
    T.eq(ns.ParseSlash("testkarte"), "help")
  end,

  ["Dev-Befehle: nur was die Dev-Datei einträgt, vor der RestedXP-Prüfung"] = function()
    local ns = newCore()
    local ran = 0
    ns.DevCommands = { testkarte = function() ran = ran + 1 end }
    T.eq(ns.ParseSlash("TestKarte"), "dev")
    T.eq(ns.ParseSlash("testcard"), "help")
    ns.HandleSlash("testkarte")
    T.eq(ran, 1)
  end,
}
