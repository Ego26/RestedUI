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
  function f:Hide() self.hideCalls = self.hideCalls + 1; self._shown = false end
  function f:Show() self._shown = true end
  function f:IsShown() return self._shown end
  return f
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
    ["RestedXP Alliance 30-40||32-33 Hillsbrad/Arathi"] = { name = "32-33 Hillsbrad/Arathi", subgroup = "30-40" },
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
  function aceEvent:Embed(target)
    function target:RegisterMessage(msg, fn)
      ctl.messages[msg] = ctl.messages[msg] or {}
      table.insert(ctl.messages[msg], fn)
    end
    return target
  end

  _G.LibStub = function(name, silent)
    if name == "AceAddon-3.0" then
      return { GetAddon = function(_, n, s) if n == "RXPGuides" then return rxp end end }
    elseif name == "AceEvent-3.0" then
      if opts.noAceEvent then return nil end
      return aceEvent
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
    for _, fn in ipairs(ctl.messages[msg] or {}) do fn(msg, ...) end
  end

  return ctl
end

function S.uninstall()
  _G.LibStub, _G.hooksecurefunc, _G.C_Timer = nil, nil, nil
end

-- Lädt Locale, Core, Mapping, RXP-Adapter in ein frisches ns.
function S.loadAdapter()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Adapter/Mapping.lua", ns)
  T.loadAddonFile("RestedUI/Adapter/RXP.lua", ns)
  return ns
end

return S
