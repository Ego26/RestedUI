local ADDON, ns = ...

-- Fokus-Balken: Pille oben mittig mit nur der aktuellen Aufgabe. Im Fokus ist das Guide-Fenster weg und
-- der Pfeil wiederholt die Aufgabe nicht (Nutzer-Kommentar: alles stand doppelt da); Klick → Fenster zurück
local FB = {}
ns.FocusBar = FB

local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local HEIGHT = 38
local MAX_CHARS = 48

local function shorten(text)
  -- Farbcodes/Texturen beim Zählen ignorieren wäre aufwendig; wir kürzen nur
  -- reinen Text ohne Escape-Sequenzen hart, sonst lassen wir WoW abschneiden.
  if text:find("|", 1, true) then return text end
  -- nach Zeichen, nicht nach Bytes (ein zerteiltes „ü“ wäre ein Kästchen); „...“ wie WoW selbst
  -- beim Abschneiden, das „…“ fehlt vielen fremden Schriften
  local chars = {}
  for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
  if #chars > MAX_CHARS then return table.concat(chars, "", 1, MAX_CHARS - 1) .. "..." end
  return text
end
FB.Shorten = shorten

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
  f:SetScript("OnDragStart", function(self)
    if not ns.db.window.locked then self.dragged = true; self:StartMoving() end
  end)
  f:SetScript("OnMouseUp", function(self, button)
    if self.dragged then self.dragged = false; return end
    if button == "LeftButton" then
      if GameTooltip then GameTooltip:Hide() end
      FB:SetEnabled(false)
    end
  end)
  f:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(ns.L.FOCUS_CLICK, 1, 1, 1)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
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

function FB:Refresh()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  local A = ns.Adapter
  local cur = A:GetCurrentIndex()
  local vm = VM.Build(A:GetGuide(), A:GetActiveSteps(), cur, {})
  local task = vm.main and VM.OpenTasks(vm.main)[1]
  self.taskText = task and task.text or nil -- der Pfeil wiederholt sie im Fokus nicht
  if task then
    f.badge:SetKind(task.icon or task.kind)
    f.badge:Show()
    f.text:SetText(shorten(task.text or ""))
  else
    f.badge:Hide()
    f.text:SetText(vm.state == "ok" and (vm.title or "") or ns.L.NO_GUIDE)
  end
  -- ohne Zone (steht schon im Guide-Titel und auf der Karte)
  local textW = math.min(420, f.text:GetStringWidth() or 0)
  f.text:SetWidth(textW + 2)
  f:SetWidth(math.max(160, 12 + 30 + textW + 16))
end

function FB:SetEnabled(enabled)
  ns.db.focus.enabled = enabled and true or false
  local w = ns.db.window
  w.view, w.lastView = ns.ViewOnFocus(ns.db.focus.enabled, w.view, w.lastView)
  self:Create()
  self.frame:SetShown(ns.FocusShown())
  local GW = ns.GuideWindow
  if GW and GW.frame then
    GW.frame:SetShown(ns.WindowShown())
    -- früher klappte der Fokus das Fenster ein: beim Verlassen wieder ausgeklappt zeigen
    if not ns.db.focus.enabled then GW:SetCollapsed(false) end
    if GW.UpdateSettings then GW:UpdateSettings() end
  end
  self:Refresh()
end
