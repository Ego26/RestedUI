-- Ruhestein am Pfeil anklicken (wie Zygors Item-Knöpfe): ein sicherer Knopf über dem Symbol benutzt
-- den Ruhestein. Sichere Knöpfe darf man im Kampf nicht zeigen/verschieben → außerhalb setzen,
-- zu Kampfbeginn lösen (der Ruhestein geht im Kampf ohnehin nicht).
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/UI/HearthButton.lua", ns)
  return ns.HearthButton
end

local function fakeFrame(name)
  local o = { attrs = {}, shown = false, name = name, points = 0 }
  setmetatable(o, { __index = function(_, k)
    if k:find("^Get") then return function() return 0 end end
    if k:find("^Create") then return function() return fakeFrame() end end
    return function() end
  end })
  o.SetAttribute = function(self, k, v) self.attrs[k] = v end
  o.Show = function(self) self.shown = true end
  o.Hide = function(self) self.shown = false end
  o.SetAllPoints = function(self, a) self.anchor = a end
  o.ClearAllPoints = function(self) self.anchor = nil end
  return o
end

local function withGame(combat, fn)
  local made = {}
  local old = { CreateFrame = _G.CreateFrame, UIParent = _G.UIParent, InCombatLockdown = _G.InCombatLockdown }
  _G.CreateFrame = function(_, name, _, template)
    local o = fakeFrame(name); o.template = template; made[#made + 1] = o; return o
  end
  _G.UIParent = fakeFrame()
  _G.InCombatLockdown = function() return combat.on end
  local ok, err = pcall(fn, made)
  for k, v in pairs(old) do _G[k] = v end
  T.truthy(ok, tostring(err))
end

return {
  ["Knopf über dem Symbol benutzt den Ruhestein"] = function()
    local HB = load()
    withGame({ on = false }, function()
      local icon = fakeFrame()
      HB:Set(icon)
      local b = HB.button
      T.eq(b.template, "SecureActionButtonTemplate")
      T.eq(b.attrs.type, "item")
      T.eq(b.attrs.item, "item:6948")
      T.eq(b.anchor, icon)
      T.eq(b.shown, true)
      HB:Set(nil)
      T.eq(b.shown, false, "kein Ruhestein-Modus: Knopf weg")
    end)
  end,

  ["Im Kampf nichts anfassen, danach nachholen"] = function()
    local HB = load()
    local combat = { on = true }
    withGame(combat, function()
      local icon = fakeFrame()
      HB:Set(icon)
      T.eq(HB.button, nil, "im Kampf keinen sicheren Knopf anlegen")
      T.eq(HB.pending, true)
      combat.on = false
      HB:Resume()
      T.eq(HB.button.shown, true)
      T.eq(HB.button.anchor, icon)
    end)
  end,

  ["Kampfbeginn: Knopf lösen und verstecken"] = function()
    local HB = load()
    withGame({ on = false }, function()
      local icon = fakeFrame()
      HB:Set(icon)
      HB:Detach()
      T.eq(HB.button.shown, false)
      T.eq(rawget(HB.button, "anchor"), nil, "kein Anker am Pfeil: der Pfeil bleibt im Kampf frei beweglich")
      T.eq(HB.pending, true)
    end)
  end,

  -- Spieltest: „Cannot anchor protected frames to regions“ ließ den ganzen Pfeil scheitern
  -- (Rückfall auf RestedXPs Pfeil). Ein Fehler am Knopf darf den Pfeil nie mitreißen.
  ["Spiel verweigert den Anker: kein Fehler nach außen, Knopf bleibt versteckt"] = function()
    local HB = load()
    withGame({ on = false }, function()
      local reported
      local oldR = HB.report
      HB.report = function(e) reported = e end
      local icon = fakeFrame()
      HB:Set(icon)
      HB.button.SetAllPoints = function() error("Cannot anchor protected frames to regions") end
      HB:Set(nil); HB:Set(fakeFrame())
      T.eq(HB.button.shown, false)
      T.truthy(reported and reported:find("Cannot anchor"), "Fehler gemeldet, nicht geworfen")
      HB.report = oldR
    end)
  end,
}
