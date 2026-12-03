local ADDON, ns = ...

-- Fokus-Balken: Pille oben mittig mit nur der aktuellen Aufgabe.
local FB = {}
ns.FocusBar = FB

local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local HEIGHT = 38
local MAX_CHARS = 48

local function shorten(text)
  -- Farbcodes/Texturen beim Zählen ignorieren wäre aufwendig; wir kürzen nur
  -- reinen Text ohne Escape-Sequenzen hart, sonst lassen wir WoW abschneiden.
  if text:find("|", 1, true) then return text end
  if #text > MAX_CHARS then return text:sub(1, MAX_CHARS - 1) .. "…" end
  return text
end

function FB:Create()
  if self.frame then return self.frame end
  local f = W.Panel(UIParent, Theme.RADIUS.window, "bg", "border", 0.88)
  W.Shadow(f, 14)
  f:SetHeight(HEIGHT)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not ns.db.window.locked then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(1)
    ns.db.focus.point = { p, "UIParent", rp, x, y }
  end)

  f.badge = W.Badge(f)
  f.badge:SetPoint("LEFT", 12, 0)
  f.text = W.Text(f, 13, "semibold", "text")
  f.text:SetPoint("LEFT", f.badge, "RIGHT", 10, 0)
  f.text:SetWordWrap(false)
  f.zone = W.Text(f, 12, "regular", "muted")
  f.zone:SetPoint("LEFT", f.text, "RIGHT", 10, 0)
  f.zone:SetWordWrap(false)

  -- Entfernungs-/Zeit-Abzeichen: Teil 2 befüllt es
  f.dist = W.Panel(f, Theme.RADIUS.button, "gold")
  f.dist:SetHeight(22)
  f.dist:SetPoint("LEFT", f.zone, "RIGHT", 10, 0)
  f.dist.text = W.Text(f.dist, 12, "bold", "onGold")
  f.dist.text:SetPoint("CENTER")
  f.dist:Hide()

  self.frame = f
  self:ApplyPosition()
  ns.On(ns.E.GUIDE_CHANGED, function() FB:Refresh() end)
  ns.On(ns.E.STEP_CHANGED, function() FB:Refresh() end)
  ns.On(ns.E.TASKS_UPDATED, function() FB:Refresh() end)
  -- Guide ein-/ausgeblendet (Minimap-Knopf, /rui): Leiste folgt
  ns.On(ns.E.VISIBILITY_CHANGED, function()
    f:SetShown(ns.FocusShown())
    FB:Refresh()
  end)
  return f
end

function FB:ApplyPosition()
  local p = ns.db.focus.point or ns.DEFAULTS.focus.point
  self.frame:ClearAllPoints()
  self.frame:SetPoint(p[1], UIParent, p[3], p[4], p[5])
end

function FB:ResetPosition()
  ns.db.focus.point = nil
  ns.ApplyDefaults(ns.db, ns.DEFAULTS)
  if self.frame then self:ApplyPosition() end
end

local function zoneName(mapID)
  if not (mapID and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, mapID)
  return ok and info and info.name or nil
end

function FB:Refresh()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  local A = ns.Adapter
  local cur = A:GetCurrentIndex()
  local vm = VM.Build(A:GetGuide(), A:GetActiveSteps(), cur, {})
  local task = vm.main and VM.OpenTasks(vm.main)[1]
  if task then
    f.badge:SetKind(task.icon or task.kind)
    f.badge:Show()
    f.text:SetText(shorten(task.text or ""))
  else
    f.badge:Hide()
    f.text:SetText(vm.state == "ok" and (vm.title or "") or ns.L.NO_GUIDE)
  end
  local loc = vm.main and vm.main.location
  f.zone:SetText(loc and zoneName(loc.mapID) or "")
  local textW = math.min(420, f.text:GetStringWidth() or 0)
  f.text:SetWidth(textW + 2)
  local zoneW = f.zone:GetStringWidth() or 0
  local width = 12 + 30 + textW + (zoneW > 0 and (10 + zoneW) or 0) + 16
  if f.dist:IsShown() then width = width + 10 + f.dist:GetWidth() end
  f:SetWidth(math.max(160, width))
end

function FB:SetEnabled(enabled)
  ns.db.focus.enabled = enabled and true or false
  self:Create()
  self.frame:SetShown(ns.FocusShown())
  if ns.GuideWindow and ns.GuideWindow.frame then
    ns.GuideWindow:SetCollapsed(ns.db.focus.enabled)
    if ns.GuideWindow.UpdateSettings then ns.GuideWindow:UpdateSettings() end
  end
  self:Refresh()
end
