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
                       "RestedUI/UI/GuideWindow.lua" }) do
    T.loadAddonFile(f, ns)
  end
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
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
  return ns.GuideWindow
end

return {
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
}
