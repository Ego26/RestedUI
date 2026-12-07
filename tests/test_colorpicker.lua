-- Eigener Farbwähler im Modern-Look (Nutzer: „Farbauswahl-Fenster in RestedUI-Skin, nur bei Blizzard-Skin das
-- des Spiels“). Farbrad und Helligkeit zeichnet das Spiel (ColorSelect), drumherum RestedUI.
local function anyObject()
  return setmetatable({}, { __index = function(_, k)
    if k == "GetThumbTexture" then return function() return anyObject() end end
    if k:find("^Get") then return function() return 0 end end
    if k:find("^Create") then return function() return anyObject() end end
    return function() end
  end })
end

local function load()
  local ns = {}
  for _, f in ipairs({ "RestedUI/Locale.lua", "RestedUI/Core.lua", "RestedUI/Theme.lua", "RestedUI/UI/ColorPicker.lua" }) do
    T.loadAddonFile(f, ns)
  end
  return ns.ColorPicker, ns
end

-- Sitzung mit Mitschrift: changes = { {r,g,b,a}, … }, done = Anzahl onDone
local function session(CP, a)
  local log = { changes = {}, done = 0 }
  local s = CP.Session({ r = 0.9, g = 0.7, b = 0.3, a = a, hasAlpha = a ~= nil,
    onChange = function(r, g, b, al) log.changes[#log.changes + 1] = { r, g, b, al } end,
    onDone = function() log.done = log.done + 1 end })
  return s, log
end

return {
  ["Ziehen meldet laufend, Übernehmen schließt einmal ohne Zurücksetzen"] = function()
    local CP = load()
    local s, log = session(CP)
    s:Set(1, 0, 0)
    s:Set(0, 1, 0)
    T.eq(#log.changes, 2); T.eq(log.changes[2][2], 1)
    s:Accept()
    T.eq(log.done, 1); T.eq(#log.changes, 2, "keine Rücknahme")
    s:Accept(); s:Cancel()
    T.eq(log.done, 1, "nur einmal")
  end,

  ["Abbrechen stellt die alte Farbe wieder her (auch Deckkraft)"] = function()
    local CP = load()
    local s, log = session(CP, 0.5)
    s:Set(1, 0, 0, 0.2)
    s:Cancel()
    local last = log.changes[#log.changes]
    T.eq(last[1], 0.9); T.eq(last[2], 0.7); T.eq(last[3], 0.3); T.eq(last[4], 0.5)
    T.eq(log.done, 1)
  end,

  ["Abbrechen ohne Änderung meldet nichts"] = function()
    local CP = load()
    local s, log = session(CP)
    s:Cancel()
    T.eq(#log.changes, 0); T.eq(log.done, 1)
  end,

  ["Deckkraft nur, wenn erlaubt"] = function()
    local CP = load()
    local s, log = session(CP)
    s:Set(1, 1, 1, 0.3)
    T.eq(log.changes[1][4], nil)
    local cur = { s:Current() }
    T.eq(cur[1], 1); T.eq(cur[4], nil)
  end,

  ["Hex-Eingabe: mit und ohne #, Groß/klein, Leerzeichen; sonst nil"] = function()
    local CP = load()
    local r, g, b = CP.ParseHex("#E6B24C")
    T.near(r, 0xe6 / 255, 1e-9); T.near(g, 0xb2 / 255, 1e-9); T.near(b, 0x4c / 255, 1e-9)
    T.truthy(CP.ParseHex(" ff5722 "))
    T.eq(CP.ParseHex("ff57"), nil); T.eq(CP.ParseHex("zzzzzz"), nil); T.eq(CP.ParseHex(nil), nil)
  end,

  ["Palette aus RestedUI-Farben, alle vorhanden"] = function()
    local CP, ns = load()
    T.eq(CP.PALETTE[1], "gold")
    T.eq(#CP.PALETTE, 7)
    for _, token in ipairs(CP.PALETTE) do T.truthy(ns.Theme.C[token], token) end
  end,

  ["neben dem Fenster auf der Seite mit mehr Platz"] = function()
    local CP = load()
    T.eq(CP.Side(300, 1920), "RIGHT"); T.eq(CP.Side(1500, 1920), "LEFT")
  end,

  -- Spieltest: Einstellungen geschlossen, der Farbwähler blieb stehen → schließt mit (wie Abbrechen/Esc)
  ["Fenster, aus dem geöffnet wurde, schließt: Farbwähler bricht ab"] = function()
    local old = { CreateFrame = _G.CreateFrame, UIParent = _G.UIParent, UISpecialFrames = _G.UISpecialFrames }
    _G.CreateFrame = function() return anyObject() end
    _G.UIParent = anyObject()
    _G.UISpecialFrames = {}
    local ok, err = pcall(function()
      local CP, ns = load()
      T.loadAddonFile("RestedUI/UI/Widgets.lua", ns)
      local hooks = {}
      local panel = anyObject()
      rawset(panel, "GetParent", function() return _G.UIParent end)
      rawset(panel, "HookScript", function(_, ev, fn) hooks[ev] = hooks[ev] or {}; table.insert(hooks[ev], fn) end)
      local row = anyObject()
      rawset(row, "GetParent", function() return panel end)
      local log = { done = 0, changes = 0 }
      local function open()
        CP.Open({ r = 1, g = 0, b = 0, anchor = row, onChange = function() log.changes = log.changes + 1 end,
          onDone = function() log.done = log.done + 1 end })
      end
      open()
      CP.session:Set(0, 0, 1)
      T.truthy(hooks.OnHide, "Schließen des Fensters beobachtet")
      for _, fn in ipairs(hooks.OnHide) do fn(panel) end
      T.eq(log.done, 1); T.eq(CP.session, nil)
      T.eq(log.changes, 2, "alte Farbe zurück")
      -- erneut öffnen: nur ein Beobachter je Fenster
      open()
      T.eq(#hooks.OnHide, 1)
      CP.Finish(true)
    end)
    _G.CreateFrame, _G.UIParent, _G.UISpecialFrames = old.CreateFrame, old.UIParent, old.UISpecialFrames
    if not ok then error(err, 0) end
  end,

  -- Rauchtest: Fenster baut sich mit Attrappen auf (fehlende Variablen fallen headless auf)
  ["Fenster baut sich auf, Öffnen und Esc (Verstecken) bricht ab"] = function()
    local old = { CreateFrame = _G.CreateFrame, UIParent = _G.UIParent, UISpecialFrames = _G.UISpecialFrames }
    _G.CreateFrame = function() return anyObject() end
    _G.UIParent = anyObject()
    _G.UISpecialFrames = {}
    local ok, err = pcall(function()
      local CP, ns = load()
      T.loadAddonFile("RestedUI/UI/Widgets.lua", ns)
      local log = { done = 0 }
      CP.Open({ r = 1, g = 0, b = 0, hasAlpha = true, anchor = anyObject(),
        onChange = function() end, onDone = function() log.done = log.done + 1 end })
      T.truthy(CP.frame, "Fenster da")
      T.truthy(CP.session, "Sitzung offen")
      CP.OnHidden()
      T.eq(log.done, 1, "Esc = Abbrechen")
      T.eq(CP.session, nil)
    end)
    _G.CreateFrame, _G.UIParent, _G.UISpecialFrames = old.CreateFrame, old.UIParent, old.UISpecialFrames
    if not ok then error(err, 0) end
  end,
}
