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

  ["PrevStep bei Schritt 1 bleibt bei 1"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    rxp.currentIndex = 1
    ns.Adapter:PrevStep()
    T.eq(rxp.calls.SetStep[1], 1)
    rxp.currentIndex = 4
    ns.Adapter:PrevStep()
    T.eq(rxp.calls.SetStep[2], 3)
    S.uninstall()
  end,

  ["NextStep ruft RestedXP NextStep"] = function()
    local ns, ctl, fired, rxp = setup()
    ns.Adapter:Init()
    ns.Adapter:NextStep()
    T.eq(rxp.calls.NextStep, 1)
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

  ["GetRXPVersion liefert release"] = function()
    local ns = setup()
    ns.Adapter:Init()
    T.eq(ns.Adapter:GetRXPVersion(), "v4.11.40")
    S.uninstall()
  end,
}
