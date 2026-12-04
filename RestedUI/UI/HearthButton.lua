local ADDON, ns = ...

-- Ruhestein am Pfeil anklicken (wie Zygors Item-Knöpfe): ein sicherer Knopf liegt über dem
-- Ruhestein-Symbol und benutzt den Ruhestein. Sichere Knöpfe darf man im Kampf weder zeigen noch
-- verschieben; der Knopf hängt deshalb an UIParent, wird außerhalb des Kampfes über das Symbol gelegt
-- und zu Kampfbeginn gelöst (der Ruhestein geht im Kampf ohnehin nicht).
local HB = {}
ns.HearthButton = HB

HB.ITEM = "item:6948"
HB.report = function(err) if ns.ReportError then ns.ReportError(err) end end

local function inCombat() return InCombatLockdown and InCombatLockdown() end

local function create()
  local b = CreateFrame("Button", "RestedUIHearthButton", UIParent, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp", "AnyDown") -- wie der Stern: beachtet „Aktion bei Tastendruck“
  b:SetAttribute("type", "item")
  b:SetAttribute("item", HB.ITEM)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(20)
  b:RegisterForDrag("LeftButton")
  b:HookScript("OnDragStart", function() if HB.onDragStart then HB.onDragStart() end end)
  b:HookScript("OnDragStop", function() if HB.onDragStop then HB.onDragStop() end end)
  b:HookScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(ns.L.NAV_HEARTH_CLICK, 1, 1, 1, 1, true)
    local home = GetBindLocation and GetBindLocation()
    if home and home ~= "" then GameTooltip:AddLine(home, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:Hide()
  return b
end

-- anchor = Symbol, über das der Knopf soll; nil = kein Ruhestein-Modus
function HB:Set(anchor)
  if anchor == self.anchor and not self.pending then return end
  self.anchor = anchor
  if inCombat() then
    self.pending = true
    return
  end
  self:Apply()
end

function HB:Apply()
  self.pending = false
  local anchor = self.anchor
  if not anchor then
    if self.button then self.button:Hide() end
    return
  end
  self.button = self.button or create()
  local b = self.button
  -- Das Spiel verweigert Anker an Grafiken („Cannot anchor protected frames to regions“, Spieltest):
  -- dann nur melden und ohne Knopf weiter – der Pfeil selbst darf daran nie scheitern
  local ok, err = pcall(function()
    b:ClearAllPoints()
    b:SetAllPoints(anchor)
  end)
  if not ok then
    b:Hide()
    pcall(b.ClearAllPoints, b)
    if HB.report then HB.report(err) end
    return
  end
  b:Show()
end

-- Kampfbeginn (PLAYER_REGEN_DISABLED, noch erlaubt): Knopf verstecken und vom Pfeil lösen
function HB:Detach()
  local b = self.button
  if b then
    b:Hide()
    b:ClearAllPoints()
  end
  self.pending = true
end

-- Kampfende: gewünschten Zustand herstellen
function HB:Resume()
  if self.pending and not inCombat() then self:Apply() end
end

function HB:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_REGEN_DISABLED")
  ev:RegisterEvent("PLAYER_REGEN_ENABLED")
  ev:SetScript("OnEvent", function(_, event)
    local ok, err
    if event == "PLAYER_REGEN_DISABLED" then ok, err = pcall(HB.Detach, HB)
    else ok, err = pcall(HB.Resume, HB) end
    if not ok and ns.ReportError then ns.ReportError(err) end
  end)
end
