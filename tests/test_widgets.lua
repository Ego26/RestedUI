-- Schriftskalierung der Bausteine (mit minimalen WoW-Attrappen)
local function fontString()
  local fs = {}
  function fs:SetFont(path, size) self.path, self.size = path, size; return true end
  function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
  function fs:SetJustifyH() end
  function fs:SetJustifyV() end
  function fs:SetWordWrap() end
  function fs:SetShadowOffset(x, y) self.shadow = { x, y } end
  function fs:SetShadowColor() end
  function fs:SetPoint() end
  function fs:SetText(t) self.text = t; self.sets = (self.sets or 0) + 1 end
  function fs:GetText() return self.text end
  function fs:Show() end
  function fs:Hide() end
  function fs:SetAllPoints() end
  return fs
end

-- Rahmen-Attrappe: schreibt Texturen, Spiel-Rahmen (Backdrop) und Farben mit
-- Breite wie im Spiel: fehlende Zeichen (und NOTDEF) zeichnet der Client als dasselbe Kästchen, 9 breit
-- je Stück; nil, wenn der Text echte Zeichen enthält
local function boxWidth(text, NOTDEF, missing)
  local n = 0
  for ch in (text or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if ch ~= NOTDEF and not missing[ch] then return nil end
    n = n + 1
  end
  return n > 0 and 9 * n or nil
end

local function mockFrame()
  local f = { textures = {}, scripts = {} }
  local function tex()
    local t = { points = {} }
    function t:SetTexture(p) self.path = p end
    function t:SetColorTexture(r, g, b, a) self.path = "color"; self.color = { r, g, b, a } end
    function t:SetTexCoord() end
    function t:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
    function t:SetSize(w, h) self.w, self.h = w, h end
    function t:SetHeight(h) self.h = h end
    function t:SetWidth(w) self.w = w end
    function t:SetAllPoints() end
    function t:ClearAllPoints() self.points = {} end
    function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function t:SetSnapToPixelGrid() end
    function t:SetTexelSnappingBias() end
    function t:SetBlendMode() end
    function t:Show() end
    function t:Hide() end
    function t:SetShown() end
    function t:SetAlpha(a) self.alpha = a end
    return t
  end
  function f:CreateTexture() local t = tex(); self.textures[#self.textures + 1] = t; return t end
  function f:CreateFontString() return fontString() end
  function f:SetBackdrop(b) self.backdrop = b end
  function f:SetBackdropColor(r, g, b, a) self.bgColor = { r, g, b, a } end
  function f:SetBackdropBorderColor(r, g, b, a) self.borderColor = { r, g, b, a } end
  function f:GetEffectiveScale() return 1 end
  function f:HookScript() end
  function f:SetScript(k, fn) self.scripts[k] = fn end
  function f:SetHeight(h) self.h = h end
  function f:SetWidth(w) self.w = w end
  function f:SetSize(w, h) self.w, self.h = w, h end
  function f:GetWidth() return self.w or 100 end
  function f:SetHighlightTexture() end
  function f:Hide() end
  function f:SetPoint() end
  return f
end

local function load(fontSize)
  local oldCF, oldUI = _G.CreateFrame, _G.UIParent
  _G.CreateFrame, _G.UIParent = nil, nil -- kein Font-Preloader in Theme.lua
  local ns = {}
  ns.FONT_SCALE = { small = 0.9, normal = 1, large = 1.15 }
  ns.db = { window = { fontSize = fontSize } }
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  T.loadAddonFile("RestedUI/Fonts.lua", ns)
  T.loadAddonFile("RestedUI/UI/Widgets.lua", ns)
  _G.CreateFrame, _G.UIParent = oldCF, oldUI
  local parent = { CreateFontString = function() return fontString() end }
  return ns, parent
end

return {
  -- CurseForge (cralor): „the scroll bar on the right sometimes stays shown“. Der Scrollbereich wurde versteckt,
  -- während das Fenster unsichtbar war (eingeklappt, kein Guide nach dem Login) – sein OnHide feuert dann nicht,
  -- Balken und Kanten hingen am Fenster und kamen mit ihm zurück.
  ["Scrollbalken verschwindet mit dem Scrollbereich, auch wenn das Fenster gerade unsichtbar war"] = function()
    local function visible(fr) return fr.shown ~= false and (fr.parent == nil or visible(fr.parent)) end
    local function frame(parent)
      local f = mockFrame()
      f.parent, f.shown = parent, true
      function f:GetParent() return self.parent end
      function f:SetAllPoints() end
      function f:SetFrameLevel() end
      function f:GetFrameLevel() return 1 end
      function f:ClearAllPoints() end
      function f:Show() self.shown = true end
      function f:Hide() self.shown = false end
      function f:SetShown(on) self.shown = on and true or false end
      function f:IsShown() return self.shown end
      function f:GetHeight() return 100 end
      function f:GetVerticalScroll() return 0 end
      return f
    end
    local ns = load("normal")
    ns.ViewModel = { ScrollThumb = function() return 30, 0 end }
    local window = frame(nil)
    local scroll = frame(window)
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function(_, _, parent) return frame(parent) end
    local ok, d = pcall(ns.W.ScrollDecor, scroll, function() return 500 end, "bg")
    _G.CreateFrame = oldCF
    T.truthy(ok, tostring(d))
    T.eq(visible(d), true, "bei Überlauf sichtbar")
    window:Hide()
    scroll:Hide() -- im Spiel ohne OnHide, das Fenster ist ja schon unsichtbar
    window:Show()
    T.eq(visible(d), false, "kein Balken ohne Scrollbereich")
  end,

  -- Spieltest: die Ausblendkante unten warf einen dunklen Schleier über die ganze Fensterbreite, bis über den
  -- Rahmen rechts hinaus. Sie reicht nur so weit wie die Karten.
  ["Ausblendkanten nur so breit wie die Karten"] = function()
    local function frame()
      local f = mockFrame()
      function f:SetAllPoints() end
      function f:SetFrameLevel() end
      function f:GetFrameLevel() return 1 end
      function f:SetWidth() end
      function f:SetHeight() end
      function f:HookScript() end
      function f:IsShown() return true end
      function f:Show() end
      function f:Hide() end
      function f:SetShown() end
      function f:GetHeight() return 100 end
      function f:GetVerticalScroll() return 0 end
      function f:ClearAllPoints() end
      function f:SetPoint() end
      return f
    end
    local ns = load("normal")
    ns.ViewModel = { ScrollThumb = function() return 30, 0 end }
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame() end
    local ok, d = pcall(ns.W.ScrollDecor, frame(), function() return 500 end, "bg", 10)
    _G.CreateFrame = oldCF
    T.truthy(ok, tostring(d))
    for _, k in ipairs({ "top", "bottom" }) do
      local xs = {}
      for _, p in ipairs(d[k].points) do xs[p[1] ] = p[2] end
      T.eq(xs.TOPLEFT or xs.BOTTOMLEFT, 10, k .. " links eingerückt")
      T.eq(xs.TOPRIGHT or xs.BOTTOMRIGHT, -10, k .. " rechts eingerückt")
    end
  end,

  ["Text nutzt den Schriftfaktor"] = function()
    local ns, parent = load("large")
    local fs = ns.W.Text(parent, 12)
    T.eq(fs.size, 14)
  end,

  ["SetFont nimmt die gewählte Schriftart"] = function()
    local ns, parent = load("normal")
    ns.db.window.fontFace = "arialn"
    local fs = ns.W.Text(parent, 12)
    T.eq(fs.path, "Fonts\\ARIALN.TTF")
    ns.db.window.fontFace = "inter"
    ns.W.ApplyFonts()
    T.eq(fs.path, ns.Theme.FONT.regular)
    T.eq(fs.size, 12, "Größe bleibt")
  end,

  -- Review Focus 2: LibSharedMedia registriert Schriften oft erst nach RestedUIs Start
  -- Im Spiel: frisch gewählte LSM-Schrift ist noch nicht geladen, feste Texte (Beschriftungen,
  -- Titel) blieben leer, bis sich ihr Text ändert → nach dem Wechsel jeden Text neu setzen
  ["Schriftwechsel setzt alle Texte nach dem Laden neu"] = function()
    local timers = {}
    local oldT = _G.C_Timer
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local ok, err = pcall(function()
      local ns, parent = load("normal")
      local fs = ns.W.Text(parent, 12)
      fs:SetText("Aussehen")
      local empty = ns.W.Text(parent, 12)
      fs.sets, empty.sets = 0, 0
      ns.db.window.fontFace = "arialn"
      ns.W.ApplyFonts()
      T.truthy(#timers > 0, "Nachlauf geplant")
      for _, fn in ipairs(timers) do fn() end
      T.eq(fs.text, "Aussehen")
      T.truthy(fs.sets >= 2, "Text neu gesetzt")
      T.eq(empty.sets, 0, "leere Texte bleiben leer")
    end)
    _G.C_Timer = oldT
    if not ok then error(err, 0) end
  end,

  -- nach /reload mit gespeicherter LSM-Schrift: einmal beim Betreten der Welt nachsetzen
  ["Fremde Schrift wird beim Start einmal nachgesetzt"] = function()
    local timers = {}
    local oldT = _G.C_Timer
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local ok, err = pcall(function()
      local ns = load("normal")
      ns.db.window.fontFace = "inter"
      ns.W.FontsOnEnter()
      T.eq(#timers, 0, "eigene Schrift ist vorgeladen")
      ns.db.window.fontFace = "lsm:Harry P"
      ns.W.FontsOnEnter()
      T.truthy(#timers > 0, "LSM-Schrift: Nachlauf")
      local n = #timers
      ns.W.FontsOnEnter()
      T.eq(#timers, n, "nur beim ersten Mal")
    end)
    _G.C_Timer = oldT
    if not ok then error(err, 0) end
  end,

  -- Im Spiel: viele LSM-Schriften haben kein „−“ (U+2212) und zeigen ein Kästchen
  -- Spieltest: fremden Schriften fehlen „−“, „–“, „×“, „›“ (Kästchen) → reine Symboltexte bleiben in
  -- der Schrift des Aussehens (Inter bzw. Friz Quadrata), alles andere folgt der Wahl
  ["Symboltexte bleiben in der Schrift des Aussehens"] = function()
    local ns, parent = load("normal")
    local sym = ns.W.Text(parent, 13, "semibold")
    ns.W.SymbolFont(sym)
    local txt = ns.W.Text(parent, 13, "semibold")
    ns.db.window.fontFace = "arialn"
    ns.W.ApplyFonts()
    T.eq(txt.path, ns.Fonts.Path("arialn", "semibold", "modern"))
    T.eq(sym.path, ns.Theme.FONT.semibold)
    T.eq(sym.size, 13, "Größe folgt weiter")
  end,

  -- Punkt 7: breite Schriften (Harry P, MoK) schnitten Beschriftungen ab → Maße wachsen mit der
  -- gemessenen Breite der Schrift gegenüber Inter (1 … 1,5), Messung neu nach jedem Schriftwechsel
  -- Spieltest: jeder Schriftwechsel verschob Knöpfe und Fenster ein wenig → Platz immer für die breiteste
  -- mitgelieferte Schrift (Friz Quadrata); nur eine noch breitere gewählte Schrift macht es größer
  ["LayoutScale: Schriftgröße mal gemessene Breite der Schrift"] = function()
    local ns, parent = load("large")
    local widths = { [ns.Theme.FONT.regular] = 100, [ns.Fonts.Path("arialn", "regular", "modern")] = 80, ["Fonts/wide.ttf"] = 130,
      ["Fonts/huge.ttf"] = 400, [ns.Fonts.Path("friz")] = 110 }
    local oldCF, oldUI = _G.CreateFrame, _G.UIParent
    _G.UIParent = {}
    _G.CreateFrame = function()
      local f = mockFrame()
      function f:CreateFontString()
        local fs = fontString()
        function fs:SetAllPoints() end
        function fs:GetStringWidth() return widths[self.path] or 0 end
        return fs
      end
      return f
    end
    local ok, err = pcall(function()
      T.near(ns.W.LayoutScale(), 1.15 * 1.1, nil, "Inter: Platz für Friz")
      ns.db.window.fontFace = "arialn"
      ns.W.ApplyFonts()
      T.near(ns.W.LayoutScale(), 1.15 * 1.1, nil, "Wechsel zu schmaler Schrift: alles bleibt, wo es ist")
      ns.db.window.fontFace = "friz"
      ns.W.ApplyFonts()
      T.near(ns.W.LayoutScale(), 1.15 * 1.1, nil, "Friz: alles bleibt, wo es ist")
      local lsm = { Fetch = function(_, _, name) return name == "Wide" and "Fonts/wide.ttf" or "Fonts/huge.ttf" end }
      local oldLS = _G.LibStub
      _G.LibStub = function() return lsm end
      ns.db.window.fontFace = "lsm:Wide"
      ns.W.ApplyFonts()
      T.near(ns.W.LayoutScale(), 1.15 * 1.3)
      ns.db.window.fontFace = "lsm:Huge"
      ns.W.ApplyFonts()
      T.near(ns.W.LayoutScale(), 1.15 * 1.5, nil, "gedeckelt")
      _G.LibStub = oldLS
    end)
    _G.CreateFrame, _G.UIParent = oldCF, oldUI
    if not ok then error(err, 0) end
  end,

  -- Spieltest: „Ansicht“/„Schriftgröße“-Knöpfe verrutschten bei jedem Schriftwechsel → Breite wie die
  -- Beschriftung in Friz Quadrata (breiteste mitgelieferte), nur breitere gewählte Schrift zählt selbst
  ["StableWidth: Textbreite mindestens wie in Friz Quadrata"] = function()
    local ns = load("normal")
    local friz = ns.Fonts.Path("friz")
    local oldCF, oldUI = _G.CreateFrame, _G.UIParent
    _G.UIParent = {}
    _G.CreateFrame = function()
      local f = mockFrame()
      function f:CreateFontString()
        local fs = fontString()
        function fs:GetStringWidth() return self.path == friz and 50 or 0 end
        return fs
      end
      return f
    end
    local ok, err = pcall(function()
      local function shown(w)
        local fs = fontString()
        fs:SetFont("Fonts/x.ttf", 11); fs:SetText("Kompakt")
        function fs:GetFont() return self.path, self.size end
        function fs:GetStringWidth() return w end
        return fs
      end
      T.eq(ns.W.StableWidth(shown(40)), 50, "schmalere Schrift: Platz wie Friz")
      T.eq(ns.W.StableWidth(shown(60)), 60, "breitere Schrift: ihre Breite")
    end)
    _G.CreateFrame, _G.UIParent = oldCF, oldUI
    if not ok then error(err, 0) end
  end,

  -- Review #6: LibSharedMedia selbst kommt erst nach RestedUI (Haken erst beim Betreten der Welt);
  -- eine Schrift, die dazwischen angemeldet wurde, muss beim Einhaken sofort greifen
  ["LSM kommt spät: Einhaken setzt die gewählte Schrift sofort"] = function()
    local oldLS = _G.LibStub
    _G.LibStub = nil
    local ok, err = pcall(function()
      local ns, parent = load("normal")
      ns.db.window.fontFace = "lsm:Early"
      local fs = ns.W.Text(parent, 12)
      T.eq(fs.path, ns.Theme.FONT.regular, "ohne LSM: Rückfall")
      local lsm = {
        Fetch = function(_, kind, name) return kind == "font" and name == "Early" and "Fonts/early.ttf" or nil end,
        List = function() return {} end,
        RegisterCallback = function() end,
      }
      _G.LibStub = function(name) if name == "LibSharedMedia-3.0" then return lsm end end
      ns.W.HookLSM()
      T.eq(fs.path, "Fonts/early.ttf")
    end)
    _G.LibStub = oldLS
    if not ok then error(err, 0) end
  end,

  -- Nutzerwunsch: Schriften ohne Umlaute aus der Liste; Messung über einen versteckten Text, Ergebnis
  -- gemerkt, unklar (noch nicht geladen) wird später neu gemessen
  ["FontCovers: Schrift, die das Spiel als Friz Quadrata zeichnet, fällt raus"] = function()
    local ns = load("normal")
    local NOTDEF = ns.Fonts.NOTDEF
    local friz = ns.Fonts.Path("friz")
    local oldCF, oldUI, oldGL = _G.CreateFrame, _G.UIParent, _G.GetLocale
    _G.UIParent, _G.GetLocale = {}, function() return "deDE" end
    _G.CreateFrame = function()
      local f = mockFrame()
      function f:CreateFontString()
        local fs = fontString()
        function fs:SetAllPoints() end
        function fs:GetStringWidth()
          local box = boxWidth(self.text, NOTDEF, {})
          if box then return box end
          local w = #self.text * 3 + (self.text:byte(1) % 7)
          if self.path == "Fonts/own.ttf" and self.text == "g" then w = w + 1 end
          return w
        end
        return fs
      end
      return f
    end
    local ok, err = pcall(function()
      T.eq(ns.W.FontCovers("Fonts/2002.ttf"), false, "Spieltest: „2002“ sah aus wie Friz")
      T.eq(ns.W.FontCovers("Fonts/own.ttf"), true, "eigene Buchstaben: bleibt")
      T.eq(ns.W.FontCovers(friz), true, "Friz selbst")
    end)
    _G.CreateFrame, _G.UIParent, _G.GetLocale = oldCF, oldUI, oldGL
    if not ok then error(err, 0) end
  end,

  ["FontCovers misst die Schrift und merkt sich das Ergebnis"] = function()
    local ns = load("normal")
    local NOTDEF, calls = ns.Fonts.NOTDEF, 0
    local loaded = { ["Fonts/good.ttf"] = true }
    local oldCF, oldUI, oldGL = _G.CreateFrame, _G.UIParent, _G.GetLocale
    _G.UIParent, _G.GetLocale = {}, function() return "deDE" end
    _G.CreateFrame = function()
      local f = mockFrame()
      function f:CreateFontString()
        local fs = fontString()
        function fs:SetAllPoints() end
        function fs:GetStringWidth()
          calls = calls + 1
          if not loaded[self.path] then return 0 end
          local box = boxWidth(self.text, NOTDEF,
            self.path == "Fonts/harry.ttf" and { ["ä"] = true, ["ö"] = true, ["ß"] = true } or {})
          return box or #self.text + 3
        end
        return fs
      end
      return f
    end
    local ok, err = pcall(function()
      T.eq(ns.W.FontCovers("Fonts/good.ttf"), true)
      local n = calls
      T.eq(ns.W.FontCovers("Fonts/good.ttf"), true)
      T.eq(calls, n, "gemerkt")
      T.eq(ns.W.FontCovers("Fonts/harry.ttf"), nil, "noch nicht geladen: unklar")
      loaded["Fonts/harry.ttf"] = true
      ns.W.ForgetFontCovers() -- statt eine Sekunde zu warten
      T.eq(ns.W.FontCovers("Fonts/harry.ttf"), false)
      T.eq(ns.W.FontCovers(nil), nil)
    end)
    _G.CreateFrame, _G.UIParent, _G.GetLocale = oldCF, oldUI, oldGL
    if not ok then error(err, 0) end
  end,

  -- Nutzerwunsch „nur Schriften nutzen, die alles gut darstellen“: gespeicherte, aber untaugliche Schrift
  -- (vor der Prüfung gewählt) → gezeichnet wird „Passend zum Aussehen“, sobald die Messung es zeigt
  ["Untaugliche gespeicherte Schrift wird nicht benutzt"] = function()
    local ns, parent = load("normal")
    local NOTDEF, timers = ns.Fonts.NOTDEF, {}
    local oldCF, oldUI, oldGL, oldLS, oldT = _G.CreateFrame, _G.UIParent, _G.GetLocale, _G.LibStub, _G.C_Timer
    _G.UIParent, _G.GetLocale = {}, function() return "deDE" end
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local m = { Fetch = function(_, _, name) return name == "Bad" and "Fonts/bad.ttf" or nil end }
    _G.LibStub = function() return m end
    _G.CreateFrame = function()
      local f = mockFrame()
      function f:CreateFontString()
        local fs = fontString()
        function fs:SetAllPoints() end
        function fs:GetStringWidth()
          local box = boxWidth(self.text, NOTDEF,
            self.path == "Fonts/bad.ttf" and { ["ä"] = true, ["ü"] = true } or {})
          return box or #(self.text or "") + 3
        end
        return fs
      end
      return f
    end
    local ok, err = pcall(function()
      ns.db.window.fontFace = "lsm:Bad"
      local fs = ns.W.Text(parent, 12)
      T.eq(fs.path, "Fonts/bad.ttf", "noch ungeprüft")
      ns.W.ApplyFonts()
      for _, fn in ipairs(timers) do fn() end
      T.eq(fs.path, ns.Theme.FONT.regular, "nach der Messung: Passend zum Aussehen")
    end)
    _G.CreateFrame, _G.UIParent, _G.GetLocale, _G.LibStub, _G.C_Timer = oldCF, oldUI, oldGL, oldLS, oldT
    if not ok then error(err, 0) end
  end,

  ["FontReport nennt je Schrift Ergebnis und fehlende Zeichen"] = function()
    local ns = load("normal")
    local NOTDEF = ns.Fonts.NOTDEF
    local oldCF, oldUI, oldGL, oldLS = _G.CreateFrame, _G.UIParent, _G.GetLocale, _G.LibStub
    _G.UIParent, _G.GetLocale = {}, function() return "deDE" end
    local m = {
      List = function() return { "Harry P", "Expressway" } end,
      Fetch = function(_, _, name) return name == "Harry P" and "Fonts/harry.ttf" or "Fonts/exp.ttf" end,
    }
    _G.LibStub = function() return m end
    _G.CreateFrame = function()
      local f = mockFrame()
      function f:Show() end
      function f:CreateFontString()
        local fs = fontString()
        function fs:SetAllPoints() end
        function fs:GetStringWidth()
          local box = boxWidth(self.text, NOTDEF,
            self.path == "Fonts/harry.ttf" and { ["ä"] = true, ["ö"] = true } or {})
          return box or #(self.text or "") + 3
        end
        return fs
      end
      return f
    end
    local ok, err = pcall(function()
      local text = table.concat(ns.W.FontReport(), " | ")
      T.truthy(text:find("Harry P", 1, true), text)
      T.truthy(text:find("fehlt 2: äö", 1, true), "fehlende Zeichen genannt: " .. text)
      T.truthy(text:find("Expressway", 1, true), text)
    end)
    _G.CreateFrame, _G.UIParent, _G.GetLocale, _G.LibStub = oldCF, oldUI, oldGL, oldLS
    if not ok then error(err, 0) end
  end,

  ["Spät registrierte LSM-Schrift greift per Callback"] = function()
    local paths, cb = {}, nil
    local lsm = {
      Fetch = function(_, kind, name) return kind == "font" and paths[name] or nil end,
      List = function() return {} end,
      RegisterCallback = function(_, event, fn) if event == "LibSharedMedia_Registered" then cb = fn end end,
    }
    local oldLS = _G.LibStub
    _G.LibStub = function(name) if name == "LibSharedMedia-3.0" then return lsm end end
    local ok, err = pcall(function()
      local ns, parent = load("normal")
      ns.db.window.fontFace = "lsm:Late"
      local fs = ns.W.Text(parent, 12)
      T.eq(fs.path, ns.Theme.FONT.regular, "noch nicht registriert")
      T.truthy(cb, "Callback angemeldet")
      paths.Late = "Fonts\\late.ttf"
      cb("LibSharedMedia_Registered", "font", "Late")
      T.eq(fs.path, "Fonts\\late.ttf")
    end)
    _G.LibStub = oldLS
    if not ok then error(err, 0) end
  end,

  -- Aussehen „Blizzard“ (Spec 2026-12-07): Bausteine zeichnen wie das Standard-UI
  ["PanelLook: modern immer Slices; blizzard Rahmen, Linie, Rand, Fläche"] = function()
    local ns = load("normal")
    local PL = ns.W.PanelLook
    T.eq(PL("bg", "border", "modern"), "slices"); T.eq(PL("card", nil, "modern"), "slices")
    T.eq(PL("bg", "border", "blizzard"), "frame")
    T.eq(PL("card", "border", "blizzard"), "frame", "Popups behalten ihren Rahmen")
    T.eq(PL("card", "sep", "blizzard"), "line"); T.eq(PL("card", nil, "blizzard"), "line")
    T.eq(PL("card", "warn", "blizzard"), "outline")
    -- Review #3: schwebende Schilder (Taxi-Hinweis, Abreise-Pille) brauchen ihren Grund
    T.eq(PL("warnBg", "warn", "blizzard"), "frame"); T.eq(PL("bg", "gold", "blizzard"), "frame")
    T.eq(PL("card", "gold", "blizzard"), "outline", "Porträtrahmen")
    T.eq(PL("surface", nil, "blizzard"), "fill"); T.eq(PL("surface", "border", "blizzard"), "frame")
  end,

  -- Review Focus 5: Deckkraft gilt auch für Hintergrund und Rahmen im Blizzard-Aussehen
  ["Blizzard-Rahmen folgt der Deckkraft"] = function()
    local ns = load("normal")
    ns.Theme.SetSkin("blizzard")
    local frame = mockFrame()
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame end
    local ok, err = pcall(function()
      local p = ns.W.Panel({}, 14, "bg", "border")
      T.truthy(frame.backdrop, "Spiel-Rahmen gesetzt")
      T.truthy(frame.backdrop.edgeFile:find("UI%-Tooltip%-Border"), frame.backdrop.edgeFile)
      -- Spieltest: UI-Tooltip-Background ist selbst halb durchsichtig (Schrittliste zeigte das Fenster
      -- dahinter) → deckende Fläche, Durchsicht nur über die Deckkraft-Einstellung
      T.truthy(frame.backdrop.bgFile:find("WHITE8X8"), frame.backdrop.bgFile)
      p:SetFill("bg", 0.5)
      T.eq(frame.bgColor[4], 0.5)
      p:SetBorder("border", 0.5)
      T.eq(frame.borderColor[4], 0.5)
      T.eq(#frame.textures, 0, "keine runden Ecken")
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  ["Blizzard: Karte ohne Fläche, goldene Trennlinie oben"] = function()
    local ns = load("normal")
    ns.Theme.SetSkin("blizzard")
    local frame = mockFrame()
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame end
    local ok, err = pcall(function()
      local p = ns.W.Panel({}, 10, "card", "sep")
      T.eq(frame.backdrop, nil)
      T.eq(#frame.textures, 1, "nur die Linie")
      local line = frame.textures[1]
      T.eq(line.h, 1); T.near(line.color[1], 0x8a / 255)
      p:SetFill("card", 0.4); p:SetBorder("sep"); p:FitBorder() -- dürfen nicht werfen
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  -- Review #3: Warn- und Charakterkarte heben die Deckkraft an (Lesbarkeit über Gras) → Fläche nötig
  ["Blizzard: Randkarte hat eine Fläche, die der Deckkraft folgt"] = function()
    local ns = load("normal")
    ns.Theme.SetSkin("blizzard")
    local frame = mockFrame()
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame end
    local ok, err = pcall(function()
      local p = ns.W.Panel({}, 10, "card", "warn", 0.3)
      T.eq(frame.backdrop, nil)
      T.eq(#frame.textures, 5, "Fläche + 4 Kanten")
      local fill = frame.textures[1]
      T.near(fill.color[4], 0.3)
      p:SetFill("card", 0.85)
      T.near(fill.color[4], 0.85)
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  -- Review #10: farbige Symbole (Questfarbe, Fundgebiet) bekamen im Blizzard-Look ein eckiges Plättchen
  ["Blizzard: Symbol bleibt ohne Plättchen, auch in Farbe"] = function()
    local ns = load("normal")
    ns.Theme.SetSkin("blizzard")
    local frame = mockFrame()
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame end
    local ok, err = pcall(function()
      local b = ns.W.Badge({}, 24)
      b:SetFill("turnin", 0.2)
      T.eq(frame.textures[1].color[4], 0)
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  ["Blizzard: kein weicher Schatten"] = function()
    local ns = load("normal")
    ns.Theme.SetSkin("blizzard")
    local frame = mockFrame()
    local sh = ns.W.Shadow(frame, 12)
    T.eq(#frame.textures, 0)
    sh:SetAlpha(1)
  end,

  ["Blizzard: Text mit Schatten 1,-1"] = function()
    local ns, parent = load("normal")
    ns.Theme.SetSkin("blizzard")
    local fs = ns.W.Text(parent, 12)
    T.eq(fs.shadow and fs.shadow[1], 1); T.eq(fs.shadow and fs.shadow[2], -1)
  end,

  -- Spieltest Deckkraft 40 %: Karten hoben sich erst ab 70 % ab. Der Rand war eine volle Fläche unter der Füllung;
  -- als echte Umrisslinie trennt er die Karte auf jedem Hintergrund, die Füllung bleibt unverändert
  ["UseOutline: Rand wird Umrisslinie, Füllung bleibt"] = function()
    local ns = load("normal")
    local frame = mockFrame()
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame end
    local ok, err = pcall(function()
      local p = ns.W.Panel({}, 10, "card", "sep")
      p:UseOutline()
      T.truthy(ns.Theme.TEX.r10o, "Umriss-Textur fehlt")
      for i = 1, 9 do T.eq(frame.textures[i].path, ns.Theme.TEX.r10o, "Rand " .. i) end
      for i = 10, 18 do T.eq(frame.textures[i].path, ns.Theme.TEX.r10, "Füllung " .. i) end
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  ["Modern unverändert: 18 Teile, kein Textschatten"] = function()
    local ns, parent = load("normal")
    local frame = mockFrame()
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame end
    local ok, err = pcall(function()
      ns.W.Panel({}, 14, "bg", "border")
      T.eq(#frame.textures, 18)
      T.eq(frame.backdrop, nil)
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
    T.eq(ns.W.Text(parent, 12).shadow, nil)
  end,

  ["Blizzard: Knopf mit Spieltextur und goldenem Text"] = function()
    local ns = load("normal")
    ns.Theme.SetSkin("blizzard")
    local frame = mockFrame()
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return frame end
    local ok, err = pcall(function()
      local b = ns.W.Button({}, "Weiter", "primary")
      local found = false
      for _, t in ipairs(frame.textures) do
        if type(t.path) == "string" and t.path:find("UI%-Panel%-Button%-Up") then found = true end
      end
      T.truthy(found, "UI-Panel-Button-Up")
      local r, g = b.label.color[1], b.label.color[2]
      T.near(r, 1); T.near(g, 0xd1 / 255)
      b:SetStyle("secondary")
      T.near(b.label.color[2], 0xd1 / 255, 1e-9, "auch sekundär gold")
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  ["Symbolknopf (icon) behält die Schrift des Aussehens"] = function()
    local ns = load("normal")
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return mockFrame() end
    local ok, err = pcall(function()
      local icon = ns.W.Button({}, "×", "icon")
      local text = ns.W.Button({}, "Weiter", "secondary")
      ns.db.window.fontFace = "arialn"
      ns.W.ApplyFonts()
      T.eq(icon.label.path, ns.Theme.FONT.semibold)
      T.eq(text.label.path, ns.Fonts.Path("arialn", "semibold", "modern"))
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  ["Plaketten-Symbol (•) behält die Schrift des Aussehens"] = function()
    local ns = load("normal")
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return mockFrame() end
    local ok, err = pcall(function()
      local b = ns.W.Badge({}, 24)
      ns.db.window.fontFace = "arialn"
      ns.W.ApplyFonts()
      T.eq(b.glyph.path, ns.Theme.FONT.bold)
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  ["ApplyFontScale skaliert alle registrierten Texte neu"] = function()
    local ns, parent = load("normal")
    local a, b = ns.W.Text(parent, 12), ns.W.Text(parent, 10)
    T.eq(a.size, 12)
    ns.W.ApplyFontScale(0.9)
    T.eq(a.size, 11)
    T.eq(b.size, 9)
  end,

  -- Teil 6: Tiefe ohne Mausfänger – Schatten sind Texturen ganz unten im Rahmen
  ["Shadow: 12 Randtexturen unter Rahmen und Füllung, über den Rand hinaus"] = function()
    local ns = load("normal")
    local texs = {}
    local frame = {}
    function frame:CreateTexture(_, layer, _, sub)
      local t = { layer = layer, sub = sub, points = {} }
      function t:SetTexture(p) self.path = p end
      function t:SetTexCoord() end
      function t:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
      function t:SetSize(w, h) self.w, self.h = w, h end
      function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
      texs[#texs + 1] = t
      return t
    end
    local sh = ns.W.Shadow(frame, 12)
    T.eq(#texs, 12, "ohne Mittelstück")
    for _, t in ipairs(texs) do
      T.eq(t.layer, "BACKGROUND"); T.eq(t.sub, -8)
      T.truthy(t.path:find("shadow", 1, true), "Schattentextur")
      T.eq(t.color[1], 0); T.truthy(t.color[4] > 0 and t.color[4] <= 0.6, "dezent")
    end
    T.eq(sh.TL.points[1][4], -12, "ragt links hinaus"); T.eq(sh.TL.points[1][5], 12, "ragt oben hinaus")
  end,

  -- Spieltest: bei durchscheinendem Fenster war innen ein hellerer Kasten – der Schatten ragte 18 px ins
  -- Fenster und dunkelte den Rand ab. Jetzt nur die äußere Hälfte des Verlaufs, ganz außerhalb.
  ["Shadow: liegt ganz außerhalb des Rahmens"] = function()
    local ns = load("normal")
    local frame = {}
    function frame:CreateTexture()
      local t = { points = {} }
      function t:SetTexture() end
      function t:SetTexCoord(...) self.tc = { ... } end
      function t:SetVertexColor() end
      function t:SetSize(w, h) self.w, self.h = w, h end
      function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
      return t
    end
    local sh = ns.W.Shadow(frame, 12)
    local h = 12 / 64
    -- Streifen über/unter dem Rahmen: 24 breit, 12 hoch, enden an der Rahmenkante
    for _, k in ipairs({ "TL", "TR", "BL", "BR" }) do
      T.eq(sh[k].w, 24, k); T.eq(sh[k].h, 12, k)
    end
    T.eq(sh.TL.points[1][4], -12); T.eq(sh.TL.points[1][5], 12)
    T.eq(sh.BR.points[1][4], 12); T.eq(sh.BR.points[1][5], -12)
    -- Streifen neben dem Rahmen: 12 × 12, beginnen auf Höhe der Rahmenkante
    for _, k in ipairs({ "TLv", "TRv", "BLv", "BRv" }) do
      T.eq(sh[k].w, 12, k); T.eq(sh[k].h, 12, k); T.eq(sh[k].points[1][5], 0, k)
    end
    T.eq(sh.TLv.points[1][4], -12); T.eq(sh.BRv.points[1][4], 12)
    -- nur die äußere Hälfte des Verlaufs; Übergänge zu den Kanten bei 24/64 wie im Bild
    T.eq(sh.TL.tc[2], 24 / 64); T.eq(sh.TL.tc[4], h)
    T.eq(sh.TLv.tc[2], h); T.eq(sh.TLv.tc[3], h); T.eq(sh.TLv.tc[4], 24 / 64)
    T.eq(sh.BRv.tc[1], 1 - h); T.eq(sh.BRv.tc[3], 1 - 24 / 64); T.eq(sh.BRv.tc[4], 1 - h)
    T.eq(sh.T.tc[1], 24 / 64); T.eq(sh.T.tc[4], h); T.eq(sh.B.tc[3], 1 - h)
    T.eq(sh.L.tc[2], h); T.eq(sh.L.tc[3], 24 / 64); T.eq(sh.R.tc[1], 1 - h)
  end,

  -- Spieltest: rechter Goldrand am Porträt fehlte. Der Rand ist der Streifen zwischen Rand- und
  -- Füllfläche; ist er schmaler als ein Bildschirmpixel, trifft er manchmal keinen Pixel.
  ["PixelInset: Rand mindestens ein Bildschirmpixel breit"] = function()
    local ns = load("normal")
    T.eq(ns.W.PixelInset(1, 768), 1, "1 Einheit = 1 Pixel")
    T.eq(ns.W.PixelInset(2, 1440), 1, "Pixel kleiner als eine Einheit: 1 Einheit reicht")
    T.near(ns.W.PixelInset(0.6, 1080), 768 / 1080 / 0.6, 1e-9, "Pixel größer als eine Einheit")
    T.eq(ns.W.PixelInset(nil, 1080), 1, "ohne Angaben: wie bisher")
  end,

  ["Panel mit Rand: Füllung um einen ganzen Pixel eingerückt"] = function()
    local ns = load("normal")
    local frame = { scale = 0.6 }
    function frame:GetEffectiveScale() return self.scale end
    function frame:HookScript() end
    function frame:CreateTexture()
      local t = { points = {} }
      function t:SetTexture() end
      function t:SetTexCoord() end
      function t:SetVertexColor() end
      function t:SetSize() end
      function t:ClearAllPoints() self.points = {} end
      function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
      return t
    end
    local oldCF, oldPS = _G.CreateFrame, _G.GetPhysicalScreenSize
    _G.CreateFrame = function() return frame end
    _G.GetPhysicalScreenSize = function() return 1920, 1080 end
    local ok, err = pcall(function()
      local p = ns.W.Panel({}, 8, "card", "gold")
      local want = 768 / 1080 / 0.6
      T.near(p._fill.TL.points[1][4], want, 1e-9, "links eingerückt")
      T.near(p._fill.BR.points[1][4], -want, 1e-9, "rechts eingerückt")
      T.eq(p._border.TL.points[1][4], 0, "Rand selbst bleibt außen")
      frame.scale = 2
      p:FitBorder()
      T.eq(p._fill.TL.points[1][4], 1, "größere Skalierung: wieder 1 Einheit")
    end)
    _G.CreateFrame, _G.GetPhysicalScreenSize = oldCF, oldPS
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest: Untertitel aus dem Spiel („Abgesandter des Scharlachroten Kreuzzugs · Desolace“) lief über die
  -- Karte hinaus und wurde abgeschnitten → höchstens so breit wie Platz ist, sonst Umbruch in die nächste Zeile
  ["Chip: zu lang für den Platz → bricht um und wird höher, sonst eine Zeile"] = function()
    local ns = load("normal")
    local CHAR, LINE = 6, 13
    local function fakeText()
      local t = { w = 0, wrap = false, s = "" }
      function t:SetFont() return true end
      function t:SetTextColor() end
      function t:SetJustifyH() end
      function t:SetJustifyV() end
      function t:SetPoint() end
      function t:ClearAllPoints() end
      function t:SetWordWrap(on) self.wrap = on end
      function t:SetWidth(w) self.w = w end
      function t:SetText(s) self.s = s end
      local function full(self) return #self.s * CHAR end
      function t:GetStringWidth()
        if self.wrap and self.w > 0 then return math.min(full(self), self.w) end
        return full(self)
      end
      function t:GetStringHeight()
        if self.wrap and self.w > 0 then return math.ceil(full(self) / self.w) * LINE end
        return LINE
      end
      return t
    end
    local function fakeFrame()
      local f = { width = 0, height = 0, shown = true }
      function f:SetHeight(h) self.height = h end
      function f:SetWidth(w) self.width = w end
      function f:GetHeight() return self.height end
      function f:SetShown(on) self.shown = on end
      function f:CreateFontString() return fakeText() end
      function f:CreateTexture()
        local tex = {}
        for _, m in ipairs({ "SetTexture", "SetSize", "SetPoint", "SetVertexColor", "ClearAllPoints" }) do tex[m] = function() end end
        return tex
      end
      return f
    end
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return fakeFrame() end
    local ok, err = pcall(function()
      local chip = ns.W.Chip({})
      chip:SetMaxWidth(112)
      chip:SetText("Gastwirt") -- 48 breit
      T.eq(chip.width, 12 + 48); T.eq(chip.height, 14, "eine Zeile")
      chip:SetText(string.rep("x", 30)) -- 180 breit, Platz für 100
      T.eq(chip.width, 112, "nicht breiter als erlaubt")
      T.eq(chip.height, 2 * LINE + 1, "zwei Zeilen (+1: Text beginnt 1 px unter der Kante)")
      chip:SetText("Kurz") -- wieder eine Zeile
      T.eq(chip.height, 14)
      chip:SetMaxWidth(nil)
      chip:SetText(string.rep("x", 30))
      T.eq(chip.width, 12 + 180, "ohne Grenze wie bisher")
    end)
    _G.CreateFrame = oldCF
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest: Symbole wirkten pixelig (64 px auf ~13 px), mit TRILINEAR verschwommen, mit 16 px auf 12,6 px
  -- immer noch unscharf. Scharf nur 1:1: feste Fassungen (12/14/16/20/24/32/64 px), die nächstliegende nehmen
  -- und die Anzeigegröße so setzen, dass sie genau so viele Bildschirmpixel ergibt.
  ["IconVariant: nächstliegende Fassung in Bildschirmpixeln"] = function()
    local ns = load("normal")
    local p = "Interface/AddOns/RestedUI/Media/Textures/icon_done"
    -- Spieltest (/dump: 0,711 bei 1080 → 1 px je Einheit, Fenster 0,9): 14 Einheiten = 12,6 px → aufrunden
    -- auf 14 (12 px verloren Details wie die Punkte der Sprechblase)
    local path, px = ns.W.IconVariant(p, 14, 0.9, 768)
    T.eq(path, p .. "_14"); T.eq(px, 14)
    path, px = ns.W.IconVariant(p, 16, 0.9, 768) -- 14,4 px
    T.eq(path, p .. "_16"); T.eq(px, 16)
    path, px = ns.W.IconVariant(p, 14, 1, 768) -- genau 14
    T.eq(px, 14)
    path, px = ns.W.IconVariant(p, 11, 0.9, 768) -- 9,9 px: kleinste Fassung
    T.eq(path, p .. "_12")
    path, px = ns.W.IconVariant(p, 16, 1, 1440) -- 30 px
    T.eq(path, p .. "_32"); T.eq(px, 32)
    path, px = ns.W.IconVariant(p, 30, 1, 1440) -- 56 px
    T.eq(path, p); T.eq(px, 64)
    T.eq(ns.W.IconVariant(p, 14), p .. "_14", "ohne Bildschirmdaten: Größe in Einheiten")
    T.eq(ns.W.IconVariant("Interface/Icons/INV_Misc_Rune_01", 14, 1, 768), "Interface/Icons/INV_Misc_Rune_01",
      "fremde Texturen bleiben")
    T.eq(ns.W.IconVariant(nil, 14, 1, 768), nil)
  end,

  ["SetIcon: Fassung 1:1 in Bildschirmpixeln, am Pixelraster"] = function()
    local ns = load("normal")
    local tex = { GetEffectiveScale = function() return 0.9 end,
      SetTexture = function(self, path, h, v, filter) self.path, self.filter = path, filter end,
      SetSize = function(self, w, h) self.w, self.h = w, h end,
      SetSnapToPixelGrid = function(self, v) self.snap = v end }
    _G.GetPhysicalScreenSize = function() return 1366, 768 end
    ns.W.SetIcon(tex, "x/icon_leave", 14)
    _G.GetPhysicalScreenSize = nil
    T.eq(tex.path, "x/icon_leave_14"); T.eq(tex.filter, nil)
    T.near(tex.w * 0.9, 14, 0.001, "genau 14 Bildschirmpixel"); T.eq(tex.w, tex.h)
    T.eq(tex.snap, true)
  end,

  ["SetIcon: nach Skalierungswechsel (W.FitBorders) wieder 1:1"] = function()
    local ns = load("normal")
    local eff = 1
    local tex = { GetEffectiveScale = function() return eff end,
      SetTexture = function(self, path) self.path = path end,
      SetSize = function(self, w, h) self.w, self.h = w, h end }
    _G.GetPhysicalScreenSize = function() return 1366, 768 end
    ns.W.SetIcon(tex, "x/icon_leave", 14)
    T.eq(tex.path, "x/icon_leave_14"); T.near(tex.w, 14, 0.001)
    eff = 0.9 -- Fenster auf 0,9 gestellt
    ns.W.FitBorders()
    _G.GetPhysicalScreenSize = nil
    T.eq(tex.path, "x/icon_leave_14"); T.near(tex.w * 0.9, 14, 0.001)
  end,

  -- Spieltest-Vergleich, Wahl „E“: 16-px-Symbole mit harten Kanten in einer größeren Plakette (24 statt 20)
  ["Plakette 24, Symbol zwei Drittel davon (16; Karten-Tooltip 18 → 12)"] = function()
    local ns = load("normal")
    T.eq(ns.W.BADGE_SIZE, 24)
    T.eq(ns.W.BadgeIconSize(24), 16)
    T.eq(ns.W.BadgeIconSize(18), 12)
    T.eq(ns.W.BadgeIconSize(nil), 16)
    -- rund bleibt sie nur mit halber Größe als Eckradius (24 → 12, Tooltip 18 → 9)
    T.eq(ns.W.BadgeRadius(24), 12); T.eq(ns.W.BadgeRadius(18), 9)
    T.truthy(ns.Theme.TEX.r12, "Eckform r12")
    -- bei Fenster-Skala 0,9 (Spieltest) ergibt das genau die 16er-Fassung
    local _, px = ns.W.IconVariant("x/icon_talk", ns.W.BadgeIconSize(24), 0.9, 768)
    T.eq(px, 16)
  end,
  -- Reddit: „Deckkraft macht nur die Ränder durchsichtig“. Knöpfe und Balken des Guide-Fensters folgen dem
  -- Regler (Fläche, Schrift bleibt), andere Knöpfe (Optionen, Menüs) nicht
  ["Deckkraft: Knopf und Balken des Fensters folgen dem Regler, andere Knöpfe nicht"] = function()
    local ns = load("normal")
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return mockFrame() end
    local ok, err = pcall(function()
      local W = ns.W
      local function fillA(slices) for _, t in pairs(slices) do return t.color[4] end end
      local _, _, _, base = ns.Theme.RGBA("surface")
      base = base or 1
      local follow = W.FollowOpacity(W.Button({}, "Weiter", "secondary"))
      local other = W.Button({}, "OK", "secondary")
      local pill = W.FollowOpacity(W.ProgressPill({}, 16))
      W.SetSurfaceAlpha(0.5)
      T.near(fillA(follow._fill), base * 0.5)
      T.near(fillA(other._fill), base)
      T.near(fillA(pill._fill), base * 0.5)
      follow.scripts.OnEnter(follow)
      T.near(fillA(follow._fill), base * 0.5, nil, "Maus darüber: bleibt durchsichtig")
      follow.scripts.OnLeave(follow)
      T.near(fillA(follow._fill), base * 0.5)
      pill.scripts.OnLeave(pill)
      T.near(fillA(pill._fill), base * 0.5)
      W.SetSurfaceAlpha(1)
      T.near(fillA(follow._fill), base)
    end)
    ns.W.SetSurfaceAlpha(1)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  -- Spieltest „Strich in der Mitte“ (Schritt 3 von 90, Fenster durchscheinend): innere Fläche 1 px eingerückt, Ecken
  -- aber halbe Gesamthöhe → obere und untere Ecken überlappen 2 px, doppelt durchscheinend = Strich
  ["Balken: Ecken der Fläche passen in die eingerückte Fläche, nichts liegt doppelt"] = function()
    local ns = load("normal")
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return mockFrame() end
    local ok, err = pcall(function()
      local pill = ns.W.ProgressPill({}, 16)
      for _, k in ipairs({ "TL", "TR", "BL", "BR" }) do
        T.eq(pill._fill[k].h, 7, k .. ": (16 - 2 × 1) / 2")
        T.eq(pill._border[k].h, 8, k .. ": Rand bleibt halbe Höhe")
      end
    end)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,

  ["Deckkraft, Blizzard: Spielknopf und Balkenspur folgen dem Regler"] = function()
    local ns = load("normal")
    ns.Theme.SetSkin("blizzard")
    local oldCF = _G.CreateFrame
    _G.CreateFrame = function() return mockFrame() end
    local ok, err = pcall(function()
      local W = ns.W
      local b = W.FollowOpacity(W.Button({}, "Weiter", "primary"))
      local pill = W.FollowOpacity(W.ProgressPill({}, 16))
      W.SetSurfaceAlpha(0.4)
      for _, t in ipairs(b._parts) do T.near(t.alpha, 0.4) end
      T.near(pill.track.color[4], 0.75 * 0.4)
      T.near(pill.edge.color[4], 0.8 * 0.4)
    end)
    ns.W.SetSurfaceAlpha(1)
    _G.CreateFrame = oldCF
    if not ok then error(err, 0) end
  end,
}
