-- Rauchtest Guide-Fenster: baut das Fenster mit nachsichtigen Rahmen-Attrappen auf und zeichnet einen Schritt
-- mit Nebenbei und Danach – fehlende Variablen und nil-Zugriffe im Aufbau fallen so headless auf.
local function anyObject()
  local o = {}
  return setmetatable(o, { __index = function(_, k)
    if k:find("^%l") then return nil end -- Felder (klein) leer, Methoden (groß) nachsichtig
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

return {
  ["Fenster baut sich mit Schritt, Nebenbei und Danach auf"] = function()
    local ns, restore = load()
    ns.Adapter = {
      GetGuide = function() return { key = "g", displayName = "Guide", stepCount = 60 } end,
      GetCurrentIndex = function() return 50 end,
      GetActiveSteps = function() return { step(48, 7, "Töte 4/15 Defias"), step(50, 9, "Sprecht mit Gryan", "turnin") } end,
      GetUpcomingSteps = function() return { step(51, 9, "Gebt ab"), step(52, nil, "Fliegt", "fly") } end,
      GetStepAt = function() return nil end,
      FindUpcomingHearth = function() return nil end,
    }
    local ok, err = pcall(function()
      ns.GuideWindow:Create()
      ns.GuideWindow:Refresh()
    end)
    restore()
    T.truthy(ok, tostring(err))
    local GW = ns.GuideWindow
    T.eq(GW.vm.main.index, 50)
    T.eq(GW.sideRows.used, 1, "eine Aufgabe unter Nebenbei")
    T.eq(GW.nextRows.used, 2, "zwei Zeilen unter Danach")
    T.truthy(GW.taskRows.used >= 1, "Aufgabe im Schritt")
  end,
}
