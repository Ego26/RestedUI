-- Flugkarte: Ziel markieren
local GLOBALS = { "CreateFrame", "TaxiFrame", "TaxiButton1", "TaxiButton2", "NumTaxiNodes", "TaxiNodeName",
  "TaxiNodeGetType", "C_Map", "C_TaxiMap", "C_Timer", "hooksecurefunc", "TakeTaxiNode" }

local function frame()
  local f = { shown = false, scripts = {}, events = {} }
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:SetScript(k, fn) self.scripts[k] = fn end
  function f:RegisterEvent(e) self.events[e] = true end
  function f:SetPoint(...) self.point = { ... } end
  function f:GetFrameLevel() return 1 end
  function f:GetStringWidth() return 10 end
  function f:GetStringHeight() return 10 end
  function f:CreateTexture() return frame() end
  return setmetatable(f, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") then return function() end end
  end })
end

-- Spielwelt mit offener Flugkarte (Theramore → Gadgetzan) und Navigator-Zustand
local function setup()
  local listeners, created = {}, {}
  _G.CreateFrame = function() local f = frame(); created[#created + 1] = f; return f end
  _G.TaxiFrame = frame()
  _G.TaxiButton1, _G.TaxiButton2 = frame(), frame()
  _G.NumTaxiNodes = function() return 2 end
  _G.TaxiNodeName = function(i) return ({ "Theramore", "Gadgetzan, Tanaris" })[i] end
  _G.TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or "REACHABLE" end
  _G.C_Map = { GetBestMapForUnit = function() return 1445 end }
  _G.C_TaxiMap = { GetAllTaxiNodes = function()
    return { { slotIndex = 1, nodeID = 10 }, { slotIndex = 2, nodeID = 11 } }
  end }
  _G.C_Timer = { After = function(_, fn) fn() end }
  local ns = { L = { NAV_FLY_TO = "Flieg nach %s" }, E = { NAV_CHANGED = "NAV_CHANGED" } }
  ns.On = function(e, fn) listeners[e] = listeners[e] or {}; table.insert(listeners[e], fn) end
  ns.Fire = function(e) for _, fn in ipairs(listeners[e] or {}) do fn() end end
  ns.W = { Decorate = function() end, Text = frame }
  ns.Theme = { TEX = {}, RGBA = function() return 1, 1, 1, 1 end }
  ns.state = { status = "ok", route = { legs = { { kind = "walk" } } } }
  ns.Navigator = { GetState = function() return ns.state end }
  ns.Adapter = { GetFlyLocation = function() return nil end, GetFlightNames = function() return {} end }
  ns.ViewModel = { TaxiDestination = function(nodes, want)
    for _, n in ipairs(nodes) do
      if n.reachable and want.nodeId and n.id == want.nodeId then return n.slot, "Flieg nach " .. n.name end
    end
  end }
  T.loadAddonFile("RestedUI/UI/TaxiHint.lua", ns)
  ns.TaxiHint:Start()
  local ev = created[#created]
  ns.event = function(e) ev.scripts.OnEvent(ev, e) end
  return ns
end

local function clean() for _, g in ipairs(GLOBALS) do _G[g] = nil end end

local function run(fn) return function() local ok, err = pcall(fn); clean(); if not ok then error(err, 0) end end end

return {
  -- Spieltest Theramore: beim ersten Öffnen trägt RestedXP die Flugpunkte erst ein, RestedUI plant danach neu
  -- („Flieg nach Gadgetzan“) – die Flugkarte blieb leer, erst nach erneutem Öffnen kam der Ring
  ["Flugkarte: Ziel erscheint, sobald die Route nach dem Öffnen den Flug kennt"] = run(function()
    local ns = setup()
    ns.event("TAXIMAP_OPENED")
    T.truthy(not (ns.TaxiHint.frame and ns.TaxiHint.frame:IsShown()), "noch kein Flug in der Route")
    ns.state = { status = "ok", route = { legs = { { kind = "walk" }, { kind = "fly", to = { id = 11 } } } } }
    ns.Fire("NAV_CHANGED")
    T.truthy(ns.TaxiHint.frame and ns.TaxiHint.frame:IsShown(), "nach der Neuplanung markiert")
    T.eq(ns.TaxiHint.frame.point[2], _G.TaxiButton2)
  end),

  ["Flugkarte geschlossen: Neuplanung zeigt keine Markierung"] = run(function()
    local ns = setup()
    ns.event("TAXIMAP_OPENED")
    ns.event("TAXIMAP_CLOSED")
    ns.state = { status = "ok", route = { legs = { { kind = "fly", to = { id = 11 } } } } }
    ns.Fire("NAV_CHANGED")
    T.truthy(not (ns.TaxiHint.frame and ns.TaxiHint.frame:IsShown()))
  end),
}
