local function load(locale)
  _G.GetLocale = function() return locale or "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  local oldCF = _G.CreateFrame
  _G.CreateFrame = nil -- kein Font-Preloader in Theme.lua
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  _G.CreateFrame = oldCF
  T.loadAddonFile("RestedUI/Fonts.lua", ns)
  T.loadAddonFile("RestedUI/Options/OwnOptions.lua", ns)
  return ns
end

return {
  ["Sektionen mit eindeutigen Schlüsseln und vorhandenen Texten (de und en)"] = function()
    for _, loc in ipairs({ "deDE", "enUS" }) do
      local ns = load(loc)
      local seen = {}
      for _, s in ipairs(ns.OwnOptions.Sections()) do
        T.truthy(ns.L[s.title] ~= s.title, loc .. " Titel " .. s.title)
        for _, it in ipairs(s.items) do
          T.eq(seen[it.key], nil, "doppelt: " .. it.key)
          seen[it.key] = true
          T.truthy(ns.L[it.label] ~= it.label, loc .. " Text " .. it.label)
        end
      end
    end
  end,

  ["fontFace: Auswahl im Popover, Werte aus Fonts.Faces"] = function()
    local ns = load()
    local it = ns.OwnOptions.Find("fontFace")
    T.eq(it.kind, "select")
    T.eq(it.path[1], "window"); T.eq(it.path[2], "fontFace")
    T.eq(it.values()[1].value, "auto")
    T.eq(ns.DEFAULTS.window.fontFace, "auto")
    local keys = table.concat(ns.OwnOptions.PopoverGroups()[1].keys, ",")
    T.truthy(keys:find("font,fontFace", 1, true), keys)
  end,

  -- Punkt 7: Schriftwechsel baut Zahnrad-Menü und Optionsseite neu (Maße der neuen Schrift), erst
  -- wenn die Schrift geladen ist
  ["fontFace: Wechsel setzt Schriften und baut das Aussehen verzögert neu"] = function()
    local ns = load()
    local timers, applied, appearance = {}, 0, 0
    local oldT = _G.C_Timer
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    ns.W = { ApplyFonts = function() applied = applied + 1 end }
    ns.GuideWindow = { frame = {}, ApplyAppearance = function() appearance = appearance + 1 end,
      Refresh = function() end }
    local ok, err = pcall(function()
      ns.OwnOptions.Find("fontFace").onChange("friz")
      T.eq(applied, 1)
      T.eq(appearance, 0, "noch nicht: Schrift lädt erst")
      for _, fn in ipairs(timers) do fn() end
      T.eq(appearance, 1)
    end)
    _G.C_Timer = oldT
    if not ok then error(err, 0) end
  end,

  -- Nutzerwunsch „nur Schriften, die alles gut darstellen“: auch die gewählte fliegt raus, wenn sie
  -- untauglich ist (gezeichnet wird dann „Passend zum Aussehen“, der Knopf zeigt das)
  ["fontFace: Liste nur mit tauglichen Schriften, auch die gewählte"] = function()
    local ns = load()
    ns.db = { window = { fontFace = "lsm:MoK" } }
    local oldLS = _G.LibStub
    local m = {
      List = function() return { "Harry P", "MoK", "Expressway" } end,
      Fetch = function(_, _, name) return "Fonts/" .. name .. ".ttf" end,
    }
    _G.LibStub = function() return m end
    ns.W = { FontCovers = function(path) return path ~= "Fonts/Harry P.ttf" and path ~= "Fonts/MoK.ttf" end }
    local ok, err = pcall(function()
      local t = {}
      for _, e in ipairs(ns.OwnOptions.Find("fontFace").values()) do t[#t + 1] = e.value end
      T.eq(table.concat(t, ","), "auto,inter,friz,arialn,lsm:Expressway")
    end)
    _G.LibStub = oldLS
    if not ok then error(err, 0) end
  end,

  ["skin: zwei Werte, Reload-Bestätigung, zuerst unter Darstellung"] = function()
    local ns = load()
    local it = ns.OwnOptions.Find("skin")
    T.eq(it.confirm, "SKIN_RELOAD"); T.eq(#it.values, 2)
    T.eq(it.values[1], "modern"); T.eq(it.values[2], "blizzard")
    T.eq(it.display("blizzard"), "Blizzard")
    T.eq(ns.OwnOptions.PopoverGroups()[1].keys[1], "skin")
    T.eq(ns.DEFAULTS.window.skin, "modern")
  end,

  ["Get/Set über Pfad"] = function()
    local ns = load()
    local db = ns.ApplyDefaults({}, ns.DEFAULTS)
    T.eq(ns.OwnOptions.Get(db, { "window", "fontSize" }), "normal")
    ns.OwnOptions.Set(db, { "nav", "learnRadius" }, 200)
    T.eq(db.nav.learnRadius, 200)
  end,

  ["Bereiche haben min < max und gültige Standardwerte"] = function()
    local ns = load()
    local db = ns.ApplyDefaults({}, ns.DEFAULTS)
    for _, s in ipairs(ns.OwnOptions.Sections()) do
      for _, it in ipairs(s.items) do
        if it.kind == "range" then
          T.truthy(it.min < it.max, it.key)
          local v = ns.OwnOptions.Get(db, it.path)
          T.truthy(v >= it.min and v <= it.max, it.key .. " Standard im Bereich")
        elseif it.kind == "toggle" or it.kind == "cycle" then
          T.truthy(ns.OwnOptions.Get(db, it.path) ~= nil, it.key .. " hat Standardwert")
        end
      end
    end
  end,

  -- Nutzer: „wer den Pfeil abschalten will, möchte beide Pfeile deaktivieren (RestedXP und RestedUI)“
  ["Pfeil aus: RestedXPs Pfeil kommt nicht zurück"] = function()
    local ns = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    local calls = {}
    ns.navigationReady = true
    ns.Adapter = { SetRXPNavigationVisible = function(_, v) calls[#calls + 1] = v end }
    local it = ns.OwnOptions.Find("arrow")
    it.onChange(false)
    it.onChange(true)
    for _, v in ipairs(calls) do T.eq(v, false, "RestedXP-Navigation nie einblenden") end
  end,

  ["Schnellzugriff enthält eigene und RestedXP-Einträge"] = function()
    local ns = load()
    local own, rxp = 0, 0
    for _, q in ipairs(ns.OwnOptions.QuickItems()) do
      if q.source == "own" then own = own + 1 else rxp = rxp + 1; T.eq(#q.path, 2) end
    end
    T.truthy(own >= 5, "eigene"); T.truthy(rxp >= 5, "RestedXP")
  end,

  -- Teil 6: Zahnrad-Popover nutzt dasselbe Modell wie das Optionsfenster
  ["Popover-Gruppen: Darstellung, Navigation, Fenster – alle Schlüssel vorhanden"] = function()
    for _, loc in ipairs({ "deDE", "enUS" }) do
      local ns = load(loc)
      local groups = ns.OwnOptions.PopoverGroups()
      T.eq(#groups, 3)
      local keys = {}
      for _, g in ipairs(groups) do
        T.truthy(ns.L[g.title] ~= g.title, loc .. " Titel " .. g.title)
        for _, k in ipairs(g.keys) do
          T.truthy(ns.OwnOptions.Find(k), "Schlüssel " .. k)
          keys[#keys + 1] = k
        end
      end
      -- Spieltest: 23 Einträge waren zu viele (wie Zygor/RestedXP: am Zahnrad nur, was man unterwegs
      -- umstellt); alles andere unter „Alle Einstellungen“
      T.eq(table.concat(keys, ","), "skin,view,font,fontFace,scale,opacity,next,side,arrow,mapLine,lock")
    end
  end,

  ["Popover: was nicht im Zahnrad-Menü steht, bleibt im Optionsfenster"] = function()
    local ns = load("deDE")
    for _, k in ipairs({ "sideTop", "departure", "party", "portrait", "ticks", "mapPreview", "stepNumbers",
                         "questNames", "guideHint", "areas", "nextPins" }) do
      T.truthy(ns.OwnOptions.Find(k), "Optionsfenster: " .. k)
    end
  end,

  -- Nutzer-Meldung: Pfeil aus → „Areas on map“ ging mit aus. Pfeil, Weg und Gebiete sind getrennte Schalter;
  -- die Pfeilgröße hängt am Pfeil, die Routen-Regler an der Navigation (Pfeil oder Weg)
  ["Gebiete und Weg unabhängig vom Pfeil, Größe am Pfeil, Routen an der Navigation"] = function()
    for _, loc in ipairs({ "deDE", "enUS" }) do
      local ns = load(loc)
      local where, needs = {}, {}
      for _, s in ipairs(ns.OwnOptions.Sections()) do
        for _, it in ipairs(s.items) do where[it.key], needs[it.key] = s.key, it.needs end
      end
      T.eq(where.areas, "nav"); T.eq(needs.areas, nil, "Gebiete brauchen den Pfeil nicht")
      T.eq(where.arrow, "nav"); T.eq(needs.arrow, nil)
      T.eq(where.mapLine, "nav"); T.eq(needs.mapLine, nil, "Weg auf der Karte geht auch ohne Pfeil")
      T.eq(needs.arrowScale, "arrow")
      -- Nutzer: alles Skalierbare als Regler über den ganzen Bereich (0 % hieße unsichtbar und nicht mehr
      -- erreichbar: ab 10 %), Pfeilfarbe frei wählbar
      T.eq(where.arrowColor, "nav"); T.eq(needs.arrowColor, "arrow")
      local by = {}
      for _, s in ipairs(ns.OwnOptions.Sections()) do
        for _, it in ipairs(s.items) do by[it.key] = it end
      end
      for _, k in ipairs({ "scale", "arrowScale" }) do
        T.eq(by[k].kind, "range", k); T.eq(by[k].min, 0.1, k); T.eq(by[k].max, 2, k); T.eq(by[k].step, 0.05, k)
      end
      T.eq(by.opacity.kind, "range"); T.eq(by.opacity.max, 1)
      -- Spieltest: Regler auf 0 % sprang beim Loslassen auf 20 % (Fenster hebt alles darunter an)
      T.eq(by.opacity.min, 0.2, "Regler beginnt bei der Untergrenze des Fensters")
      -- Spieltest (englischer Client): Deckkraft stand als �0.40� neben �90 %� � alle Regler in Prozent
      for _, k in ipairs({ "scale", "arrowScale", "opacity" }) do
        T.eq(by[k].format and by[k].format(0.4), "40 %", k)
      end
      -- Regler skaliert an Ort und Stelle (Spieltest: Pfeil rutschte beim Skalieren nach oben)
      local inPlace = {}
      ns.GuideWindow = { ApplyScale = function(_, keep) inPlace.scale = keep end }
      ns.Arrow = { ApplyScale = function(_, keep) inPlace.arrowScale = keep end }
      by.scale.onChange(); by.arrowScale.onChange()
      T.eq(inPlace.scale, true, "Fenster"); T.eq(inPlace.arrowScale, true, "Pfeil")
      T.eq(by.arrowColor.kind, "color")
      T.eq(by.arrowColorReset.kind, "action"); T.eq(by.arrowColorReset.needs, "arrow")
      for _, k in ipairs({ "minSave", "learnRadius", "learnDetour" }) do
        T.eq(where[k], "nav", k); T.eq(needs[k], "route", k)
      end
    end
  end,

  -- Spieltest: „zu jeder Einstellung Tooltips beim Drüberfahren“
  ["jede eigene Einstellung hat einen Erklärtext (de und en)"] = function()
    for _, loc in ipairs({ "deDE", "enUS" }) do
      local ns = load(loc)
      for _, s in ipairs(ns.OwnOptions.Sections()) do
        for _, it in ipairs(s.items) do
          local key = it.label .. "_DESC"
          T.truthy(ns.L[key] and ns.L[key] ~= key and #ns.L[key] > 10, loc .. " Erklärung fehlt: " .. key)
        end
      end
    end
  end,

  ["Step: −/+ in Werte-Reihenfolge, bleibt am Rand stehen"] = function()
    local OO = load().OwnOptions
    T.eq(OO.Step({ 0.8, 0.9, 1, 1.1, 1.25 }, 1, 1), 1.1)
    T.eq(OO.Step({ 0.8, 0.9, 1, 1.1, 1.25 }, 1, -1), 0.9)
    T.eq(OO.Step({ 0.8, 0.9, 1, 1.1, 1.25 }, 1.25, 1), 1.25)
    T.eq(OO.Step({ 0.8, 0.9, 1, 1.1, 1.25 }, 0.8, -1), 0.8)
    -- absteigende Liste (Deckkraft): + heißt trotzdem „mehr“
    T.eq(OO.Step({ 1, 0.9, 0.8, 0.7 }, 0.8, 1), 0.9)
    -- unbekannter Wert → nächstliegender als Ausgang
    T.eq(OO.Step({ 0, 1, 2, 3 }, 1.4, 1), 2)
    T.eq(OO.Step({ 0, 1, 2, 3 }, nil, 1), 1)
  end,

  -- Nutzer-Kommentare (CurseForge): jede neue Anzeige mit eigenem Schalter, standardmäßig an
  ["Neue Schalter: Nebenbei oben, Schrittnummern, Questnamen, Guide-Auswahl am Titel"] = function()
    local ns = load("deDE")
    for key, path in pairs({ sideTop = "sideTop", stepNumbers = "stepNumbers", questNames = "questNames",
                             guideHint = "guideHint" }) do
      local it = ns.OwnOptions.Find(key)
      T.truthy(it, key); T.eq(it.kind, "toggle"); T.eq(it.path[1], "window"); T.eq(it.path[2], path)
      T.eq(ns.DEFAULTS.window[path], path ~= "sideTop", key .. " Standard (Nebenbei oben: aus, neuer Aufbau)")
    end
    T.eq(ns.DEFAULTS.window.sideOpen, false, "obere Nebenbei-Leiste zugeklappt")
  end,

  -- Nutzer-Kommentar (cralor): drei Ansichten statt Fokus-Schalter
  ["Ansicht: Normal, Kompakt, Fokus als Auswahl"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("view")
    T.truthy(it); T.eq(it.kind, "cycle"); T.eq(it.path[1], "window"); T.eq(it.path[2], "view")
    T.eq(table.concat(it.values, ","), "normal,compact,focus")
    T.eq(it.display("normal"), "Normal"); T.eq(it.display("compact"), "Kompakt"); T.eq(it.display("focus"), "Fokus")
    T.eq(ns.OwnOptions.Find("focus"), nil, "der alte Fokus-Schalter ist in der Ansicht aufgegangen")
  end,

  -- Nutzerwunsch (wie Zygor): Haken vor jeder Aufgabe, Klick hakt von Hand ab
  ["Schalter: Abhaken per Klick, standardmäßig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("ticks")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "window"); T.eq(it.path[2], "ticks")
    T.eq(ns.DEFAULTS.window.ticks, true)
    T.truthy(ns.L.TICKS); T.truthy(ns.L.TICKS_DESC); T.truthy(ns.L.TICK_TIP); T.truthy(ns.L.UNTICK_TIP)
  end,

  -- Nutzer-Kommentar (cralor): Fluguhr im Fenster, abschaltbar
  ["Schalter: Flugzeit im Fenster, standardmäßig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("flightBar")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "window"); T.eq(it.path[2], "flightBar")
    T.eq(ns.DEFAULTS.window.flightBar, true)
    T.truthy(ns.L.FLIGHT_BAR); T.truthy(ns.L.FLIGHT_BAR_DESC)
  end,

  -- Spec 2026-12-11: items clickable (tooltip, chat link, Auction House search), switchable
  ["Schalter: Gegenstaende anklickbar, standardmaessig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("itemClicks")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "window"); T.eq(it.path[2], "itemClicks")
    T.eq(ns.DEFAULTS.window.itemClicks, true)
    T.truthy(ns.L.ITEM_CLICKS ~= "ITEM_CLICKS"); T.truthy(ns.L.ITEM_CLICKS_DESC ~= "ITEM_CLICKS_DESC")
  end,

  ["Schalter: Einkaufsliste am Auktionshaus, standardmaessig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("shoppingList")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "window"); T.eq(it.path[2], "shoppingList")
    T.eq(ns.DEFAULTS.window.shoppingList, true)
    for _, k in ipairs({ "SHOPPING_LIST", "SHOPPING_LIST_DESC", "SHOP_TITLE", "SHOP_SEARCH" }) do
      T.truthy(ns.L[k] ~= k, k)
    end
  end,

  -- Nutzerwunsch: Laufwege herumlaufender NPCs; Hinweis für neue Charaktere – beide abschaltbar
  ["Schalter: Laufwege und Hinweis für neue Charaktere, standardmäßig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("patrols")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "nav"); T.eq(it.path[2], "patrols")
    T.eq(ns.DEFAULTS.nav.patrols, true)
    T.truthy(ns.L.NAV_PATROLS); T.truthy(ns.L.NAV_PATROLS_DESC)
    local ch = ns.OwnOptions.Find("charHint")
    T.truthy(ch); T.eq(ch.kind, "toggle"); T.eq(ch.path[1], "window"); T.eq(ch.path[2], "charHint")
    T.eq(ns.DEFAULTS.window.charHint, true)
    T.truthy(ns.L.CHAR_HINT); T.truthy(ns.L.CHAR_HINT_DESC)
  end,

  -- Nutzerwunsch: Namen im Guide-Text in Spielsprache, abschaltbar
  ["Schalter: Namen im Guide-Text in Spielsprache, standardmäßig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("gameNames")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "window"); T.eq(it.path[2], "gameNames")
    T.eq(ns.DEFAULTS.window.gameNames, true)
    T.truthy(ns.L.GAME_NAMES); T.truthy(ns.L.GAME_NAMES_DESC)
  end,

  -- Nutzer-Kommentar (cralor): Schalter für das NPC-Porträt
  ["Schalter: NPC-Porträt, standardmäßig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("portrait")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "window"); T.eq(it.path[2], "portrait")
    T.eq(ns.DEFAULTS.window.portrait, true)
    T.truthy(ns.L.SHOW_PORTRAIT); T.truthy(ns.L.SHOW_PORTRAIT_DESC)
  end,

  ["Schalter: Schritte unter „Danach“ auf der Karte, standardmäßig an"] = function()
    local ns = load("deDE")
    local it = ns.OwnOptions.Find("nextPins")
    T.truthy(it); T.eq(it.kind, "toggle"); T.eq(it.path[1], "nav"); T.eq(it.path[2], "nextPins")
    T.eq(ns.DEFAULTS.nav.nextPins, true)
    T.truthy(ns.L.NAV_NEXT_PINS); T.truthy(ns.L.NAV_NEXT_PINS_DESC)
  end,
}
