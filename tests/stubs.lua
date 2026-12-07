-- WoW-/LibStub-Attrappen für Adapter-Tests.
-- local S = dofile("tests/stubs.lua"); local ctl = S.install({ rxp = S.newRXP() })

local S = {}

function S.newFrame(name)
  local f = { _name = name, _alpha = 1, _mouse = true, _wheel = false, _children = {}, _shown = true, hideCalls = 0,
              childCalls = 0 }
  function f:SetAlpha(a) self._alpha = a end
  function f:GetAlpha() return self._alpha end
  function f:EnableMouse(v) self._mouse = v and true or false end
  function f:IsMouseEnabled() return self._mouse end
  function f:EnableMouseWheel(v) self._wheel = v and true or false end
  function f:IsMouseWheelEnabled() return self._wheel end
  function f:GetChildren() self.childCalls = self.childCalls + 1; return unpack(self._children) end
  f._hooks = {}
  local function runHooks(self, script)
    for _, fn in ipairs(self._hooks[script] or {}) do fn(self) end
  end
  function f:HookScript(script, fn)
    self._hooks[script] = self._hooks[script] or {}
    table.insert(self._hooks[script], fn)
  end
  function f:Hide() self.hideCalls = self.hideCalls + 1; self._shown = false; runHooks(self, "OnHide") end
  function f:Show() self._shown = true; runHooks(self, "OnShow") end
  function f:IsShown() return self._shown end
  -- Geometrie (für Andock-Tests)
  f._w, f._h, f._scale, f._level, f.points = 80, 40, 1, 5, {}
  function f:GetWidth() return self._w end
  function f:GetHeight() return self._h end
  function f:SetSize(w, h) self._w, self._h = w, h; runHooks(self, "OnSizeChanged") end
  function f:GetEffectiveScale() return self._scale end
  function f:GetFrameLevel() return self._level end
  function f:SetFrameLevel(l) self._level = l end
  function f:ClearAllPoints() self.points = {} end
  function f:SetPoint(...) table.insert(self.points, { ... }) end
  return f
end

-- RestedXPs AceGUI-Widget „RXPV2MiniFrame“ (Targeting.lua / ActiveItemFrame.lua)
function S.newMiniWindow(name)
  local frame = S.newFrame(name)
  local title = S.newFrame(name .. "_title")
  title.text = { font = nil }
  function title.text:SetFont(path, size) self.font, self.size = path, size; return true end
  function title.text:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
  local w = { frame = frame, title = title, subThemeCalls = 0 }
  function w:UpdateSubTheme() self.subThemeCalls = self.subThemeCalls + 1 end
  return w
end

-- Fake-RestedXP mit allen Feldern, die der Adapter prüft.
-- Guide mit 5 Schritten; Schritt 2 sticky+aktiv, Schritt 3 aktuell+aktiv.
function S.newRXP()
  local calls = { SetStep = {}, NextStep = 0, UpdateMap = 0, LoadGuide = {}, next = 0 }
  local steps = {}
  for i = 1, 5 do
    steps[i] = { index = i, elements = { { tag = "accept", questId = 100 + i, text = "Quest " .. i } } }
  end
  steps[2].sticky = ""
  steps[2].active = true
  steps[3].active = true

  local guide = { key = "G|S|N", name = "32-33 Hillsbrad/Arathi", displayname = nil, group = "RestedXP Alliance 30-40",
                  next = "33-34 Thousand Needles", steps = steps, labels = {} }

  local rxp = { calls = calls, release = "v4.11.40", currentGuide = guide, currentIndex = 3 }
  rxp.GetGuideProgress = function() return rxp.currentIndex end
  rxp.SetStep = function(n) calls.SetStep[#calls.SetStep + 1] = n end
  rxp.NextStep = function() calls.NextStep = calls.NextStep + 1 end
  function rxp:LoadGuide(g) calls.LoadGuide[#calls.LoadGuide + 1] = g end
  rxp.GetGuideTable = function(group, name)
    return rxp.guideTables[group .. "||" .. name]
  end
  rxp.GetGuideName = function(g) return g.displayname or g.name end
  rxp.UpdateMap = function() calls.UpdateMap = calls.UpdateMap + 1 end
  rxp.SetElementComplete = function() end
  rxp.SetElementIncomplete = function() end
  rxp.functions = { next = function() calls.next = calls.next + 1 end }
  rxp.IsGuideActive = function(g) return not g.inactive end
  rxp.icons = {}
  rxp.ReplaceNpcIds = function(s) return s end
  rxp.locale = { Get = function(s) return s end }

  local frame = S.newFrame("RXPFrame")
  local child = S.newFrame("child")
  local grandchild = S.newFrame("grandchild")
  grandchild._mouse = false
  child._children = { grandchild }
  -- ScrollFrame aus UIPanelScrollFrameTemplate: Mausrad aktiv
  local scroll = S.newFrame("scroll")
  scroll._wheel = true
  local current = S.newFrame("CurrentStepFrame")
  current.UpdateText = function() end
  local elementFrame = S.newFrame("elementFrame")
  current._children = { elementFrame }
  frame._children = { child, scroll, current }
  frame.activeSteps = { steps[3], steps[2] }
  frame.CurrentStepFrame = current
  rxp.RXPFrame = frame
  rxp.settings = { profile = {} }

  rxp.guideTables = {
    ["RestedXP Alliance 30-40||32-33 Hillsbrad/Arathi"] = { key = "G|S|N", name = "32-33 Hillsbrad/Arathi", subgroup = "30-40" },
    ["RestedXP Alliance 30-40||Old"] = { name = "Old", inactive = true },
  }
  -- Form wie GuideLoader.lua:196: {name = ..., group = ...}
  rxp.guideTables["+Farm||Gold"] = { name = "Gold" }
  rxp.guideList = {
    ["RestedXP Alliance 30-40"] = {
      weight_ = 3,
      names_ = { { name = "32-33 Hillsbrad/Arathi", group = "RestedXP Alliance 30-40" },
                 { name = "Old", group = "RestedXP Alliance 30-40" } },
    },
    ["+Farm"] = { names_ = { { name = "Gold", group = "+Farm" } } },
  }
  return rxp
end

-- Installiert Globals. Liefert Steuerobjekt.
function S.install(opts)
  local ctl = { hooks = 0, timers = {}, messages = {}, printed = {} }
  local rxp = opts.rxp

  local aceEvent = {}
  ctl.events = {}
  function aceEvent:Embed(target)
    -- wie CallbackHandler: pro Objekt und Name genau ein Empfänger, eine zweite Anmeldung ersetzt die erste
    function target:RegisterMessage(msg, fn)
      ctl.messages[msg] = ctl.messages[msg] or {}
      ctl.messages[msg][self] = fn
    end
    function target:RegisterEvent(ev, fn)
      ctl.events[ev] = ctl.events[ev] or {}
      ctl.events[ev][self] = fn
    end
    return target
  end

  function ctl.fireEvent(ev, ...)
    for _, fn in pairs(ctl.events[ev] or {}) do fn(ev, ...) end
  end

  ctl.combat = false
  _G.InCombatLockdown = function() return ctl.combat end

  _G.LibStub = function(name, silent)
    if name == "AceAddon-3.0" then
      return { GetAddon = function(_, n, s) if n == "RXPGuides" then return rxp end end }
    elseif name == "AceEvent-3.0" then
      if opts.noAceEvent then return nil end
      return aceEvent
    elseif opts.libs and opts.libs[name] then
      return opts.libs[name]
    end
  end

  _G.hooksecurefunc = function(tbl, key, fn)
    ctl.hooks = ctl.hooks + 1
    local orig = tbl[key]
    tbl[key] = function(...)
      local r = { orig(...) }
      fn(...)
      return unpack(r)
    end
  end

  _G.C_Timer = { After = function(_, fn) table.insert(ctl.timers, fn) end }

  function ctl.flush()
    local list = ctl.timers
    ctl.timers = {}
    for _, fn in ipairs(list) do fn() end
  end

  function ctl.send(msg, ...)
    for _, fn in pairs(ctl.messages[msg] or {}) do fn(msg, ...) end
  end

  return ctl
end

function S.uninstall()
  _G.LibStub, _G.hooksecurefunc, _G.C_Timer, _G.InCombatLockdown = nil, nil, nil, nil
end

-- RestedXP mit beiden Mini-Rahmen und V2-Hintergrund-Funktion
function S.newRXPWithDock()
  local rxp = S.newRXP()
  rxp.targeting = { activeTargetWindow = S.newMiniWindow("targets") }
  rxp.activeItemWindow = S.newMiniWindow("items")
  rxp.backdropCalls = {}
  rxp.ui = { v2 = {} }
  function rxp.ui.v2:SetFrameBackdropShown(frame, shown)
    table.insert(rxp.backdropCalls, { frame = frame, shown = shown })
  end
  return rxp
end

-- RestedXP mit Navigationsdaten (Pfeil, Wegpunkte, Flugdaten)
function S.newRXPWithNav()
  local rxp = S.newRXP()
  local af = S.newFrame("RXPG_ARROW")
  af.element = { wx = 100, wy = 200, instance = 0, zone = 1437, x = 50, y = 60, text = "Vincent", radius = 5,
                 step = { index = 3, active = true } }
  rxp.arrowFrame = af
  rxp.activeWaypoints = {
    af.element,
    { wx = 150, wy = 250, instance = 0, zone = 1437, x = 55, y = 65, step = { index = 4 } },
    { wx = 1, wy = 1, instance = 0, zone = 1437, x = 1, y = 1, hidden = true, step = { index = 3, active = true } },
  }
  -- Form wie DB/forever/db.lua:1663ff (benannte Felder, UnitPosition-Reihenfolge: wx = HBD-y)
  rxp.taxiPos = { [0] = {
    [2] = { wx = 489.7, wy = -8840.56, flag = 1 },   -- Allianz
    [5] = { wx = 100, wy = 200, flag = 2 },          -- Horde
    [7] = { wx = 300, wy = 400, flag = 3 },          -- beide
  } }
  rxp.FPDB = { Alliance = {
    [2] = { name = "Stormwind, Elwynn", [7] = 120 },
    [7] = { name = "Menethil Harbor, Wetlands", [2] = 125 },
  } }
  _G.RXPCData = { flightPaths = { [2] = "Stormwind" }, stepSkip = {} }
  _G.UnitFactionGroup = function() return "Alliance" end
  rxp.updateMapCalls = 0
  rxp.UpdateMap = function() rxp.updateMapCalls = rxp.updateMapCalls + 1 end
  return rxp
end

-- Fake HereBeDragons-Pins-2.0 (zählt Entfernungen je ref)
function S.newPins()
  local pins = { removedWorld = {}, removedMini = {} }
  function pins:RemoveAllWorldMapIcons(ref) table.insert(self.removedWorld, ref) end
  function pins:RemoveAllMinimapIcons(ref) table.insert(self.removedMini, ref) end
  return pins
end

-- letzter SetFrameBackdropShown-Aufruf für einen Frame
function S.lastBackdrop(rxp, frame)
  local last
  for _, c in ipairs(rxp.backdropCalls) do if c.frame == frame then last = c.shown end end
  return last
end

-- Lädt Locale, Core, Mapping, RXP-Adapter in ein frisches ns.
function S.loadAdapter()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Profiles.lua", ns)
  T.loadAddonFile("RestedUI/Adapter/Mapping.lua", ns)
  T.loadAddonFile("RestedUI/Adapter/RXP.lua", ns)
  return ns
end

return S
