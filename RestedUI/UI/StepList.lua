local ADDON, ns = ...

-- Liste aller sichtbaren Schritte (RestedXPs „Gehe zu Schritt X“ in RestedUI-Optik).
-- Linksklick = Vorschau, Rechtsklick = Menü.
local SL = {}
ns.StepList = SL

local ROW_H, WIDTH, MAX_ROWS = 24, 300, 14
local popup

-- Optik einer Zeile. state aus ns.GuideOpen.StepState; on = Schalter „Offene Schritte zeigen“. Quest-Schritte nach
-- dem Stand aus dem Spiel (erledigt grau mit Haken, offen hell – egal wo du stehst), Schritte ohne Quest-Stand wie
-- bisher nach Position (hinter dir grau). Der aktuelle Schritt ist gold und nie grau.
function SL.RowLook(state, index, cur, on)
  if index == cur then return { color = "gold", alpha = 1, check = on and state == "done" } end
  if on and state == "done" then return { color = "muted", alpha = 0.5, check = true } end
  if on and state == "open" then return { color = "muted", alpha = 1, check = false } end
  return { color = "muted", alpha = index < cur and 0.5 or 1, check = false }
end

function SL.OpenCount(steps, states)
  local n = 0
  for _, s in ipairs(steps or {}) do if states and states[s.index] == "open" then n = n + 1 end end
  return n
end

local function stateOn()
  return not (ns.db and ns.db.window and ns.db.window.stepState == false)
end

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
  b.check = b:CreateTexture(nil, "ARTWORK")
  b.check:SetPoint("RIGHT", -8, 0)
  W.SetIcon(b.check, Theme.Icon("done"), 12)
  b.check:SetVertexColor(Theme.RGBA("turnin"))
  b.check:Hide()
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
      local look = SL.RowLook(p.states and p.states[step.index], step.index, cur, p.states ~= nil)
      b.num:SetTextColor(ns.Theme.RGBA(look.color))
      b:SetAlpha(look.alpha)
      b.check:SetShown(look.check)
      b.text:SetPoint("RIGHT", look.check and -26 or -6, 0)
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
  p.steps = ns.Adapter:GetAllSteps()
  p.states = nil
  if stateOn() and ns.Adapter.GetStepStates then
    local ok, states = pcall(ns.Adapter.GetStepStates, ns.Adapter)
    if ok then p.states = states end
  end
  local open = SL.OpenCount(p.steps, p.states)
  p.title:SetText(open > 0 and (ns.L.STEP_LIST .. " · " .. ns.L.GUIDE_OPEN:format(open)) or ns.L.STEP_LIST)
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
