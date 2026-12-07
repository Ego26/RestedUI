local ADDON, ns = ...

-- Liste aller sichtbaren Schritte (RestedXPs „Gehe zu Schritt X“ in RestedUI-Optik).
-- Linksklick = Vorschau, Rechtsklick = Menü.
local SL = {}
ns.StepList = SL

local ROW_H, WIDTH, MAX_ROWS = 24, 300, 14
local popup

local function getPopup()
  if popup then return popup end
  local W, Theme = ns.W, ns.Theme
  popup = W.Panel(UIParent, Theme.RADIUS.card, "card", "border")
  W.Shadow(popup, 10)
  popup:SetFrameStrata("DIALOG")
  popup:SetClampedToScreen(true)
  popup:SetWidth(WIDTH)
  popup:EnableMouse(true)
  popup:EnableMouseWheel(true)
  popup.rows, popup.offset, popup.steps = {}, 0, {}
  popup.title = W.Text(popup, 10.5, "semibold", "headingMuted")
  popup.title:SetPoint("TOPLEFT", 14, -10)
  popup:SetScript("OnMouseWheel", function(self, delta)
    local maxOff = math.max(0, #self.steps - MAX_ROWS)
    self.offset = math.max(0, math.min(maxOff, self.offset - delta * 3))
    SL:Render()
  end)
  _G.RestedUIStepList = popup
  tinsert(UISpecialFrames, "RestedUIStepList")
  popup:Hide()
  return popup
end

local function getRow(p, i)
  local b = p.rows[i]
  if b then return b end
  local W, Theme = ns.W, ns.Theme
  b = CreateFrame("Button", nil, p)
  b:SetHeight(ROW_H)
  b:SetPoint("TOPLEFT", 6, -28 - (i - 1) * ROW_H)
  b:SetPoint("TOPRIGHT", -6, -28 - (i - 1) * ROW_H) -- nicht „RIGHT“: das setzt auch die senkrechte Mitte
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints()
  b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
  b.hl:SetVertexColor(Theme.RGBA("gold", 0.10))
  b.num = W.Text(b, 11, "semibold", "muted")
  b.num:SetPoint("LEFT", 6, 0)
  b.num:SetWidth(26)
  b.num:SetJustifyH("RIGHT")
  b.text = W.Text(b, 12, "regular", "text")
  b.text:SetPoint("LEFT", 40, 0)
  b.text:SetPoint("RIGHT", -6, 0)
  b.text:SetWordWrap(false)
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      if ns.ContextMenu then ns.ContextMenu:Open({ stepIndex = self.step.index }) end
    else
      p:Hide()
      if ns.GuideWindow then ns.GuideWindow:ShowPreview(self.step.index) end
    end
  end)
  p.rows[i] = b
  return b
end

function SL:Render()
  local p = popup
  if not p then return end
  local cur = ns.Adapter:GetCurrentIndex() or 0
  local count = math.min(#p.steps, MAX_ROWS)
  for i = 1, math.max(count, #p.rows) do
    local b = getRow(p, i)
    local step = p.steps[i + p.offset]
    if i <= count and step then
      b.step = step
      local t = step.tasks[1]
      b.num:SetText(step.index)
      b.text:SetText(t and t.text or (step.title or ""))
      local isCur = step.index == cur
      b.num:SetTextColor(ns.Theme.RGBA(isCur and "gold" or "muted"))
      b:SetAlpha(step.index < cur and 0.5 or 1) -- erledigt = vor dem aktuellen
      b:Show()
    else
      b:Hide()
    end
  end
  p:SetHeight(34 + math.max(1, count) * ROW_H)
end

function SL:Toggle(anchor)
  local p = getPopup()
  if p:IsShown() then p:Hide(); return end
  p.title:SetText(ns.L.STEP_LIST)
  p.steps = ns.Adapter:GetAllSteps()
  -- aktuellen Schritt in die Mitte scrollen
  local cur = ns.Adapter:GetCurrentIndex() or 0
  local pos = 1
  for i, s in ipairs(p.steps) do if s.index <= cur then pos = i end end
  p.offset = math.max(0, math.min(#p.steps - MAX_ROWS, pos - math.floor(MAX_ROWS / 2)))
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
  self:Render()
  p:Show()
end
