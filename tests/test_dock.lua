local S = dofile("tests/stubs.lua")

-- Dock mit Fake-Adapter und Fake-Guide-Fenster (Bildschirmpixel = UI-Einheiten bei Scale 1)
local function setup(opts)
  opts = opts or {}
  local ctl = { combat = false, timers = {} }
  _G.InCombatLockdown = function() return ctl.combat end
  _G.C_Timer = { After = function(_, fn) table.insert(ctl.timers, fn) end }
  _G.UIParent = { GetHeight = function() return 1000 end, GetEffectiveScale = function() return 1 end }
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  local targets, items = S.newMiniWindow("targets"), S.newMiniWindow("items")
  ctl.targets, ctl.items = targets, items
  local panels = {
    { key = "targets", frame = targets.frame, title = targets.title, titleText = targets.title.text, widget = targets },
    { key = "items", frame = items.frame, title = items.title, titleText = items.title.text, widget = items },
  }
  ns.Adapter = {
    GetDockPanels = function() return opts.noPanels and {} or panels end,
    PrepareDockPanels = function(_, onChange)
      ctl.onChange = onChange
      if opts.prepareFails then return false, "missing: x" end
      return true
    end,
  }
  local gw = { left = 100, top = 500, bottom = 300 }
  ns.GuideWindow = { frame = {
    GetLeft = function() return gw.left end, GetTop = function() return gw.top end,
    GetBottom = function() return gw.bottom end, GetEffectiveScale = function() return 1 end,
    IsShown = function() return true end,
  } }
  ctl.gw = gw
  T.loadAddonFile("RestedUI/UI/Dock.lua", ns)
  return ns, ctl
end

local function teardown()
  _G.InCombatLockdown, _G.C_Timer, _G.UIParent = nil, nil, nil
end

local function lastPoint(frame)
  local p = frame.points[#frame.points]
  return p and p[4], p and p[5]
end

return {
  ["zwei Panels nebeneinander unter dem Fenster"] = function()
    local ns = setup()
    local pos, side = ns.Dock.Compute({ left = 100, top = 500, bottom = 300 },
      { { w = 80, h = 40, shown = true }, { w = 60, h = 40, shown = true } }, 1000, 6)
    T.eq(side, "below")
    T.eq(pos[1].x, 100); T.eq(pos[1].y, 294)
    T.eq(pos[2].x, 186); T.eq(pos[2].y, 294)
    teardown()
  end,

  -- Spieltest: „Aktive Ziele kann man nicht verschieben“ → ziehbar. Reddit: gezogen wanderten sie beim Ein- und
  -- Ausklappen mit dem Fenster → gezogen stehen sie fest (wie in RestedXP), unabhängig vom Fenster
  ["gezogen: Leiste steht fest, egal wo das Fenster ist, kein Umklappen"] = function()
    local ns = setup()
    local pos, side = ns.Dock.Compute({ left = 100, top = 500, bottom = 30 },
      { { w = 80, h = 40, shown = true }, { w = 60, h = 40, shown = true } }, 1000, 6, 0, { x = 420, y = 180 })
    T.eq(side, "custom")
    T.eq(pos[1].x, 420); T.eq(pos[1].y, 180)
    T.eq(pos[2].x, 506); T.eq(pos[2].y, 180)
    pos = ns.Dock.Compute({ left = 700, top = 900, bottom = 600 },
      { { w = 80, h = 40, shown = true }, { w = 60, h = 40, shown = true } }, 1000, 6, 0, { x = 420, y = 180 })
    T.eq(pos[1].x, 420); T.eq(pos[1].y, 180, "Fenster woanders: Leiste bleibt")
    teardown()
  end,

  ["gezogen: Ein-/Ausklappen und Verschieben des Fensters bewegen die Leiste nicht"] = function()
    local ns, ctl = setup()
    ns.db.dock = { pos = { x = 420, y = 180 } }
    ns.Dock:Start()
    for _, fn in ipairs(ctl.timers) do fn() end
    T.eq(select(2, lastPoint(ctl.targets.frame)), 180)
    ctl.timers = {}
    ctl.gw.bottom, ctl.gw.left = 450, 300 -- eingeklappt und verschoben
    ns.Fire(ns.E.WINDOW_MOVED)
    for _, fn in ipairs(ctl.timers) do fn() end
    local x, y = lastPoint(ctl.targets.frame)
    T.eq(x, 420); T.eq(y, 180)
    teardown()
  end,

  -- Gespeicherter Versatz aus älteren Versionen: einmal in die feste Lage umrechnen, dort wo die Leiste gerade steht
  ["alter Versatz wird zur festen Lage"] = function()
    local ns, ctl = setup()
    ns.db.dock = { offset = { x = 320, y = 150 } }
    ns.Dock:Start()
    for _, fn in ipairs(ctl.timers) do fn() end
    T.eq(ns.db.dock.offset, nil)
    T.eq(ns.db.dock.pos.x, 420); T.eq(ns.db.dock.pos.y, 450)
    local x, y = lastPoint(ctl.targets.frame)
    T.eq(x, 420); T.eq(y, 450)
    teardown()
  end,

  ["verborgenes Panel macht keine Lücke"] = function()
    local ns = setup()
    local pos = ns.Dock.Compute({ left = 100, top = 500, bottom = 300 },
      { { w = 80, h = 40, shown = false }, { w = 60, h = 40, shown = true } }, 1000, 6)
    T.eq(pos[1], nil)
    T.eq(pos[2].x, 100); T.eq(pos[2].y, 294)
    teardown()
  end,

  ["kein Platz unten: Leiste oberhalb"] = function()
    local ns = setup()
    local pos, side = ns.Dock.Compute({ left = 100, top = 500, bottom = 30 },
      { { w = 80, h = 40, shown = true } }, 1000, 6)
    T.eq(side, "above")
    T.eq(pos[1].y, 500 + 6 + 40)
    teardown()
  end,

  ["Skalierung wird umgerechnet"] = function()
    local ns, ctl = setup()
    ctl.targets.frame._scale = 0.5
    ns.Dock:Start()
    ns.Dock:Update()
    local x, y = lastPoint(ctl.targets.frame)
    T.eq(x, 200)
    -- (Unterkante 300 − Abstand 6 − Titel-Überstand 10) / Skalierung 0,5
    T.eq(y, 568)
    teardown()
  end,

  ["Dock wartet im Kampf und holt danach nach"] = function()
    local ns, ctl = setup()
    ns.Dock:Start()
    ctl.combat = true
    ns.Dock:Update()
    T.eq(#ctl.targets.frame.points, 0)
    ctl.combat = false
    ns.Dock:OnCombatEnd()
    T.eq(#ctl.targets.frame.points, 1)
    T.eq(#ctl.items.frame.points, 1)
    teardown()
  end,

  ["Fenster bewegt: Leiste folgt beim nächsten Frame"] = function()
    local ns, ctl = setup()
    ns.Dock:Start()
    for _, fn in ipairs(ctl.timers) do fn() end
    ctl.timers = {}
    ctl.gw.left = 300
    ns.Fire(ns.E.WINDOW_MOVED)
    for _, fn in ipairs(ctl.timers) do fn() end
    local x = lastPoint(ctl.targets.frame)
    T.eq(x, 300)
    teardown()
  end,

  ["Start ohne Panels oder bei gescheitertem Selbsttest wirft nicht und tut nichts"] = function()
    local ns, ctl = setup({ prepareFails = true })
    T.eq(ns.Dock:Start(), false)
    ns.Dock:Update()
    T.eq(#ctl.targets.frame.points, 0)
    teardown()
    ns, ctl = setup({ noPanels = true })
    ns.Dock:Start()
    ns.Dock:Update()
    teardown()
  end,

  ["Titel-Überstand der RestedXP-Rahmen wird eingeplant"] = function()
    local ns = setup()
    local pos = ns.Dock.Compute({ left = 100, top = 500, bottom = 300 },
      { { w = 80, h = 40, shown = true } }, 1000, 6, 10)
    T.eq(pos[1].y, 300 - 6 - 10, "Rahmenoberkante liegt um den Überstand tiefer")
    local pos2, side = ns.Dock.Compute({ left = 100, top = 500, bottom = 40 },
      { { w = 80, h = 40, shown = true } }, 1000, 6, 10)
    T.eq(side, "above")
    T.eq(pos2[1].y, 500 + 6 + 40)
    teardown()
  end,

  ["Fehler beim verzögerten Andocken wird abgefangen"] = function()
    local ns, ctl = setup()
    ns.Dock:Start()
    ns.Adapter.GetDockPanels = function() error("kaputt") end
    local ok = pcall(function() for _, fn in ipairs(ctl.timers) do fn() end end)
    T.eq(ok, true)
    T.truthy(tostring(ns.errors[#ns.errors]):find("kaputt", 1, true), "Fehler gemerkt")
    teardown()
  end,
}
