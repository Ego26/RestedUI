-- Kartenpunkte: Zielring über Questsymbolen (Spieltest: der Ring verdeckte das „?“ darunter, man konnte
-- die Quest nicht mehr anschauen) → liegt ein fremdes Symbol unter der Maus, gibt der Ring die Maus frei.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  T.loadAddonFile("RestedUI/UI/MapOverlay.lua", ns)
  return ns
end

-- Rahmen-Attrappe: sichtbar, Maus an, unter dem Mauszeiger (alles einstellbar)
local function frame(o)
  o = o or {}
  local f = { kids = o.kids or {}, over = o.over ~= false, mouse = o.mouse ~= false, shown = o.shown ~= false,
              w = o.w or 20, h = o.h or 20, mapKind = o.mapKind }
  function f:GetChildren() return unpack(self.kids) end
  function f:IsVisible() return self.shown end
  function f:IsMouseEnabled() return self.mouse end
  function f:IsMouseOver() return self.over end
  function f:GetWidth() return self.w end
  function f:GetHeight() return self.h end
  return f
end

-- Karte mit Attrappen starten (keine Weltkarte, keine Minimap → Punkte statt Linien) und mitschreiben,
-- welche Punkte auf Welt- und Minimap landen. Ein Questgebiet beim Spieler, das Pfeilziel daneben.
local function mapWithArea(setup)
  local ns = load()
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  local world, mini = {}, {}
  local Pins = {
    AddWorldMapIconWorld = function(_, _, f, inst, wx, wy) world[#world + 1] = { f = f, wx = wx, wy = wy } end,
    AddMinimapIconWorld = function(_, _, f, inst, wx, wy) mini[#mini + 1] = { f = f, wx = wx, wy = wy } end,
    RemoveAllWorldMapIcons = function() for k in pairs(world) do world[k] = nil end end,
    RemoveAllMinimapIcons = function() for k in pairs(mini) do mini[k] = nil end end,
  }
  local HBD = {
    GetPlayerWorldPosition = function() return 100, 100, 1 end,
    GetPlayerZone = function() return 1442 end,
    GetWorldCoordinatesFromZone = function(_, x, y) return x * 1000, y * 1000, 1 end,
  }
  local function stub()
    return setmetatable({}, { __index = function(_, k)
      if k == "CreateTexture" or k == "CreateFontString" then return function() return stub() end end
      return function() end
    end })
  end
  local old = { LibStub = _G.LibStub, CreateFrame = _G.CreateFrame, C_Timer = _G.C_Timer }
  _G.LibStub = function(name) return name == "HereBeDragons-2.0" and HBD or Pins end
  _G.CreateFrame = function() return stub() end
  _G.C_Timer = { After = function() end, NewTicker = function() end }
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  ns.QuestieData = { IsAvailable = function() return true end, IsAreaTask = function() return true end,
                     GetAreaPoints = function() return { { x = 0.1, y = 0.1 } } end }
  ns.Adapter = { GetActiveSteps = function() return { { index = 1, tasks = { { questId = 5, text = "Töte" } } } } end,
                 GetMapWaypoints = function() return {} end, GetPathLines = function() return {} end,
                 GetCurrentIndex = function() return 1 end,
                 -- ein Schritt unter „Danach“ mit Ort (40/40 → Welt 400/400)
                 GetUpcomingSteps = function() return { { index = 2, location = { mapID = 1442, x = 40, y = 40 } } } end }
  ns.ViewModel = { QuestColors = function() return {} end, AreaMaps = function() return { 1442 } end,
                   AreaColor = function() return "areaRed" end }
  ns.Navigator = { leg = 1, GetState = function()
    return { status = "ok", point = { wx = 150, wy = 150, instance = 1 } } end }
  setup(ns)
  local ok, err = pcall(function()
    ns.MapOverlay:Start()
    ns.MapOverlay:RefreshWorld()
    ns.MapOverlay:RefreshMini()
  end)
  for k, v in pairs(old) do _G[k] = v end
  T.truthy(ok, tostring(err))
  local function count(list, wx, wy)
    local n = 0
    for _, p in ipairs(list) do if p.wx == wx and p.wy == wy then n = n + 1 end end
    return n
  end
  return {
    worldArea = count(world, 100, 100), miniArea = count(mini, 100, 100),
    worldTarget = count(world, 150, 150), miniTarget = count(mini, 150, 150),
    worldNext = count(world, 400, 400), miniNext = count(mini, 400, 400),
    miniTotal = #mini,
  }
end

-- Weltkarte mit Rahmen-Attrappen zeichnen (Mitte = Weltpunkt / 10), zweimal (Wiederverwendung) und aufräumen
-- wie bei offener Karte → ok, err, placed (alle gesetzten Nadeln)
local function drawWorld(upcoming, point, tweak)
  local ns = load()
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  local placed = {}
  local function region()
    local r = { shown = true }
    for _, m in ipairs({ "SetTexture", "SetPoint", "ClearAllPoints", "SetSize", "SetTexCoord", "SetVertexColor",
                         "SetFont", "SetTextColor", "SetSnapToPixelGrid", "SetAllPoints", "SetDrawLayer",
                         "SetBlendMode", "SetRotation", "SetDrawEdge" }) do r[m] = function() end end
    function r:Show() self.shown = true end
    function r:Hide() self.shown = false end
    function r:SetShown(on) self.shown = on and true or false end
    function r:GetVertexColor() return 0, 0, 0, 0.75 end
    function r:SetText(t) self.text = t end
    function r:GetStringWidth() return #(self.text or "") * 6 end
    function r:GetStringHeight() return 10 end
    return r
  end
  local function frame()
    local f = { w = 0, h = 0, alpha = 1 }
    for _, m in ipairs({ "SetScript", "HookScript", "EnableMouse", "SetHitRectInsets", "Show", "Hide" }) do
      f[m] = function() end
    end
    function f:SetSize(w, h) self.w, self.h = w, h end
    function f:SetWidth(w) self.w = w end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetAlpha(a) self.alpha = a end
    function f:IsVisible() return true end
    function f:IsShown() return true end
    function f:GetEffectiveScale() return 1 end
    function f:GetCenter() return self.cx, self.cy end
    function f:CreateTexture() return region() end
    function f:CreateFontString() return region() end
    f.tex = nil
    return f
  end
  local Pins = {
    AddWorldMapIconWorld = function(_, _, f, inst, wx, wy) f.cx, f.cy = wx / 10, wy / 10; placed[#placed + 1] = f end,
    AddMinimapIconWorld = function() end, RemoveAllWorldMapIcons = function() end, RemoveAllMinimapIcons = function() end,
  }
  local HBD = { GetPlayerWorldPosition = function() return 100, 100, 1 end, GetPlayerZone = function() return 1442 end,
                GetWorldCoordinatesFromZone = function(_, x, y) return x * 1000, y * 1000, 1 end }
  local old = { LibStub = _G.LibStub, CreateFrame = _G.CreateFrame, C_Timer = _G.C_Timer }
  _G.LibStub = function(name) return name == "HereBeDragons-2.0" and HBD or Pins end
  _G.CreateFrame = frame
  _G.C_Timer = { After = function() end, NewTicker = function() end }
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  ns.db.nav.areas = false
  ns.Adapter = { GetActiveSteps = function() return {} end, GetMapWaypoints = function() return {} end,
                 GetPathLines = function() return {} end, GetCurrentIndex = function() return 85 end,
                 GetUpcomingSteps = function() return upcoming end }
  ns.ViewModel = { QuestColors = function() return {} end, AreaMaps = function() return {} end,
                   TargetInfo = function() return nil, {} end }
  ns.Navigator = { leg = 1, GetState = function()
    return { status = "ok", point = point } end }
  if tweak then tweak(ns) end
  local ok, err = pcall(function()
    ns.MapOverlay:Start()
    ns.MapOverlay:RefreshWorld()
    ns.MapOverlay.DeclutterWorld()
    -- Spieltest: nach einer Pille brach das nächste Neuzeichnen ab (Punkt wiederverwendet) → Karte leer
    ns.MapOverlay.worldDirty = true
    ns.MapOverlay:RefreshWorld()
    ns.MapOverlay.DeclutterWorld()
  end)
  -- auch leere Werte zurücksetzen (pairs überspringt nil: die Attrappe blieb sonst für andere Tests stehen)
  _G.LibStub, _G.CreateFrame, _G.C_Timer = old.LibStub, old.CreateFrame, old.C_Timer
  return ok, err, placed
end

-- gesetzte Nadeln an einer Stelle (Weltpunkt) mit Größe zählen
local function pinsAt(placed, wx, wy, size)
  local n = 0
  for _, f in ipairs(placed) do
    if f.cx == wx / 10 and f.cy == wy / 10 and (not size or f.w == size) then n = n + 1 end
  end
  return n
end
local function pinsSized(placed, size)
  local n = 0
  for _, f in ipairs(placed) do if f.w == size then n = n + 1 end end
  return n
end

return {
  -- Weltkarte Stück für Stück (Absicherung beim Aufteilen von RefreshWorld): ohne Linien-API Punkte statt Linien
  ["Welt: RestedXP-Pfadlinie wird ohne Linien-API zu Punkten"] = function()
    local ok, err, placed = drawWorld({}, nil, function(ns)
      ns.Adapter.GetPathLines = function()
        return { { zone = 1442, points = { { x = 0.1, y = 0.1 }, { x = 0.3, y = 0.1 } } } }
      end
    end)
    T.truthy(ok, tostring(err))
    T.truthy(pinsSized(placed, 8) > 0, "goldene Punkte entlang der Pfadlinie")
  end,

  ["Welt: Route mit Flug – Ringe an Abflug und Landung, Endziel grün markiert"] = function()
    local route = { mode = "fly", legs = {
      { kind = "walk", to = { wx = 200, wy = 100, instance = 1 } },
      { kind = "fly", from = { wx = 200, wy = 100, instance = 1 }, to = { wx = 800, wy = 100, instance = 1 } } } }
    -- der Pfeil zeigt erst auf den Flugmeister (Zwischenpunkt), das Endziel bekommt einen eigenen Ring
    local ok, err, placed = drawWorld({}, { wx = 200, wy = 100, instance = 1 }, function(ns)
      ns.Navigator.GetState = function()
        return { status = "ok", point = { wx = 200, wy = 100, instance = 1 }, route = route }
      end
    end)
    T.truthy(ok, tostring(err))
    T.truthy(pinsAt(placed, 200, 100, 12) > 0, "Ring am Flugmeister")
    T.truthy(pinsAt(placed, 800, 100, 12) > 0, "Ring an der Landung")
    T.truthy(pinsAt(placed, 800, 100, 17) > 0, "Endziel-Ring")
  end,

  ["Welt: Laufweg eines NPCs als goldene Punkte"] = function()
    local ok, err, placed = drawWorld({}, nil, function(ns)
      ns.Patrol = { All = function() return { {} } end, Signature = function() return "1" end,
                    Segments = function() return { { inst = 1, ax = 100, ay = 500, bx = 300, by = 500 } } end }
    end)
    T.truthy(ok, tostring(err))
    T.truthy(pinsSized(placed, 6) > 0, "Punkte des Laufwegs")
  end,

  ["Welt: Kette – Ringe an jedem Glied, der letzte größer, Punkte dazwischen"] = function()
    local ok, err, placed = drawWorld({}, { wx = 200, wy = 300, instance = 1 }, function(ns)
      ns.Navigator.GetState = function()
        return { status = "ok", point = { wx = 200, wy = 300, instance = 1 },
                 chain = { { wx = 300, wy = 300, instance = 1 }, { wx = 400, wy = 300, instance = 1 } } }
      end
    end)
    T.truthy(ok, tostring(err))
    T.truthy(pinsAt(placed, 300, 300, 11) > 0, "Ring am ersten Glied")
    T.truthy(pinsAt(placed, 400, 300, 15) > 0, "größerer Ring am Ende")
    T.truthy(pinsSized(placed, 9) > 0, "Punkte zwischen den Gliedern")
  end,

  -- Nutzer-Meldung: „I do not want the RestedUI arrow enabled, however I like 'Areas on map' … it seems to
  -- turn the area highlights off when disabling RestedUI arrow.“ → Gebiete unabhängig vom Pfeil
  ["Pfeil und Weg aus: Questgebiete bleiben auf Welt- und Minimap, Zielring nicht"] = function()
    local r = mapWithArea(function(ns) ns.db.nav.arrow = false; ns.db.nav.mapLine = false end)
    T.eq(r.worldArea, 1, "Gebiet auf der Weltkarte")
    T.eq(r.miniArea, 1, "Gebiet auf der Minimap")
    T.eq(r.worldTarget, 0, "ohne Pfeil und Weg kein Zielring")
    T.eq(r.miniTarget, 0)
  end,

  ["Pfeil aus, Weg an: Weg mit Zielring und Gebiete"] = function()
    local r = mapWithArea(function(ns) ns.db.nav.arrow = false end)
    T.eq(r.worldArea, 1); T.eq(r.miniArea, 1)
    T.eq(r.worldTarget, 1); T.eq(r.miniTarget, 1)
  end,

  ["Pfeil an: Gebiete und Zielring"] = function()
    local r = mapWithArea(function() end)
    T.eq(r.worldArea, 1); T.eq(r.miniArea, 1)
    T.eq(r.worldTarget, 1); T.eq(r.miniTarget, 1)
  end,

  ["alles ausgeblendet (Minimap-Knopf): auch keine Gebiete"] = function()
    local r = mapWithArea(function(ns) ns.db.window.shown = false end)
    T.eq(r.worldArea, 0); T.eq(r.miniArea, 0)
    T.eq(r.worldNext, 0, "auch keine nächsten Schritte")
  end,

  -- Spieltest: die Schritte unter „Danach“ fehlten auf der Weltkarte
  ["nächste Schritte als Punkte auf der Weltkarte, nicht auf der Minimap, abschaltbar"] = function()
    local r = mapWithArea(function() end)
    T.eq(r.worldNext, 1, "Schritt unter „Danach“ auf der Weltkarte")
    T.eq(r.miniNext, 0, "Minimap bleibt frei")
    T.eq(mapWithArea(function(ns) ns.db.nav.nextPins = false end).worldNext, 0, "Schalter aus")
  end,

  -- Spieltest mit OpenMap: im Kampf macht es Blizzards Kartenfläche durchsichtig (eigene Ansicht darüber,
  -- nur HereBeDragons-Punkte werden mitgenommen) → Linien/Flecken dann als Kartenpunkte zeichnen
  ["Schrittnummer: ganze Pixel, passt in die Scheibe, mehr Stellen kleiner"] = function()
    local MO = load().MapOverlay
    T.eq(MO.BadgeFontPx("7", 17), 11)
    T.eq(MO.BadgeFontPx("80", 17), 10)
    T.eq(MO.BadgeFontPx("123", 17), 8)
    T.eq(MO.BadgeFontPx("80", 16), 9)
    T.eq(MO.BadgeFontPx("123", 12), 8, "nie unter 8 (Spieltest: kaum lesbar)")
    T.eq(MO.BadgeFontPx("80", nil), 10, "ohne Skala: 17")
  end,
  -- Nutzer: jeder Schritt behält seinen eigenen Punkt (ein zusammengelegter öffnet nur einen Schritt)
  ["UpcomingPins: Schritte am selben Ort bekommen je einen eigenen Punkt"] = function()
    local MO = load().MapOverlay
    local steps = { { index = 80, location = { mapID = 1, x = 66, y = 7 } },
                    { index = 81, location = { mapID = 1, x = 66, y = 7 } } }
    local pins = MO.UpcomingPins(steps, function(_, x, y) return x * 1000, y * 1000, 1 end, true, true)
    T.eq(#pins, 2); T.eq(pins[1].label, "80"); T.eq(pins[2].label, "81")
    T.eq(MO.UpcomingPins(steps, function(_, x, y) return x * 1000, y * 1000, 1 end, true, false)[1].label, nil,
      "Nummern aus")
  end,
  -- Nutzer (2026-12-07, wie RestedXP): Punkte, die sich auf dem Bildschirm berühren (auch über Nachbarn), werden
  -- EIN Punkt; er steht am Linienziel, sonst am wichtigsten/frühesten Schritt; die anderen sind ausgeblendet.
  -- Layout → hidden, groups { [rep] = Mitglieder nach Nummer }
  ["Layout: berührende Punkte werden ein Punkt am Linienziel, Ringe weichen"] = function()
    local MO = load().MapOverlay
    local hidden, groups = MO.Layout({
      { x = 0, y = 0, h = 20, prio = 0, num = 86 },
      { x = 0, y = 0, h = 20, prio = 2, num = 89 },
      { x = 15, y = 0, h = 20, prio = 2, num = 87 },
      { x = 35, y = 0, h = 20, prio = 2, num = 88 },   -- berührt nur die 87 → gehört trotzdem dazu
      { x = 100, y = 0, h = 20, prio = 2, num = 90 },
      { x = 110, y = 0, h = 12, prio = 3, ring = true },
      { x = 200, y = 0, h = 12, prio = 3, ring = true } })
    T.eq(hidden[1], nil, "Linienziel bleibt sichtbar")
    T.eq(hidden[2], true); T.eq(hidden[3], true); T.eq(hidden[4], true)
    T.eq(table.concat(groups[1], ","), "1,3,4,2", "Liste nach Schrittnummer 86 87 88 89")
    T.eq(hidden[5], nil); T.eq(#groups[5], 1, "allein")
    T.eq(hidden[6], true, "Ring auf einem Punkt weicht"); T.eq(hidden[7], nil)
  end,
  ["Layout: ohne Linienziel steht der Punkt am aktuellen, sonst am frühesten Schritt"] = function()
    local MO = load().MapOverlay
    local hidden, groups = MO.Layout({ { x = 0, y = 0, h = 20, prio = 2, num = 87 },
                                          { x = 5, y = 0, h = 20, prio = 1, num = 90 } })
    T.eq(hidden[1], true); T.eq(#groups[2], 2, "Wegpunkt des aktuellen Schritts (prio 1)")
    hidden, groups = MO.Layout({ { x = 0, y = 0, h = 20, prio = 2, num = 89 },
                                    { x = 5, y = 0, h = 20, prio = 2, num = 87 } })
    T.eq(hidden[1], true); T.eq(table.concat(groups[2], ","), "2,1")
    hidden = MO.Layout({ { x = 0, y = 0, h = 20, prio = 2, num = 80 }, { x = 23, y = 0, h = 20, prio = 2, num = 81 } })
    T.eq(hidden[1], nil); T.eq(hidden[2], nil, "3 Pixel Abstand: zwei Punkte")
  end,
  -- Spieltest Tanaris: herausgezoomt rückte die 45 unter den eigenen Pfeil, hineingezoomt stand sie an ihrem Ort –
  -- die Punkte wanderten beim Zoomen. Wie RestedXP und Zygor: Punkte bleiben immer am Ort, der Pfeil liegt obenauf
  ["Weltkarte: eigener Pfeil auf einem Punkt → Punkt bleibt an seinem Ort"] = function()
    local ok, err, placed = drawWorld({ { index = 45, location = { mapID = 1442, x = 40, y = 40 } } },
      { wx = 400, wy = 400, instance = 1 },
      function(ns) ns.MapOverlay.PlayerSpot = function() return { x = 40, y = 40 } end end)
    T.truthy(ok, tostring(err))
    local dot
    for _, f in ipairs(placed) do if rawget(f, "badgeNums") then dot = f end end
    T.truthy(dot, "Punkt 45 gezeichnet")
    T.eq(rawget(dot, "shiftX") or 0, 0); T.eq(rawget(dot, "shiftY") or 0, 0, "nicht unter den Pfeil gerückt")
  end,
  -- Spieltest: „86+“ sah in der Scheibe nicht gut aus → Nummer allein, dahinter schaut eine zweite Scheibe
  -- oben rechts hervor (Stapel), um ganze Pixel versetzt
  ["DotGeometry: Stapel-Scheibe um ganze Pixel versetzt"] = function()
    local MO = load().MapOverlay
    local g = MO.DotGeometry(100.3, 50, 20, 1.1, 11, 8)
    T.near(g.stack * 1.1, 4, 1e-9, "22 Pixel Scheibe → 4 Pixel Versatz")
    T.near(MO.DotGeometry(0, 0, 10, 1, 0, 0).stack, 2, 1e-9, "mindestens 2 Pixel")
  end,
  -- Spieltest: „2 Schritte hier“ zeigte Schritt 40 zweimal (Ziel und Wegpunkt desselben Schritts an einer
  -- Stelle) → je Schritt ein Eintrag; bleibt nur einer, ist es kein zusammengelegter Punkt
  ["DistinctSteps: derselbe Schritt nur einmal"] = function()
    local MO = load().MapOverlay
    local a, b, c, d = { tip = { step = 40 } }, { tip = { step = 40 } }, { tip = { step = 42 } }, { tip = {} }
    local out = MO.DistinctSteps({ a, b, c })
    T.eq(#out, 2); T.eq(out[1], a); T.eq(out[2], c)
    T.eq(#MO.DistinctSteps({ a, b }), 1)
    T.eq(#MO.DistinctSteps({ a, d, { tip = {} } }), 3, "ohne Schrittnummer: nicht zusammenfassen")
  end,
  -- Klick auf einen zusammengelegten Punkt: Auswahlliste, ein Eintrag öffnet genau seinen Schritt
  ["Klick auf zusammengelegten Punkt: Auswahlliste, Eintrag öffnet seinen Schritt"] = function()
    local ns = load()
    T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
    T.loadAddonFile("RestedUI/UI/ViewModel.lua", ns)
    local focused, choices
    ns.GuideWindow = { FocusStep = function(_, step) focused = step end }
    ns.ContextMenu = { OpenChoices = function(_, items) choices = items end }
    local function member(step, task, more)
      return { tip = { step = step, fn = function()
        return { kind = "waypoint", step = step, data = { title = "Kravel",
                 tasks = { { text = task, kind = "talk" }, more and { text = more, kind = "turnin" } or nil } } }
      end } }
    end
    local old = _G.WorldMapFrame
    _G.WorldMapFrame = nil
    local r = ns.MapOverlay.OnGroupClick({ member(86, "Sprich mit Kravel"), member(89, "Sprich mit Kravel", "Gib ab: Teile") },
      "world", "LeftButton")
    T.eq(r, "menu"); T.eq(#choices, 2)
    -- Spieltest: beide Einträge hießen „Sprich mit Kravel Kohlebart“ → die erste Aufgabe, die kein Gespräch ist
    T.eq(choices[1].text, "86  Sprich mit Kravel"); T.eq(choices[2].text, "89  Gib ab: Teile")
    choices[2].fn()
    _G.WorldMapFrame = old
    T.eq(focused, 89)
    T.eq(ns.MapOverlay.OnGroupClick({ member(86, "x") }, "world", "RightButton"), nil)
  end,
  -- Spieltest: der eigene Pfeil schob 86/89 auf die falsche Seite → Pfeil liegt obenauf, die Linie beginnt
  -- erst hinter ihm (wie Zygor), nichts weicht aus
  ["LiveShorten: Linie beginnt PLAYER_GAP Bildschirmpunkte hinter dem Spieler"] = function()
    local MO = load().MapOverlay
    local x1, y1, x2, y2 = MO.LiveShorten(0, 0, 100, 0, 5, 2)
    T.eq(x1, MO.PLAYER_GAP / 2, "Abstand in Kartenpunkten = Bildschirmpunkte / Kartenskala")
    T.eq(y1, 0); T.eq(x2, 95); T.eq(y2, 0)
    T.eq(MO.LiveShorten(0, 0, 3, 0, 0, 1), nil, "steht man am Ziel, keine Linie")
  end,
  -- wie RestedXP: spätere Schritte blasser, der nächste fast voll
  ["FadeAlpha: je später der Schritt, desto blasser, nie unter 0.55"] = function()
    local MO = load().MapOverlay
    T.eq(MO.FadeAlpha(1), 0.9); T.eq(MO.FadeAlpha(2), 0.8); T.eq(MO.FadeAlpha(4), 0.6)
    T.eq(MO.FadeAlpha(5), 0.55); T.eq(MO.FadeAlpha(9), 0.55)
  end,
  ["BadgeAt: Ziel sitzt auf einem nummerierten Punkt → kein zweiter Ring darüber"] = function()
    local MO = load().MapOverlay
    local badges = { { wx = 100, wy = 200, instance = 1, step = 80 } }
    T.eq(MO.BadgeAt(badges, { wx = 100.5, wy = 200, instance = 1 }).step, 80)
    T.eq(MO.BadgeAt(badges, { wx = 110, wy = 200, instance = 1 }), nil, "daneben")
    T.eq(MO.BadgeAt(badges, { wx = 100, wy = 200, instance = 2 }), nil, "anderer Kontinent")
    T.eq(MO.BadgeAt(badges, nil), nil)
  end,
  -- Spieltest: herausgezoomt verschwand die 89 (Ziel der Linie) unter der 86 → ein Punkt am Linienziel mit Liste.
  -- Spieltest Gadgetzan: er trug die 49 am Ort der 51, hineingezoomt „wanderte“ die 49 → er trägt die 51
  ["herausgezoomt: berührende Punkte werden ein Punkt (Stapel) am Linienziel mit Liste"] = function()
    local ok, err, placed = drawWorld({ { index = 86, location = { mapID = 1442, x = 40, y = 40 } },
                                        { index = 89, location = { mapID = 1442, x = 40.5, y = 40 } } },
                                      { wx = 405, wy = 400, instance = 1 })
    T.truthy(ok, tostring(err))
    local by = {}
    for _, f in ipairs(placed) do if rawget(f, "badgeNums") then by[f.badgeNums[1]] = f end end
    T.eq(by[89].alpha, 1, "Punkt am Linienziel"); T.eq(by[86].alpha, 0, "86 steckt im Punkt der 89")
    T.eq(rawget(by[89], "shiftX") or 0, 0, "bleibt an seinem Ort")
    T.eq(by[89].badgeLabel, "89", "Nummer des Schritts an diesem Ort (wie RestedXP), nicht die kleinste"); T.eq(rawget(by[89], "stacked"), true, "als Stapel")
    T.eq(by[89].stackRim.shown, true)
    T.eq(#by[89].group, 2); T.eq(by[89].group[1], by[86], "Liste nach Nummer")
  end,
  -- Spieltest: Linie zu 86 (Kravel), dort lag auch die 89 – das Linienziel war ein Ring ohne Nummer
  ["Linienziel mit Schrittnummer ist selbst ein nummerierter Punkt, Nachbarn stecken darin"] = function()
    local ok, err, placed = drawWorld({ { index = 89, location = { mapID = 1442, x = 40, y = 40 } } },
                                      { wx = 400, wy = 400, instance = 1, stepIndex = 86 })
    T.truthy(ok, tostring(err))
    local by = {}
    for _, f in ipairs(placed) do if rawget(f, "badgeNums") then by[f.badgeNums[1]] = f end end
    T.truthy(by[86], "Ziel hat einen Punkt mit Nummer")
    T.eq(by[86].alpha, 1); T.eq(by[89].alpha, 0); T.eq(by[86].badgeLabel, "86"); T.eq(rawget(by[86], "stacked"), true)
  end,
  -- Spieltest (Finsteres Riff): herausgezoomt lag ein kleiner Wegpunkt von 63 am Ziel 64 → Stapel ohne Zahl,
  -- weil die kleinen Punkte keine tragen. Die Nummer kommt vom ersten Punkt, der eine zeigt.
  ["Stapel aus Ziel und kleinem Wegpunkt behält die Nummer des Ziels"] = function()
    local ok, err, placed = drawWorld({}, { wx = 400, wy = 400, instance = 1, stepIndex = 64 }, function(ns)
      ns.Adapter.GetMapWaypoints = function()
        return { { stepIndex = 63, active = true, wx = 900, wy = 900, instance = 1, loop = true },
                 { stepIndex = 63, active = true, wx = 405, wy = 400, instance = 1, loop = true } }
      end
    end)
    T.truthy(ok, tostring(err))
    local target, small
    for _, f in ipairs(placed) do
      if rawget(f, "src") == "target" then target = f elseif rawget(f, "src") == "wp-small" then small = f end
    end
    T.truthy(target and small, "Ziel und kleiner Punkt gezeichnet")
    T.eq(small.alpha, 0, "kleiner Punkt steckt im Ziel")
    T.eq(rawget(target, "stacked"), true, "als Stapel")
    T.eq(target.badgeLabel, "64", "Nummer bleibt sichtbar")
  end,
  -- Spieltest: zurück zu Schritt 86 blättern, um die Punkte zu prüfen → die Karte folgt der Vorschau
  ["Vorschau: Karte zeigt den angezeigten Schritt und die danach"] = function()
    local ok, err, placed = drawWorld({}, { wx = 800, wy = 800, instance = 1 }, function(ns)
      ns.GuideWindow = { previewIndex = 86 }
      ns.Adapter.GetStepsFrom = function(_, from, n)
        T.eq(from, 85); T.eq(n, ns.db.window.nextCount + 1)
        return { { index = 86, location = { mapID = 1442, x = 40, y = 40 } } }
      end
    end)
    T.truthy(ok, tostring(err))
    local by = {}
    for _, f in ipairs(placed) do if rawget(f, "badgeNums") then by[f.badgeNums[1]] = f end end
    T.truthy(by[86], "Punkt des angezeigten Schritts")
  end,
  ["einzelne „Danach“-Punkte: eigene Nummer, spätere blasser"] = function()
    local ok, err, placed = drawWorld({ { index = 89, location = { mapID = 1442, x = 40, y = 40 } },
                                        { index = 90, location = { mapID = 1442, x = 70, y = 40 } } },
                                      { wx = 800, wy = 800, instance = 1 })
    T.truthy(ok, tostring(err))
    local by = {}
    for _, f in ipairs(placed) do if rawget(f, "badgeNums") then by[f.badgeNums[1]] = f end end
    T.eq(by[89].alpha, 0.9); T.eq(by[90].alpha, 0.8); T.eq(by[89].badgeLabel, "89"); T.eq(rawget(by[89], "group"), nil)
    T.eq(rawget(by[89], "stacked"), nil)
  end,
  -- Spieltest: Zahlen nicht immer mittig – Zahl und Scheibe wurden getrennt gerundet. Jetzt der ganze Punkt
  -- gemeinsam: Scheibe in ganzen Pixeln mit Kante auf dem Raster, Zahl in ihrer Mitte (≤ ½ Pixel daneben)
  -- Punkt auf dem anderen Kontinent über die Azeroth-Karte: Lage im Rechteck des Kontinents (darf außerhalb liegen)
  ["RectPoint: Azeroth-Koordinaten → Kontinentkarte"] = function()
    local MO = load().MapOverlay
    local x, y = MO.RectPoint(0.3, 0.5, 0.1, 0.35, 0.2, 0.8)
    T.near(x, 0.8, 1e-9); T.near(y, 0.5, 1e-9)
    x = MO.RectPoint(0.85, 0.5, 0.1, 0.35, 0.2, 0.8)
    T.near(x, 3, 1e-9, "Östliche Königreiche rechts außerhalb der Kalimdor-Karte")
    T.eq(MO.RectPoint(0.5, 0.5, 0.3, 0.3, 0.2, 0.8), nil, "leeres Rechteck")
  end,
  ["DotGeometry: Scheibe und Zahl gemeinsam auf ganzen Pixeln, Zahl mittig"] = function()
    local MO = load().MapOverlay
    local g = MO.DotGeometry(100.3, 50, 20, 1.1, 11, 8)
    T.near(g.size, 20, 1e-9, "22 Pixel")
    T.near((100.3 + g.ox - 10) * 1.1, 99, 1e-9, "linke Kante auf ganzem Pixel")
    T.near((50 + g.oy - 10) * 1.1, 44, 1e-9, "untere Kante auf ganzem Pixel")
    T.near(g.inner, 18 / 1.1, 1e-9, "Rand 2 ganze Pixel je Seite")
    local textLeft = (100.3 + g.ox + g.tox) * 1.1 - 11 * 1.1 / 2
    T.near(textLeft, math.floor(textLeft + 0.5), 1e-9, "Zahl beginnt auf ganzem Pixel")
    T.truthy(math.abs(g.tox * 1.1) <= 0.5 + 1e-9, "höchstens ½ Pixel neben der Mitte")
  end,
  ["Punkte-Ersatz der Linie: Weg ab dem Spieler fehlt im Kampf (Position unbekannt)"] = function()
    local ns = load()
    T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
    local MO = ns.MapOverlay
    local live = { ax = 0, ay = 0, bx = 100, by = 0, inst = 0, instB = 0, live = true }
    local fixed = { ax = 100, ay = 0, bx = 200, by = 0, inst = 0, instB = 0 }
    T.eq(#MO.FallbackDots(live, { wx = 0, wy = 0, instance = 0, stale = true }), 0,
      "Spieltest: Punkte lagen über dem Spieler, weil sie an der Stelle vor dem Kampf begannen")
    T.eq(#MO.FallbackDots(fixed, { wx = 0, wy = 0, instance = 0, stale = true }), 4, "feste Abschnitte bleiben")
    local dots = MO.FallbackDots(live, { wx = 40, wy = 0, instance = 0 })
    T.eq(#dots, 2, "lesbare Position: ab dem Spieler")
    T.truthy(dots[1].x > 40, "erster Punkt hinter dem Spieler")
  end,

  ["Wegpunkte: Rundgang trägt seine Nummer nur einmal"] = function()
    local MO = load().MapOverlay
    local wps = {
      { stepIndex = 40, active = true, loop = true }, { stepIndex = 40, active = true, loop = true },
      { stepIndex = 40, active = true, loop = true },
      { stepIndex = 41, active = true, loop = true }, { stepIndex = 41, active = true, loop = true }, { active = true },
    }
    -- Spieltest: Runde mit vielen Wegpunkten (Schritt 40) → zweimal „40“; das Linienziel trägt die Nummer schon
    local n = MO.NumberedWaypoints(wps, 40)
    T.eq(n[1], nil); T.eq(n[2], nil); T.eq(n[3], nil)
    T.eq(n[4], true, "erster Wegpunkt eines anderen Schritts"); T.eq(n[5], nil)
    T.eq(n[6], nil, "ohne Schritt keine Nummer")
    local m = MO.NumberedWaypoints(wps, nil)
    T.eq(m[1], true); T.eq(m[2], nil)
  end,

  -- Nutzer (TouchyCat): „kann an X Orten erscheinen, sie sind auf deiner Karte markiert“ – wie RestedXP trägt jeder
  -- Fundort die Schrittnummer, auch neben dem Linienziel desselben Schritts
  ["Wegpunkte: jeder Fundort eines Schritts trägt die Nummer, außer im Rundgang"] = function()
    local MO = load().MapOverlay
    local wps = {
      { stepIndex = 40, active = true }, { stepIndex = 40, active = true, isTarget = true },
      { stepIndex = 40, active = true },
      { stepIndex = 41, active = true }, { stepIndex = 41, active = false }, { active = true },
    }
    local n = MO.NumberedWaypoints(wps, 40)
    T.eq(n[1], true); T.eq(n[2], nil, "das Linienziel zeichnet sich selbst"); T.eq(n[3], true)
    T.eq(n[4], true); T.eq(n[5], nil, "nicht aktiv")
    T.eq(n[6], nil, "ohne Schritt keine Nummer")
  end,

  -- Spieltest: auf der Minimap lagen Gebietsflecken über dem Spielerpfeil (den zeichnet die Minimap selbst,
  -- Addon-Punkte liegen immer darüber) → Punkte, die den Pfeil in der Mitte berühren, fast durchsichtig
  ["Minimap: Punkte über dem Spielerpfeil werden durchsichtig"] = function()
    local MO = load().MapOverlay
    local function pin(x, y, size)
      local f = { x = x, y = y, size = size, alpha = 1, shown = true }
      function f:GetCenter() return self.x, self.y end
      function f:GetWidth() return self.size end
      function f:GetEffectiveScale() return 1 end
      function f:IsShown() return self.shown end
      function f:SetAlpha(a) self.alpha = a end
      return f
    end
    local mm = { GetCenter = function() return 100, 100 end, GetEffectiveScale = function() return 1 end }
    local over, edge, away, hidden = pin(105, 100, 22), pin(100, 118, 22), pin(100, 120, 22), pin(100, 100, 22)
    hidden.shown = false
    MO.FadePlayerSpot({ over, edge, away, hidden }, mm)
    T.truthy(over.alpha < 0.3, "Fleck auf dem Pfeil fast durchsichtig")
    T.truthy(edge.alpha < 0.3, "berührt den Pfeil noch (11 + 8 > 18)")
    T.eq(away.alpha, 1, "daneben unverändert")
    T.eq(hidden.alpha, 1, "versteckte Punkte bleiben unberührt")
    -- Spieler läuft weg: Fleck wieder voll sichtbar
    over.x = 140
    MO.FadePlayerSpot({ over }, mm)
    T.eq(over.alpha, 1)
    -- andere Skala (Minimap-Pins skaliert): in Bildschirmpunkten rechnen
    local small = pin(210, 200, 22)
    function small:GetEffectiveScale() return 0.5 end
    MO.FadePlayerSpot({ small }, mm)
    T.truthy(small.alpha < 0.3, "auf dem Bildschirm 105/100 (halbe Skala) → liegt auf dem Pfeil")
    T.truthy(MO.FadePlayerSpot({}, nil) == nil, "ohne Minimap nichts tun")
  end,

  -- Im Kampf ist die Position geheim: Minimap-Linien (hier ohne Linienfläche als Punkte) verrutschten mit
  -- dem Spieler, weil sie an der letzten lesbaren Stelle hingen → im Kampf weg, Gebiet und Zielring bleiben
  ["Minimap im Kampf: keine Weg-Punkte, Gebiet und Ziel bleiben"] = function()
    local function withRoute(ns)
      ns.Navigator.GetState = function()
        return { status = "ok", point = { wx = 150, wy = 150, instance = 1 },
                 route = { mode = "walk", legs = { { kind = "walk", to = { wx = 150, wy = 150, instance = 1 } } } } }
      end
    end
    local live = mapWithArea(withRoute)
    T.truthy(live.miniTotal > live.miniArea + live.miniTarget, "außerhalb des Kampfs: Weg-Punkte da")
    local r = mapWithArea(function(ns)
      withRoute(ns)
      local orig = ns.Geo.PlayerPoint
      ns.Geo.PlayerPoint = function(h)
        local p = orig(h)
        if p then p.stale = true end
        return p
      end
    end)
    T.eq(r.miniArea, 1, "Gebiet bleibt")
    T.eq(r.miniTarget, 1, "Zielring bleibt")
    T.eq(r.miniTotal, r.miniArea + r.miniTarget, "keine Weg-Punkte im Kampf")
  end,

  -- Ohne OpenMap (normale Spielkarte): im Kampf hing die Linie ab dir an der Stelle vor dem Kampf fest
  ["Linie ab dem Spieler: im Kampf (Position geheim) kein Anfang"] = function()
    local MO = load().MapOverlay
    T.eq(MO.LiveStart({ wx = 5, wy = 6, instance = 0, stale = true }), nil)
    local p = MO.LiveStart({ wx = 5, wy = 6, instance = 0 })
    T.eq(p.wx, 5, "lesbare Position: Anfang beim Spieler")
    T.eq(MO.LiveStart(nil), nil)
  end,

  ["durchsichtige Kartenfläche erkennen"] = function()
    local ns = load()
    local function canvas(a) return { GetEffectiveAlpha = function() return a end } end
    T.eq(ns.MapOverlay.CanvasHidden(canvas(0)), true)
    T.eq(ns.MapOverlay.CanvasHidden(canvas(0.01)), true)
    T.eq(ns.MapOverlay.CanvasHidden(canvas(1)), false)
    T.eq(ns.MapOverlay.CanvasHidden(canvas(0.5)), false, "Blizzards Ausblenden beim Laufen ist kein Verstecken")
    T.eq(ns.MapOverlay.CanvasHidden(nil), false)
    T.eq(ns.MapOverlay.CanvasHidden({}), false)
  end,

  ["Wegkette: Linie ab dem Ziel des Schritts, nicht ab dem Zwischenpunkt des Pfeils"] = function()
    local MO = load().MapOverlay
    local fm, goal = { wx = 1, wy = 1, instance = 0 }, { wx = 9, wy = 9, instance = 0 }
    T.eq(MO.ChainStart({ point = fm, goal = goal, chain = {} }), goal)
    T.eq(MO.ChainStart({ point = goal, chain = {} }), goal, "ohne Angabe: Punkt des Pfeils (ein Abschnitt)")
    T.eq(MO.ChainStart(nil), nil)
  end,

  -- /rui debug: jede Linie der Weltkarte mit Farbe, Anfang, Ende (Spieltest 08.12.: Linie 76 → Booty Bay zusätzlich
  -- zur Flugroute, Herkunft unklar)
  ["Debug: Linienliste der Weltkarte"] = function()
    local MO = load().MapOverlay
    T.eq(MO.SegsText({}), "segs world -")
    T.eq(MO.SegsText({ { token = "walk", ax = 464.2, ay = -14443, bx = 464, by = -14473.4, live = true },
                       { token = "fly", ax = 464, ay = -14473, bx = 1037, by = -10629, dash = true } }),
      "segs world walk*(464,-14443>464,-14473) fly~(464,-14473>1037,-10629)")
  end,

  -- /rui debug: zweite Overlay-Zeile läuft auch ohne gezeichnete Teile (Fehlersuche „im Kampf unsichtbar“)
  ["Debug-Detailzeile ohne Linien, Flecken und Ring"] = function()
    local ns = load()
    local line = ns.MapOverlay:DebugDetail()
    T.truthy(line:find("^overlay2 areas=0 blobs=0") ~= nil, line)
    T.truthy(line:find("ring nil", 1, true) ~= nil, line)
  end,

  -- Spieltest: Ruhestein statt Boot – die Linie soll trotzdem den Weg zum Boot zeigen (wenn man nicht will)
  ["Ruhestein statt Boot: Linie zeigt den normalen Weg (alt), auch wenn Navigator weiter ist"] = function()
    local ns = load()
    ns.Navigator = { leg = 2 }
    local pl = { wx = 0, wy = 0, instance = 0 }
    local fm = { wx = 100, wy = 0, instance = 0 }
    local dock = { wx = 5000, wy = 0, instance = 0 }
    local state = { status = "ok", route = { mode = "hearth", legs = { { kind = "hearth", from = pl, name = "Booty Bay" } },
      alt = { legs = { { kind = "walk", from = pl, to = fm }, { kind = "fly", from = fm, to = dock } } } } }
    local legs = ns.MapOverlay.RouteLegs(state, pl)
    T.eq(#legs, 2); T.eq(legs[1].to, fm); T.eq(legs[1].live, true); T.eq(legs[2].kind, "fly")
  end,
  -- Spieltest: Linie wurde nachgezogen (Start = Spielerposition beim letzten Neuaufbau) → erster Abschnitt „live“
  -- Spieltest: RestedUI per Minimap-Knopf aus, die grüne Linie vom Spieler zum Ziel blieb auf der Karte – die
  -- Nachführung je Bild kannte die losgelassenen Linien noch und schaltete sie wieder sichtbar
  ["Linien loslassen vergisst auch die nachgeführte Spielerlinie"] = function()
    local ns = load()
    local MO = ns.MapOverlay
    local host = { live = { { {}, {} } } }
    MO.LineHosts.world = host
    MO.ReleaseLines("world")
    T.eq(host.live, nil)
    MO.LineHosts.world = nil
  end,

  ["erster Fußabschnitt beginnt live beim Spieler, spätere nicht"] = function()
    local ns = load()
    ns.Navigator = { leg = 1 }
    local pl = { wx = 0, wy = 0, instance = 0 }
    local fm = { wx = 100, wy = 0, instance = 0 }
    local far = { wx = 5000, wy = 0, instance = 0 }
    local state = { status = "ok", route = { legs = {
      { kind = "walk", from = pl, to = fm }, { kind = "fly", from = fm, to = far }, { kind = "walk", from = far, to = far } } } }
    local legs = ns.MapOverlay.RouteLegs(state, pl)
    T.eq(legs[1].live, true)
    T.eq(legs[2].live, nil)
    T.eq(legs[3].live, nil)
  end,

  ["am Flugmeister (Route beginnt mit dem Flug): kein Live-Abschnitt"] = function()
    local ns = load()
    ns.Navigator = { leg = 2 }
    local fm = { wx = 100, wy = 0, instance = 0 }
    local far = { wx = 5000, wy = 0, instance = 0 }
    local state = { status = "ok", route = { legs = {
      { kind = "walk", from = fm, to = fm }, { kind = "fly", from = fm, to = far } } } }
    local legs = ns.MapOverlay.RouteLegs(state, { wx = 98, wy = 0, instance = 0 })
    T.eq(legs[1].live, nil)
  end,

  ["im Flug: Fluglinie beginnt live beim Spieler"] = function()
    local ns = load()
    ns.Navigator = { leg = 1 }
    local land = { wx = 3000, wy = 0, instance = 0 }
    local legs = ns.MapOverlay.RouteLegs({ status = "taxi", point = { wx = 3100, wy = 0, instance = 0 }, landing = land },
      { wx = 0, wy = 0, instance = 0 })
    T.eq(legs[1].kind, "fly"); T.eq(legs[1].live, true)
  end,
  -- Spieltest: nach einem Reload im Flug war der Landeplatz unbekannt, die Linie lief gerade vom Flugzeug zum
  -- Ziel – so fliegt man nicht (Route immer real) → dann keine Linie
  ["im Flug ohne bekannten Landeplatz: keine Linie"] = function()
    local ns = load()
    ns.Navigator = { leg = 1 }
    local legs = ns.MapOverlay.RouteLegs({ status = "taxi", point = { wx = 3100, wy = 0, instance = 0 } },
      { wx = 0, wy = 0, instance = 0 })
    T.eq(#legs, 0)
  end,

  -- Teil A „Der ganze Weg“: Schiff/Zeppelin/Tram gestrichelt, Weg über Kontinente auf der Azeroth-Karte
  ["Striche: gleichmäßig, letztes Stück gekürzt"] = function()
    local d = load().MapOverlay.Dashes(0, 0, 30, 0, 8, 6)
    T.eq(#d, 3)                       -- 0–8, 14–22, 28–30
    T.eq(d[2][1], 14); T.eq(d[2][3], 22)
    T.eq(d[3][3], 30)
  end,

  ["Abschnitte: Schiff über Kontinente gestrichelt mit Endinstanz, Portal ohne Linie"] = function()
    local MO = load().MapOverlay
    local a, dock = { wx = 0, wy = 0, instance = 1 }, { wx = 100, wy = 0, instance = 1 }
    local far, goal = { wx = 50, wy = 50, instance = 0 }, { wx = 80, wy = 50, instance = 0 }
    local s = MO.LegSegments({ { kind = "walk", from = a, to = dock, live = true }, { kind = "ship", from = dock, to = far },
      { kind = "walk", from = far, to = far }, { kind = "portal", from = far, to = goal }, { kind = "walk", from = goal, to = goal } })
    T.eq(#s, 4)
    T.eq(s[1].dash, nil); T.eq(s[1].live, true)
    T.eq(s[2].kind, "ship"); T.eq(s[2].dash, true); T.eq(s[2].inst, 1); T.eq(s[2].instB, 0)
  end,

  -- Spieltest mit OpenMap: beim Zoomen wechselt die Karte zwischen Kalimdor und Azeroth, die Überfahrt nach
  -- Booty Bay verschwand auf der Kalimdor-Karte → auf Kontinentkarten zählt ein Ende auf diesem Kontinent
  ["Sichtbar: Zonenkarte nur eigene Instanz, Kontinentkarte ein Ende darauf, Übersicht alles"] = function()
    local MO = load().MapOverlay
    local cross = { inst = 1, instB = 0 }
    T.eq(MO.VisibleOn(cross, 1, false), false)
    T.eq(MO.VisibleOn(cross, 1, true), true)
    T.eq(MO.VisibleOn(cross, 1, false, true), true, "Kontinentkarte: Start auf Kalimdor")
    T.eq(MO.VisibleOn({ inst = 0, instB = 0 }, 1, false, true), false, "ganz woanders")
    T.eq(MO.VisibleOn({ inst = 1, instB = 1 }, 1, false), true)
    T.eq(MO.AZEROTH_MAP, 947)
    T.eq(MO.CONTINENT_MAP[0], 1415); T.eq(MO.CONTINENT_MAP[1], 1414)
  end,

  ["Ringe an Umstiegen: Schiff über Kontinente mit Karte und Ankunft, Ruhestein ohne"] = function()
    local MO = load().MapOverlay
    local dock = { wx = 0, wy = 0, instance = 1, name = "Auberdine" }
    local far = { wx = 5, wy = 5, instance = 0, name = "Menethil Harbor" }
    local tip, arrival = MO.StopTips({ kind = "ship", from = dock, to = far }, 1, 0)
    T.eq(tip.kind, "ship"); T.eq(tip.mapId, 1415)
    T.eq(arrival.kind, "arrival"); T.eq(arrival.data.from, dock)
    -- Review: Ruhestein über Kontinente → Heimatring zeigte „Ankunft aus ?“ (Spielerpunkt ohne Namen)
    local htip, harr = MO.StopTips({ kind = "hearth", from = { wx = 1, wy = 2, instance = 1 }, to = far }, 1, 0)
    T.eq(harr, nil); T.eq(htip.mapId, nil)
    local _, same = MO.StopTips({ kind = "ship", from = dock, to = { wx = 9, wy = 9, instance = 1 } }, 1, 1)
    T.eq(same, nil)
  end,

  ["Klick auf die Anlegestelle über Kontinente öffnet die Karte dort"] = function()
    local ns = load()
    local got
    local old = _G.WorldMapFrame
    _G.WorldMapFrame = { SetMapID = function(_, id) got = id end, IsShown = function() return true end }
    local r = ns.MapOverlay.OnPinClick({ mapId = 1415 }, "world", "LeftButton")
    _G.WorldMapFrame = old
    T.eq(r, "map"); T.eq(got, 1415)
  end,

  ["Klick auf einen Punkt ohne Karte: Schritt öffnen"] = function()
    local ns = load()
    local focused
    ns.GuideWindow = { FocusStep = function(_, step) focused = step end }
    local old = _G.WorldMapFrame
    _G.WorldMapFrame = nil
    local r = ns.MapOverlay.OnPinClick({ step = 4 }, "world", "LeftButton")
    _G.WorldMapFrame = old
    T.eq(r, "step"); T.eq(focused, 4)
    T.eq(ns.MapOverlay.OnPinClick({ mapId = 1415 }, "world", "RightButton"), nil)
  end,

  -- Spieltest: Linie lief bis in die Mitte des Zielrings → endet jetzt am Ringrand
  ["Linie endet am Ringrand (und beginnt an einem Ring am Anfang)"] = function()
    local ns = load()
    local ax, ay, bx, by = ns.MapOverlay.Shorten(0, 0, 100, 0, 0, 8)
    T.near(ax, 0); T.near(bx, 92); T.near(by, 0)
    ax, ay, bx, by = ns.MapOverlay.Shorten(0, 0, 0, -50, 5, 10)
    T.near(ay, -5); T.near(by, -40); T.near(ax, 0); T.near(bx, 0)
  end,

  ["Linie kürzer als beide Ringe zusammen: nichts zeichnen"] = function()
    local ns = load()
    T.eq(ns.MapOverlay.Shorten(0, 0, 10, 0, 6, 6), nil)
  end,

  -- Performance: im Stand die Minimap-Linien nicht jedes Bild neu zeichnen; erst nach zwei gleichen Bildern
  -- (HereBeDragons rückt die Punkte im selben Bild nach), jede Änderung zeichnet sofort
  ["SameView: überspringen erst nach zwei gleichen Bildern, Änderung zeichnet sofort"] = function()
    local MO = load().MapOverlay
    local memo, segs = {}, {}
    T.eq(MO.SameView(memo, { 1, 2, segs, 0 }), false, "erstes Bild")
    T.eq(MO.SameView(memo, { 1, 2, segs, 0 }), false, "zweites Bild")
    T.eq(MO.SameView(memo, { 1, 2, segs, 0 }), true, "Stand")
    T.eq(MO.SameView(memo, { 1, 3, segs, 0 }), false, "bewegt")
    T.eq(MO.SameView(memo, { 1, 3, segs, 1 }), false, "neuer Abschnitt")
    T.eq(MO.SameView(memo, { 1, 3, {}, 1 }), false, "neue Liste")
    local k = { 1, 3, segs, 1 }
    T.eq(MO.SameView(memo, k), false)
    T.eq(MO.SameView(memo, k), false)
    T.eq(MO.SameView(memo, k), true, "dieselbe Tabelle wiederverwendet")
  end,

  ["Ringradius aus der Pin-Größe (Außenrand der Ringtextur)"] = function()
    local ns = load()
    T.near(ns.MapOverlay.RingRadius(17), 17 * 30 / 64)
  end,

  ["Ring gibt die Maus an ein Questsymbol darunter ab"] = function()
    local ns = load()
    local ring = frame({ mapKind = "world" })
    local ourPin = frame({ mouse = false, kids = { ring } })     -- HereBeDragons-Hülle um unseren Ring
    local quest = frame()                                         -- Questie-Symbol
    local questPin = frame({ mouse = false, kids = { quest } })
    local canvas = frame({ kids = { ourPin, questPin } })
    T.eq(ns.MapOverlay.CoveredBy(ring, canvas), quest)
  end,

  ["Ring behält die Maus ohne fremdes Symbol darunter"] = function()
    local ns = load()
    local ring = frame({ mapKind = "world" })
    local blob = frame({ mapKind = "world", w = 36, h = 36 })    -- eigener Fundfleck
    local far = frame({ over = false })                            -- Symbol woanders
    local hidden = frame({ shown = false })
    local deaf = frame({ mouse = false })                          -- reine Grafik
    local huge = frame({ w = 1000, h = 700 })                      -- Kartenfläche/Hervorhebung
    local canvas = frame({ kids = { frame({ mouse = false, kids = { ring } }), blob, far, hidden, deaf, huge } })
    T.eq(ns.MapOverlay.CoveredBy(ring, canvas), nil)
  end,

  -- Nutzer-Kommentar: Schrittnummern auf der Karte wie bei RestedXP (abschaltbar)
  ["Kartenpunkte tragen die Schrittnummer, wenn eingeschaltet"] = function()
    local MO = load().MapOverlay
    T.eq(MO.PinNumber(38, true), "38")
    T.eq(MO.PinNumber(38, false), nil)
    T.eq(MO.PinNumber(nil, true), nil)
    T.eq(MO.PinNumber(1234, true), nil, "vierstellig passt nicht in den Punkt")
  end,


  -- Spieltest: die Schritte unter „Danach“ fehlten auf der Karte (RestedXPs eigene Pins sind ausgeblendet)
  ["UpcomingPins: Punkte für die Schritte unter „Danach“ mit Ort, Nummer und Tooltip-Daten"] = function()
    local MO = load().MapOverlay
    local steps = {
      { index = 39, title = "Bibbly", location = { mapID = 1443, x = 50, y = 60 } },
      { index = 40, title = "ohne Ort" },
      { index = 41, title = "Festung", location = { mapID = 1443, x = 20, y = 80 } },
    }
    local function toWorld(mapID, x, y) return x * 100, y * 100, 1 end
    local pins = MO.UpcomingPins(steps, toWorld, true, true)
    T.eq(#pins, 2, "nur Schritte mit Ort")
    T.eq(pins[1].step, 39); T.eq(pins[1].wx, 50); T.eq(pins[1].wy, 60); T.eq(pins[1].instance, 1)
    T.eq(pins[1].label, "39")
    T.eq(pins[2].step, 41); T.eq(pins[2].label, "41")
    T.eq(MO.UpcomingPins(steps, toWorld, true, false)[1].label, nil, "Schrittnummern aus: Punkt ohne Zahl")
    T.eq(#MO.UpcomingPins(steps, toWorld, false, true), 0, "Schalter aus")
    T.eq(#MO.UpcomingPins(steps, function() return nil end, true, true), 0, "Ort nicht umrechenbar")
    T.eq(#MO.UpcomingPins(nil, toWorld, true, true), 0)
  end,
}
