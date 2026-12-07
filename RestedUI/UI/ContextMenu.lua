local ADDON, ns = ...

-- Rechtsklick-Menü für Schritte und Aufgaben (RestedXPs Menü + Zygors Ideen).
local CM = {}
ns.ContextMenu = CM

-- Reine Liste der Einträge. ctx = { stepIndex, isCurrent, task, can = {reload, options, feedback} }
function CM.Items(ctx)
  local L, can = ns.L, ctx.can or {}
  local items = {}
  local function add(key, text) items[#items + 1] = { key = key, text = text } end
  if ctx.isCurrent then
    add("skipStep", L.MENU_SKIP_STEP)
    add("completeStep", L.MENU_COMPLETE_STEP)
  else
    add("goto", string.format(L.MENU_GOTO, ctx.stepIndex))
  end
  local task = ctx.task
  if task and not task.info then
    -- „Als erledigt markieren“ wie bei Zygor
    if not (task.completed or task.skipped) then add("completeTask", L.MENU_COMPLETE_TASK) end
    if task.skipped then add("unskipTask", L.MENU_UNSKIP_TASK) else add("skipTask", L.MENU_SKIP_TASK) end
  end
  if can.reload then add("reload", L.MENU_RELOAD) end
  add("otherGuide", L.MENU_OTHER_GUIDE)
  if can.options then add("options", L.MENU_OPTIONS) end
  if can.feedback then add("feedback", string.format(L.MENU_FEEDBACK, ctx.stepIndex)) end
  return items
end

local ACTIONS = {
  ["goto"] = function(ctx) ns.JumpToStep(ctx.stepIndex); if ns.GuideWindow then ns.GuideWindow:ExitPreview() end end,
  skipStep = function() ns.Adapter:NextStep() end,
  completeStep = function(ctx) ns.Adapter:CompleteStep(ctx.stepIndex) end,
  completeTask = function(ctx) ns.Adapter:CompleteTask(ctx.task) end,
  skipTask = function(ctx) ns.Adapter:SetTaskSkipped(ctx.task, true) end,
  unskipTask = function(ctx) ns.Adapter:SetTaskSkipped(ctx.task, false) end,
  reload = function() ns.Adapter:ReloadGuide() end,
  otherGuide = function() if ns.GuideMenu and ns.GuideWindow then ns.GuideMenu:Open(ns.GuideWindow.titleButton) end end,
  options = function() ns.Adapter:OpenOptions() end,
  feedback = function(ctx) ns.Adapter:OpenFeedback(ctx.stepIndex) end,
}

-- Popup ------------------------------------------------------------------------
local ROW_H, WIDTH = 26, 220
local popup

local function getPopup()
  if popup then return popup end
  local W, Theme = ns.W, ns.Theme
  popup = W.Panel(UIParent, Theme.RADIUS.card, "card", "border")
  W.Shadow(popup, 10)
  popup:SetFrameStrata("FULLSCREEN_DIALOG")
  popup:SetClampedToScreen(true)
  popup:SetWidth(WIDTH)
  popup:EnableMouse(true)
  popup.rows = {}
  _G.RestedUIContextMenu = popup
  tinsert(UISpecialFrames, "RestedUIContextMenu")
  -- Klick daneben schließt (Spieltest); wie das Einstellungs-Popover
  pcall(popup.RegisterEvent, popup, "GLOBAL_MOUSE_DOWN")
  popup:SetScript("OnEvent", function(self)
    -- Methode statt globalem MouseIsOver (gibt es im Forever-Client nicht mehr)
    if self:IsShown() and not self:IsMouseOver() then self:Hide() end
  end)
  popup:Hide()
  return popup
end

local function getRow(p, i)
  local b = p.rows[i]
  if b then return b end
  local W, Theme = ns.W, ns.Theme
  b = CreateFrame("Button", nil, p)
  b:SetHeight(ROW_H)
  b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW_H)
  b:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * ROW_H) -- nicht „RIGHT“: das setzt auch die senkrechte Mitte
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints()
  b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
  b.hl:SetVertexColor(Theme.RGBA("gold", 0.10))
  b.text = W.Text(b, 12, "regular", "text")
  b.text:SetPoint("LEFT", 8, 0)
  b.text:SetPoint("RIGHT", -8, 0)
  b.text:SetWordWrap(false)
  b:SetScript("OnClick", function(self)
    p:Hide()
    if self.item.fn then return self.item.fn() end -- OpenChoices
    local fn = ACTIONS[self.item.key]
    if fn then fn(p.ctx) end
  end)
  p.rows[i] = b
  return b
end

function CM:Close()
  if popup then popup:Hide() end
end

-- Öffnet das Menü am Mauszeiger. ctx.isCurrent/ctx.can ergänzt CM selbst.
function CM:Open(ctx)
  local A = ns.Adapter
  ctx.isCurrent = ctx.stepIndex == A:GetCurrentIndex()
  ctx.can = { reload = A:Can("reload"), options = A:Can("options"), feedback = A:Can("feedback") }
  CM:ShowItems(ctx, CM.Items(ctx))
end

-- Auswahlliste am Mauszeiger (z. B. Schritte eines zusammengelegten Kartenpunkts): items { { text, fn } }
function CM:OpenChoices(items)
  CM:ShowItems(nil, items)
end

function CM:ShowItems(ctx, items)
  local p = getPopup()
  p.ctx = ctx
  for i = 1, math.max(#items, #p.rows) do
    local b = getRow(p, i)
    if items[i] then
      b.item = items[i]
      b.text:SetText(items[i].text)
      b:Show()
    else
      b:Hide()
    end
  end
  p:SetHeight(12 + #items * ROW_H)
  local x, y = GetCursorPosition()
  local s = UIParent:GetEffectiveScale()
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
  p:Show()
end
