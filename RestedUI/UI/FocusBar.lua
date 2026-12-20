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
  local f = W.Panel(UIParent, Theme.RADIUS.window, "bg", "border")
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
    elseif button == "RightButton" and ns.db.focus.rightClick ~= false then
      -- das Zahnrad ist mit dem Fenster weg (Nutzer); wie Rechtsklick auf RestedXPs Titelleiste
      if GameTooltip then GameTooltip:Hide() end
      if ns.GuideWindow then ns.GuideWindow:OpenSettings(self) end
    end
  end)
  f:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(ns.db.focus.rightClick ~= false and ns.L.FOCUS_CLICKS or ns.L.FOCUS_CLICK, 1, 1, 1)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(1)
    local s = self:GetScale()
    ns.db.focus.point = { p, "UIParent", rp, x * s, y * s }
  end)

  f.badge = W.Badge(f)
  f.badge:SetPoint("LEFT", 12, 0)
  f.text = W.Text(f, 13, "semibold", "text")
  f.text:SetPoint("LEFT", f.badge, "RIGHT", 10, 0)
  f.text:SetWordWrap(false)

  self.frame = f
  self:ApplyOpacity()
  self:ApplyScale()
  local refresh = ns.Coalesce(function() FB:Refresh() end)
  for _, e in ipairs({ "GUIDE_CHANGED", "STEP_CHANGED", "TASKS_UPDATED" }) do ns.On(ns.E[e], refresh) end
  -- Deckkraft und Schrift wie das Guide-Fenster (CurseForge, cralor); größere Schrift braucht mehr Breite
  ns.On(ns.E.APPEARANCE_CHANGED, function()
    FB:ApplyOpacity()
    FB:Refresh()
  end)
  -- Guide ein-/ausgeblendet (Minimap-Knopf, /rui): Leiste folgt
  ns.On(ns.E.VISIBILITY_CHANGED, function()
    f:SetShown(ns.FocusShown())
    FB:Refresh()
  end)
  return f
end

function FB:ApplyOpacity()
  local f, a = self.frame, math.max(0.2, ns.db.window.bgAlpha or 1)
  f:SetFill("bg", a)
  f:SetBorder("border", a)
  if f._shadow then f._shadow:SetAlpha(0.45 * a) end
end

-- Größe wie das Guide-Fenster (Regler „Skalierung“, Profilwechsel)
function FB:ApplyScale()
  if not self.frame then return end
  self.frame:SetScale(ns.db.window.scale or 1)
  self:ApplyPosition()
end

-- Gespeichert ist der Versatz in Einheiten von UIParent, SetPoint zählt in denen der Leiste: so bleibt sie
-- bei jeder Skalierung an ihrem Platz
function FB:ApplyPosition()
  local p = ns.db.focus.point or ns.DEFAULTS.focus.point
  local s = self.frame:GetScale()
  self.frame:ClearAllPoints()
  self.frame:SetPoint(p[1], UIParent, p[3], p[4] / s, p[5] / s)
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
  f.text:SetWidth(0) -- sonst misst WoW höchstens die alte Breite
  local textW = math.min(420 * W.LayoutScale(), f.text:GetStringWidth() or 0)
  f.text:SetWidth(textW + 2)
  f:SetWidth(math.max(160, 12 + 30 + textW + 16))
end

function FB:SetEnabled(enabled)
  local was = ns.db.focus.enabled and true or false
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
  if was ~= ns.db.focus.enabled then
    -- Menüs hingen am Fenster bzw. an der Leiste: Guide-Auswahl zu; Einstellungen beim Wechsel in den Fokus zu
    -- (Spieltest: blieben allein stehen), beim Verlassen ans Guide-Fenster
    if ns.GuideMenu then ns.GuideMenu:Close() end
    local p = GW and GW.settings
    if p and p:IsShown() then
      if ns.db.focus.enabled then p:Hide() else GW:DockSettings() end
    end
  end
  self:Refresh()
end
