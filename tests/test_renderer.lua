-- Rauchtest für Optionsseiten: baut Seiten mit nachsichtigen Rahmen-Attrappen auf, damit fehlende
-- Variablen (z. B. ein nicht definiertes W) headless auffallen statt erst im Spiel.
local function anyObject()
  local o = {}
  return setmetatable(o, { __index = function(_, k)
    if k:find("^Get") then
      return function() return 0 end
    elseif k:find("^Create") then
      return function() return anyObject() end
    end
    return function() end
  end })
end

-- wie anyObject, merkt sich aber Texturpfade (SetTexture), Textfarben und den gedrückten Zustand
local function recObject(paths)
  local o = { }
  local function tex()
    local t = anyObject()
    rawset(t, "SetTexture", function(_, p) if p then paths[p] = true end end)
    return t
  end
  return setmetatable(o, { __index = function(_, k)
    if k == "CreateTexture" then return function() return tex() end end
    if k == "CreateFontString" then
      return function()
        local fs = anyObject()
        rawset(fs, "SetTextColor", function(self, r, g, b, a) rawset(self, "color", { r, g, b, a }) end)
        return fs
      end
    end
    if k == "SetHighlightTexture" or k == "SetNormalTexture" or k == "SetPushedTexture" or k == "SetThumbTexture" then
      return function(_, p) if p then paths[p] = true end end
    end
    if k:find("^Get") then return function() return 0 end end
    if k:find("^Create") then return function() return anyObject() end end
    return function() end
  end })
end

local function load()
  local old = { CreateFrame = _G.CreateFrame, UIParent = _G.UIParent, GetLocale = _G.GetLocale,
                C_AddOns = _G.C_AddOns }
  _G.CreateFrame = function() return anyObject() end
  _G.UIParent = anyObject()
  _G.GetLocale = function() return "deDE" end
  _G.C_AddOns = { GetAddOnMetadata = function(_, k) return k == "Version" and "1.0.0" or nil end }
  local ns = {}
  for _, f in ipairs({ "RestedUI/Locale.lua", "RestedUI/Core.lua", "RestedUI/Theme.lua", "RestedUI/Fonts.lua",
                       "RestedUI/UI/Widgets.lua",
                       "RestedUI/Options/AceModel.lua", "RestedUI/Options/OwnOptions.lua",
                       "RestedUI/UI/Options/Controls.lua", "RestedUI/UI/Options/Renderer.lua" }) do
    T.loadAddonFile(f, ns)
  end
  return ns, function() for k, v in pairs(old) do _G[k] = v end end
end

return {
  -- CurseForge: „die Skalierungsregler unter Look and feel ändern nur RestedXPs Fenster“ – RestedXPs eigene
  -- Regler bleiben, darunter steht, wo RestedUIs Gegenstück sitzt
  ["RestedXP-Tab: Hinweis unter RestedXPs Fenster- und Pfeilgröße auf RestedUIs eigene Regler"] = function()
    local ns, restore = load()
    local C, out = ns.OptionControls, {}
    local oldRange, oldText = C.Range, C.Text
    C.Range = function(_, _, name) out[#out + 1] = "range:" .. name; return anyObject() end
    C.Text = function(_, _, text) out[#out + 1] = "text:" .. text; return anyObject() end
    local function range(name, order) return { type = "range", name = name, min = 0.2, max = 2, order = order } end
    local opts = { type = "group", args = { lookAndFeel = { type = "group", name = "Look and feel", args = {
      windowScale = range("Window Scale", 1), arrowScale = range("Arrow Scale", 2),
      levelSplitsScale = range("Level Splits Scale", 3) } } } }
    local ok, err = pcall(ns.OptionRenderer.RenderRXPGroup, ns.OptionRenderer, anyObject(), 300, "RXPGuides", opts,
      { "lookAndFeel" })
    C.Range, C.Text = oldRange, oldText
    restore()
    T.truthy(ok, tostring(err))
    T.eq(out[1], "range:Window Scale")
    T.truthy(out[2]:find("^text:") and out[2]:find("„Skalierung“ unter Fenster", 1, true), tostring(out[2]))
    T.eq(out[3], "range:Arrow Scale")
    T.truthy(out[4]:find("^text:") and out[4]:find("„Pfeilgröße“ unter Navigation", 1, true), tostring(out[4]))
    T.eq(out[5], "range:Level Splits Scale"); T.eq(out[6], nil, "andere Regler ohne Hinweis")
  end,

  -- Spieltest: „Normal | Kompakt | Fokus“ in festen 168 px wirkte zu knapp → Felder so breit wie das
  -- längste Wort plus Luft, alle gleich breit, höchstens so breit wie Platz ist
  -- Spieltest: Tooltips lagen über den Einträgen darunter → neben das ganze Fenster, zur freien Seite
  ["TipSide: Tooltip neben dem Fenster, auf der Seite mit mehr Platz"] = function()
    local ns, restore = load()
    local C = ns.OptionControls
    T.eq(C.TipSide(300, 1920), "RIGHT", "Fenster links → Tooltip rechts daneben")
    T.eq(C.TipSide(1500, 1920), "LEFT", "Fenster rechts → Tooltip links daneben")
    restore()
  end,

  -- Spieltest: Liste offen, daneben geklickt (Zahnrad-Menü schloss) → Liste blieb stehen
  ["Auswahlliste schließt bei Klick daneben und wenn ihr Knopf verschwindet"] = function()
    local ns, restore = load()
    local C = ns.OptionControls
    local function f(over, visible)
      return { IsShown = function() return true end, IsVisible = function() return visible ~= false end,
               IsMouseOver = function() return over end }
    end
    T.eq(C.ListShouldClose(f(false), f(false)), true, "Klick daneben")
    T.eq(C.ListShouldClose(f(true), f(false)), false, "Klick in die Liste")
    T.eq(C.ListShouldClose(f(false), f(true)), false, "Klick auf den eigenen Knopf schaltet selbst um")
    T.eq(C.ListShouldClose(f(true), f(false, false)), true, "Knopf weg (Menü geschlossen)")
    T.eq(C.ListShouldClose(f(false), nil), true)
    restore()
  end,

  ["SegmentWidth: gleich breite Felder nach dem längsten Wort mit Luft"] = function()
    local ns, restore = load()
    local C = ns.OptionControls
    local segW, total = C.SegmentWidth({ 40, 48, 30 }, 168, 12, 400)
    T.eq(segW, 72, "längstes Wort 48 + 2 × 12"); T.eq(total, 3 * 72 + 4)
    local s2, t2 = C.SegmentWidth({ 20, 20 }, 168, 12, 400)
    T.eq(t2, 168, "kurze Wörter: Mindestbreite bleibt"); T.eq(s2, (168 - 4) / 2)
    local s3, t3 = C.SegmentWidth({ 90, 90, 90 }, 168, 12, 250)
    T.eq(t3, 250, "nicht breiter als der Platz"); T.eq(s3, (250 - 4) / 3)
    restore()
  end,

  -- Guide-Menü: Überschriften, Trenner und Aktionen bauen sich ohne fehlende Variablen auf
  ["Guide-Menü baut sich mit Überschrift, Trenner und Import auf"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/UI/GuideMenu.lua", ns)
    _G.UISpecialFrames = {}
    _G.tinsert = _G.tinsert or table.insert
    local imported = false
    ns.Adapter = {
      GetGuideList = function() return { { display = "RestedXP Forever Route (A)", weight = 1,
        guides = { { name = "1-10", group = "RestedXP Forever Route (A)", displayName = "1-10" } } } } end,
      ShowUnusedGuides = function() return false end,
      CanImport = function() return true end,
      OpenImport = function() imported = true end,
    }
    -- Klick-Handler und Anker der Zeilen mitschreiben
    _G.CreateFrame = function()
      local o = anyObject()
      local scripts, points = {}, {}
      rawset(o, "scripts", scripts); rawset(o, "points", points)
      rawset(o, "SetScript", function(_, name, fn) scripts[name] = fn end)
      rawset(o, "SetPoint", function(_, p) points[#points + 1] = p end)
      rawset(o, "ClearAllPoints", function() for k in pairs(points) do points[k] = nil end end)
      return o
    end
    local ok, err = pcall(ns.GuideMenu.Open, ns.GuideMenu, anyObject())
    T.truthy(ok, tostring(err))
    local p = _G.RestedUIGuideMenu
    local nodes = p.nodes
    T.eq(nodes[1].header, true)
    T.eq(nodes[#nodes - 1].label, "Guide importieren")
    -- Spieltest (/rui debug: „down over=false“): der Forever-Client hat kein globales MouseIsOver mehr →
    -- jeder Klick galt als „daneben“ und schloss das Menü vor dem Klick. Maus über dem Menü: offen lassen.
    local savedMIO = _G.MouseIsOver
    _G.MouseIsOver = nil
    local hidden = false
    rawset(p, "IsShown", function() return true end)
    rawset(p, "IsVisible", function() return true end)
    rawset(p, "IsMouseOver", function() return true end)
    rawset(p, "Hide", function() hidden = true end)
    p.scripts.OnEvent(p, "GLOBAL_MOUSE_DOWN")
    T.eq(hidden, false, "Klick im Menü darf es nicht schließen")
    rawset(p, "IsMouseOver", function() return false end)
    p.scripts.OnEvent(p, "GLOBAL_MOUSE_DOWN")
    T.eq(hidden, true, "Klick daneben schließt")
    _G.MouseIsOver = savedMIO
    -- Spieltest: Klick auf „Guide importieren“ tat nichts → über den echten Klick-Handler der Zeile
    local row = p.rows[#nodes - 1]
    T.eq(row.node, nodes[#nodes - 1])
    -- Zeilen nur oben verankert: ein „RIGHT“-Anker legt auch die senkrechte Mitte fest
    T.eq(table.concat(row.points, ","), "TOPLEFT,TOPRIGHT")
    row.scripts.OnClick(row, "LeftButton")
    restore()
    T.eq(imported, true)
    -- Ablauf-Spur für /rui debug
    local tr = table.concat(ns.GuideMenu.trace, " | ")
    T.truthy(tr:find("click LeftButton Guide importieren", 1, true) and tr:find("run ok=true", 1, true), tr)
  end,

  -- Guide-Tabs „+“: das Menü reicht die Wahl an den Aufrufer weiter statt selbst zu laden; danach (ohne onPick)
  -- lädt ein Klick wieder ganz normal
  ["Guide-Menü: mit onPick lädt der Klick nicht selbst, danach wieder normal"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/UI/GuideMenu.lua", ns)
    _G.UISpecialFrames = {}
    _G.tinsert = _G.tinsert or table.insert
    local loaded = {}
    ns.Adapter = {
      GetGuideList = function() return { { display = "Route", weight = 1,
        guides = { { name = "1-10", group = "Route", displayName = "1-10" } } } } end,
      ShowUnusedGuides = function() return false end,
      CanImport = function() return false end,
      OpenGuide = function(_, group, name, how) loaded[#loaded + 1] = group .. "/" .. name .. "/" .. tostring(how) end,
    }
    local made = {}
    _G.CreateFrame = function()
      local o = anyObject()
      local scripts = {}
      rawset(o, "scripts", scripts)
      rawset(o, "SetScript", function(_, name, fn) scripts[name] = fn end)
      made[#made + 1] = o
      return o
    end
    -- Gruppe aufklappen, dann den Guide in der zweiten Ebene anklicken
    local function pickGuide()
      local p = _G.RestedUIGuideMenu
      for i, n in ipairs(p.nodes) do
        if n.children then p.rows[i].scripts.OnClick(p.rows[i], "LeftButton") break end
      end
      for _, f in ipairs(made) do
        local nodes = rawget(f, "nodes")
        if f ~= p and nodes and nodes[1] and nodes[1].name == "1-10" then
          f.rows[1].scripts.OnClick(f.rows[1], "LeftButton")
          return
        end
      end
      error("Guide-Zeile nicht gefunden")
    end
    local picked
    local ok, err = pcall(function()
      ns.GuideMenu:Open(anyObject(), { onPick = function(group, name, label) picked = { group, name, label } end })
      pickGuide()
      T.eq(picked and table.concat(picked, "/"), "Route/1-10/1-10")
      T.eq(#loaded, 0, "nicht selbst geladen")
      picked = nil
      rawset(_G.RestedUIGuideMenu, "IsShown", function() return false end)
      ns.GuideMenu:Open(anyObject())
      pickGuide()
      T.eq(picked, nil, "ohne onPick kein Rückruf")
      T.eq(loaded[1], "Route/1-10/menu", "normal geöffnet, wie aus dem Menü gewählt")
    end)
    restore()
    T.truthy(ok, tostring(err))
  end,

  -- Review Guide-Tabs: „»“ merkte sich seinen Knopf nicht. Offene »-Liste + Klick auf den Titel schloss nur die
  -- Liste; ein zweiter Klick auf „»“ öffnete sie erneut statt sie zu schließen.
  ["Guide-Menü: jeder Knopf schaltet sein eigenes Menü, ein anderer Knopf öffnet seins"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/UI/GuideMenu.lua", ns)
    _G.UISpecialFrames = {}
    _G.tinsert = _G.tinsert or table.insert
    ns.Adapter = {
      GetGuideList = function() return { { display = "Route", weight = 1,
        guides = { { name = "1-10", group = "Route", displayName = "1-10" } } } } end,
      ShowUnusedGuides = function() return false end,
      CanImport = function() return false end,
    }
    _G.CreateFrame = function()
      local o = anyObject()
      rawset(o, "Show", function(self) rawset(self, "shown", true) end)
      rawset(o, "Hide", function(self) rawset(self, "shown", false) end)
      rawset(o, "IsShown", function(self) return rawget(self, "shown") == true end)
      return o
    end
    local more, title = anyObject(), anyObject()
    local menu = ns.GuideMenu
    local ok, err = pcall(function()
      menu:OpenList(more, { { label = "Tab b", run = function() end } })
      local p = _G.RestedUIGuideMenu
      T.eq(p.shown, true, "»-Liste offen")
      menu:Open(title)
      T.eq(p.shown, true, "Titel öffnet das Guide-Menü")
      T.eq(p.nodes[1].header, true, "Guide-Menü statt »-Liste")
      menu:OpenList(more, { { label = "Tab b", run = function() end } })
      T.eq(p.nodes[1].label, "Tab b", "» öffnet wieder seine Liste")
      menu:OpenList(more, { { label = "Tab b", run = function() end } })
      T.eq(p.shown, false, "zweiter Klick auf » schließt")
    end)
    restore()
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest: „Wegpunkt 3 von 5 dieses Schritts“ lief in „Klicken: Schritt öffnen“
  ["Karten-Tooltip: zu breite Fußzeile → Klick-Hinweis in eigener Zeile"] = function()
    local ns, restore = load()
    local function measured()
      local o = anyObject()
      local points = {}
      rawset(o, "points", points)
      rawset(o, "SetPoint", function(_, p, a, b, c, d)
        points[#points + 1] = { p, type(a) == "number" and a or c, type(a) == "number" and b or d }
      end)
      rawset(o, "ClearAllPoints", function() for k in pairs(points) do points[k] = nil end end)
      rawset(o, "GetStringWidth", function() return 200 end)
      rawset(o, "GetStringHeight", function() return 14 end)
      rawset(o, "CreateFontString", function() return measured() end)
      rawset(o, "CreateTexture", function() return measured() end)
      return o
    end
    _G.CreateFrame = function() return measured() end
    T.loadAddonFile("RestedUI/UI/MapTip.lua", ns)
    local ok, err = pcall(ns.MapTip.Show, ns.MapTip, anyObject(), "Titel", {}, "Wegpunkt 3 von 5 dieses Schritts", true)
    restore()
    T.truthy(ok, tostring(err))
    local f = ns.MapTip.frame
    local footY, clickY = f.foot.points[1][3], f.click.points[1][3]
    T.truthy(clickY < footY, "Klick-Hinweis unter der Fußzeile: " .. tostring(footY) .. " / " .. tostring(clickY))
  end,

  -- Absicherung beim Aufteilen von MapTip:Show: Texte 200 breit, 14 hoch → Größe, Symbole, Trenner
  ["Karten-Tooltip: Kopfzeile ohne Symbol, Aufgabe mit Symbol, ohne Fußzeile kein Trenner"] = function()
    local ns, restore = load()
    local function measured()
      local o = anyObject()
      rawset(o, "GetStringWidth", function() return 200 end)
      rawset(o, "GetStringHeight", function() return 14 end)
      rawset(o, "SetSize", function(self, w, h) rawset(self, "size", { w, h }) end)
      rawset(o, "SetShown", function(self, on) rawset(self, "shown", on and true or false) end)
      rawset(o, "CreateFontString", function() return measured() end)
      rawset(o, "CreateTexture", function() return measured() end)
      return o
    end
    _G.CreateFrame = function() return measured() end
    T.loadAddonFile("RestedUI/UI/MapTip.lua", ns)
    local lines = { { header = true, text = "Schritt 86" }, { kind = "kill", text = "Töte 5 Defias" } }
    local ok, err = pcall(ns.MapTip.Show, ns.MapTip, anyObject(), "Titel", lines, nil, false)
    restore()
    T.truthy(ok, tostring(err))
    local f = ns.MapTip.frame
    T.eq(f.rows[1].badge.shown, false, "Kopfzeile ohne Symbol")
    T.eq(f.rows[2].badge.shown, true, "Aufgabe mit Symbol")
    T.eq(f.sep.shown, false, "ohne Fußzeile kein Trenner")
    -- breiteste Zeile: Symbol 18 + 8 + Text 200; Höhe: Titel, Kopfzeile, Aufgabe (Symbol 18) + Ränder
    T.eq(f.size[1], 226 + 24)
    T.eq(f.size[2], 12 + 14 + 6 + 14 + 6 + 18 + 12)
  end,

  -- Kartenvorschau: Aufbau samt Maus-Handlern (Zoom, Ziehen, Rechtsklick) ohne fehlende Variablen
  ["Kartenvorschau baut sich auf, Mausrad ohne Ansicht tut nichts"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
    T.loadAddonFile("RestedUI/UI/ViewModel.lua", ns)
    local scripts = {}
    _G.CreateFrame = function()
      local o = anyObject()
      rawset(o, "SetScript", function(_, name, fn) scripts[name] = fn end)
      return o
    end
    T.loadAddonFile("RestedUI/UI/MapPreview.lua", ns)
    local ok, err = pcall(ns.MapPreview.Create, ns.MapPreview, anyObject())
    T.truthy(ok, tostring(err))
    T.truthy(scripts.OnMouseWheel and scripts.OnDragStart and scripts.OnClick, "Maus-Handler gesetzt")
    local okW, errW = pcall(scripts.OnMouseWheel, {}, 1) -- Vorschau noch ohne Ansicht
    restore()
    T.truthy(okW, tostring(errW))
  end,

  -- Ausgegraut, was gerade nichts bewirkt: needs = "arrow" (nur mit Pfeil), "route" (Pfeil oder Weg auf der Karte).
  -- Umschalten liest die Seite neu → sofort wieder bedienbar. (Schalter statt Regler: Regler brauchen echte Rahmen.)
  ["ausgegraut nach needs: Pfeil bzw. Navigation"] = function()
    local ns, restore = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    ns.db.nav.arrow = false
    local R, OO = ns.OptionRenderer, ns.OwnOptions
    local page = R.NewPage(anyObject(), 300)
    local c = {}
    for _, k in ipairs({ "arrow", "mapLine", "areas" }) do c[k] = R:AddOwnItem(page, OO.Find(k), "popover") end
    c.size = R:AddOwnItem(page, { key = "x1", label = "OPT_ARROW_SCALE", kind = "toggle", path = { "nav", "x1" }, needs = "arrow" }, "popover")
    c.route = R:AddOwnItem(page, { key = "x2", label = "OPT_MIN_SAVE", kind = "toggle", path = { "nav", "x2" }, needs = "route" }, "popover")
    T.eq(c.arrow.enabled, true); T.eq(c.mapLine.enabled, true, "Weg geht ohne Pfeil"); T.eq(c.areas.enabled, true)
    T.eq(c.size.enabled, false, "Pfeilgröße ohne Pfeil gesperrt")
    T.eq(c.route.enabled, true, "Routen-Regler: Weg ist an")
    ns.db.nav.mapLine = false
    page:RefreshValues()
    T.eq(c.route.enabled, false, "weder Pfeil noch Weg")
    ns.db.nav.arrow = true
    page:RefreshValues()
    T.eq(c.size.enabled, true); T.eq(c.route.enabled, true)
    restore()
  end,

  -- Nutzer: Farbe frei wählbar → Farbwähler des Spiels; gespeichert als „rrggbb“, der Pfeil liest es sofort
  ["Pfeilfarbe: Farbwähler, Ziehen speichert Hex, Schließen meldet einmal"] = function()
    local ns, restore = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    local C, R, OO = ns.OptionControls, ns.OptionRenderer, ns.OwnOptions
    local orig, seen = C.Color, nil
    C.Color = function(...) seen = { ... }; return orig(...) end
    local changed = 0
    local ok, err = pcall(function()
      local item = OO.Find("arrowColor")
      T.eq(item.kind, "color")
      local onChange = item.onChange
      item.onChange = function() changed = changed + 1 end
      local page = R.NewPage(anyObject(), 300)
      T.truthy(R:AddOwnItem(page, item, "popover"))
      T.truthy(seen, "Farbwähler gebaut")
      local get, live, done = seen[6], seen[7], seen[8]
      local r, g, b = get()
      local gr, gg, gb = ns.Theme.RGBA("gold")
      T.eq(r, gr, "Standard Gold"); T.eq(g, gg); T.eq(b, gb)
      live(1, 0x57 / 255, 0x22 / 255)
      T.eq(ns.db.nav.arrowColor, "ff5722", "beim Ziehen gespeichert")
      T.eq(changed, 0, "noch nicht gemeldet")
      done()
      item.onChange = onChange
      T.eq(changed, 1, "beim Schließen einmal")
    end)
    C.Color = orig
    restore()
    if not ok then error(err, 0) end
  end,

  -- Modern: eigener Farbwähler; Blizzard-Look: der des Spiels
  ["Farbfeld öffnet im Modern-Look RestedUIs Farbwähler, im Blizzard-Look den des Spiels"] = function()
    local function click(skin)
      local ns, restore = load()
      ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
      local opened, game = nil, false
      ns.ColorPicker = { Open = function(o) opened = o end }
      local oldCPF = _G.ColorPickerFrame
      _G.ColorPickerFrame = setmetatable({ SetupColorPickerAndShow = function() game = true end },
        { __index = function() return function() end end })
      local oldBlizz = ns.Theme.IsBlizzard
      ns.Theme.IsBlizzard = function() return skin == "blizzard" end
      local ok, err = pcall(function()
        local sw
        local origCF = _G.CreateFrame
        _G.CreateFrame = function(kind, ...)
          local o = origCF(kind, ...)
          if kind == "Button" then
            rawset(o, "SetScript", function(_, ev, fn) if ev == "OnClick" then sw = fn end end)
          end
          return o
        end
        local c = ns.OptionControls.Color(anyObject(), 300, "Farbe", nil, false,
          function() return 1, 0, 0 end, function() end, function() end)
        _G.CreateFrame = origCF
        c.enabled = true
        T.truthy(sw, "Klick-Handler")
        sw()
      end)
      ns.Theme.IsBlizzard = oldBlizz
      _G.ColorPickerFrame = oldCPF
      restore()
      if not ok then error(err, 0) end
      return opened, game
    end
    local opened, game = click("modern")
    T.truthy(opened, "eigener Farbwähler"); T.eq(game, false)
    T.eq(opened.r, 1); T.eq(opened.g, 0)
    opened, game = click("blizzard")
    T.eq(opened, nil); T.eq(game, true, "Farbwähler des Spiels")
  end,

  -- Nutzer: „Wenn ich die Pfeilgröße per Schieberegler verstelle muss es immer live mitgehen.“ Beim Ziehen
  -- wirkt der Wert sofort; Loslassen meldet einmal (RestedXP-Seiten bauen sich erst dann neu auf). Das Fenster
  -- mit dem Regler bleibt beim Ziehen stehen (Popover hängt am Guide-Fenster, das mitskaliert) und dockt danach an.
  ["Regler wirkt beim Ziehen sofort, Loslassen meldet einmal, Fenster dockt danach an"] = function()
    local ns, restore = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    local scripts = {}
    local origCF = _G.CreateFrame
    _G.CreateFrame = function(kind, name, parent, ...)
      local o = origCF(kind, name, parent, ...)
      rawset(o, "GetParent", function() return parent end)
      if kind == "Slider" then
        rawset(o, "SetScript", function(_, ev, fn) scripts[ev] = fn end)
        rawset(o, "GetThumbTexture", function() return anyObject() end)
      end
      return o
    end
    local ok, err = pcall(function()
      local redocked, pinned = 0, nil
      local panel = anyObject()
      rawset(panel, "GetParent", function() return _G.UIParent end)
      rawset(panel, "GetLeft", function() return 100 end)
      rawset(panel, "GetTop", function() return 700 end)
      rawset(panel, "SetPoint", function(_, a, rel, b, x, y) pinned = { a, b, x, y } end)
      rawset(panel, "Redock", function() redocked = redocked + 1 end)
      local row = anyObject()
      rawset(row, "GetParent", function() return panel end)
      local live, final = {}, {}
      local c = ns.OptionControls.Range(row, 300, "Größe", nil, 0.1, 2, 0.05,
        function() return 1 end, function(v) final[#final + 1] = v end, nil, function(v) live[#live + 1] = v end)
      c.enabled = true
      _G.CreateFrame = origCF
      scripts.OnMouseDown()
      T.eq(pinned and pinned[1], "TOPLEFT", "festgehalten"); T.eq(pinned[3], 100); T.eq(pinned[4], 700)
      scripts.OnValueChanged(nil, 0.52)
      scripts.OnValueChanged(nil, 0.6)
      T.eq(#live, 2, "sofort beim Ziehen"); T.near(live[1], 0.5, 1e-9, "auf Schritt gerundet")
      T.eq(#final, 0)
      scripts.OnMouseUp()
      T.eq(#final, 1); T.near(final[1], 0.6, 1e-9)
      T.eq(redocked, 1, "danach wieder angedockt")
    end)
    _G.CreateFrame = origCF
    restore()
    if not ok then error(err, 0) end
  end,

  ["select: Popover baut eine Auswahlliste"] = function()
    local ns, restore = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    local C, R, OO = ns.OptionControls, ns.OptionRenderer, ns.OwnOptions
    local orig, seen = C.Select, nil
    C.Select = function(...) seen = { ... }; return orig(...) end
    local ok, err = pcall(function()
      local page = R.NewPage(anyObject(), 300)
      T.truthy(R:AddOwnItem(page, OO.Find("fontFace"), "popover"))
      T.truthy(seen, "Select gebaut")
      T.eq(seen[5]()[1].value, "auto", "Einträge aus Fonts.Faces")
    end)
    C.Select = orig
    restore()
    if not ok then error(err, 0) end
  end,

  -- Review #7: gespeicherte Schrift weg (Addon entfernt) → Knopf zeigte „lsm:Name“
  ["select: fehlender Wert zeigt den ersten Eintrag statt des Rohwerts"] = function()
    local ns, restore = load()
    local W, lbl = ns.W, nil
    local origB = W.Button
    W.Button = function(...)
      local b = origB(...)
      local setLabel = b.SetLabel
      b.SetLabel = function(self, t) lbl = t; return setLabel(self, t) end
      return b
    end
    local ok, err = pcall(function()
      ns.OptionControls.Select(anyObject(), 300, "Schriftart", nil,
        function() return { { value = "auto", text = "Passend" }, { value = "inter", text = "Inter" } } end,
        function() return "lsm:Weg" end, function() end)
      T.eq(lbl, "Passend")
    end)
    W.Button = origB
    restore()
    if not ok then error(err, 0) end
  end,

  ["confirm: Wert erst nach Bestätigung, dann Reload"] = function()
    local ns, restore = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    local C, R, OO = ns.OptionControls, ns.OptionRenderer, ns.OwnOptions
    local orig, setFn = C.Segmented, nil
    C.Segmented = function(...) setFn = select(7, ...); return orig(...) end
    local old = { StaticPopupDialogs = _G.StaticPopupDialogs, StaticPopup_Show = _G.StaticPopup_Show, ReloadUI = _G.ReloadUI }
    local shown, reloaded = 0, 0
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = function() shown = shown + 1 end
    _G.ReloadUI = function() reloaded = reloaded + 1 end
    local ok, err = pcall(function()
      local page = R.NewPage(anyObject(), 300)
      R:AddOwnItem(page, OO.Find("skin"), "popover")
      T.truthy(setFn, "Segmente gebaut")
      setFn("modern")
      T.eq(shown, 0, "gleicher Wert: kein Dialog")
      setFn("blizzard")
      T.eq(ns.db.window.skin, "modern", "noch nicht gespeichert"); T.eq(shown, 1)
      local dlg = _G.StaticPopupDialogs.RESTEDUI_RELOAD
      dlg.OnCancel()
      T.eq(ns.db.window.skin, "modern"); T.eq(reloaded, 0)
      setFn("blizzard")
      _G.StaticPopupDialogs.RESTEDUI_RELOAD.OnAccept()
      T.eq(ns.db.window.skin, "blizzard"); T.eq(reloaded, 1)
    end)
    C.Segmented = orig
    for k, v in pairs(old) do _G[k] = v end
    restore()
    if not ok then error(err, 0) end
  end,

  -- Review #9: Profilwechsel mit abgebrochenem Reload → gespeichert „blizzard“, sichtbar Modern.
  -- Maßstab ist das sichtbare Aussehen: „Blizzard“ fragt, „Modern“ speichert ohne Reload.
  ["confirm: Aussehen vergleicht mit dem sichtbaren, nicht dem gespeicherten"] = function()
    local ns, restore = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    ns.db.window.skin = "blizzard" -- aus dem neuen Profil, Reload abgebrochen
    local C, R, OO = ns.OptionControls, ns.OptionRenderer, ns.OwnOptions
    local orig, setFn = C.Segmented, nil
    C.Segmented = function(...) setFn = select(7, ...); return orig(...) end
    local old = { StaticPopupDialogs = _G.StaticPopupDialogs, StaticPopup_Show = _G.StaticPopup_Show }
    local shown = 0
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = function() shown = shown + 1 end
    local ok, err = pcall(function()
      T.eq(ns.Theme.Skin(), "modern", "sichtbar")
      local page = R.NewPage(anyObject(), 300)
      R:AddOwnItem(page, OO.Find("skin"), "popover")
      setFn("blizzard")
      T.eq(shown, 1, "Blizzard ist nicht sichtbar: fragen")
      setFn("modern")
      T.eq(shown, 1, "Modern ist schon sichtbar: kein Dialog")
      T.eq(ns.db.window.skin, "modern", "aber gespeichert")
    end)
    C.Segmented = orig
    for k, v in pairs(old) do _G[k] = v end
    restore()
    if not ok then error(err, 0) end
  end,

  -- Aussehen „Blizzard“: Bedienelemente wie im Spiel (Kästchen statt Schiebeschalter, Spielknöpfe als Segmente)
  ["Blizzard: Schalter ist ein Spiel-Kästchen"] = function()
    local ns, restore = load()
    ns.Theme.SetSkin("blizzard")
    local paths = {}
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return recObject(paths) end
    local ok, err = pcall(function()
      ns.OptionControls.Toggle(anyObject(), 300, "X", nil, function() return true end, function() end)
    end)
    _G.CreateFrame = oldCF
    restore()
    if not ok then error(err, 0) end
    T.truthy(paths[ns.W.GAME_TEX.checkUp], "Kästchen")
    T.truthy(paths[ns.W.GAME_TEX.check], "Haken")
  end,

  ["Blizzard: Segmente sind Spielknöpfe, aktiver Wert gold und gedrückt"] = function()
    local ns, restore = load()
    ns.Theme.SetSkin("blizzard")
    local paths = {}
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return recObject(paths) end
    local f
    local ok, err = pcall(function()
      f = ns.OptionControls.Segmented(anyObject(), 300, "X", nil,
        function() return { { value = "a", text = "A" }, { value = "b", text = "B" } } end,
        function() return "b" end, function() end)
    end)
    _G.CreateFrame = oldCF
    if not ok then restore(); error(err, 0) end
    T.truthy(paths[ns.W.GAME_TEX.buttonUp], "Spielknopf")
    T.eq(f.segs[2].pressed, true, "aktiver Wert gedrückt"); T.eq(f.segs[1].pressed, false)
    local gr, gg = ns.Theme.RGBA("gold")
    T.near(f.segs[2].text.color[2], gg); T.truthy(f.segs[1].text.color[2] ~= gg, "inaktiv nicht gold")
    T.eq(rawget(f.segs[1], "hl"), nil, "Review #12: nur das Leuchten des Spielknopfs, kein zweites")
    restore()
  end,

  ["Info-Seite baut sich auf (Version, Created by ego26)"] = function()
    local ns, restore = load()
    local ok, err = pcall(ns.OptionRenderer.RenderInfo, ns.OptionRenderer, anyObject(), 400)
    restore()
    T.truthy(ok, tostring(err))
    T.eq(ns.Version(), "1.0.0")
  end,
}
