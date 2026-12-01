local ADDON, ns = ...

-- Guide-Check beim Laden: fehlende Quests (mit Bewertung) und Quests im Log, die kein
-- registrierter Guide braucht (Abbrechen nur per Klick mit Bestätigung).
local GC = {}
ns.GuideCheck = GC

-- Reine Zusammenfassung. missing = { {name, worth} }, logQuests = { {id, title} },
-- usedSet = Quest-IDs aller Guides, scanComplete = alle Guides lesbar?
function GC.Summarize(missing, logQuests, usedSet, scanComplete)
  local L = ns.L
  local s = { missing = missing or {}, unused = {} }
  local worth = 0
  for _, m in ipairs(s.missing) do if m.worth then worth = worth + 1 end end
  if #s.missing > 0 then s.missingText = string.format(L.CHECK_MISSING, #s.missing, worth) end
  if scanComplete then
    for _, q in ipairs(logQuests or {}) do
      if not usedSet[q.id] then s.unused[#s.unused + 1] = q end
    end
    if #s.unused > 0 then s.unusedText = string.format(L.CHECK_UNUSED, #s.unused) end
  else
    s.note = L.CHECK_SCAN_INCOMPLETE
  end
  s.empty = #s.missing == 0 and #s.unused == 0
  return s
end

-- Popup -------------------------------------------------------------------------
local ROW_H, WIDTH, MAX_ROWS = 24, 360, 8
local shownFor = {}

local function makePopup()
  local W, Theme = ns.W, ns.Theme
  local p = W.Panel(UIParent, Theme.RADIUS.window, "bg", "border")
  W.Shadow(p, 18)
  p:SetFrameStrata("DIALOG")
  p:SetWidth(WIDTH)
  p:SetPoint("CENTER", 0, 120)
  p:SetClampedToScreen(true)
  p:EnableMouse(true)
  p:SetMovable(true)
  p:RegisterForDrag("LeftButton")
  p:SetScript("OnDragStart", p.StartMoving)
  p:SetScript("OnDragStop", p.StopMovingOrSizing)
  p.title = W.Text(p, 14, "semibold", "text")
  p.title:SetPoint("TOPLEFT", 16, -14)
  p.body = W.Text(p, 12, "regular", "muted")
  p.body:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -8)
  p.body:SetWidth(WIDTH - 32)
  p.rows = {}
  p.close = W.Button(p, ns.L.CHECK_CLOSE, "secondary", function() p:Hide() end)
  p.close:SetSize(110, 26)
  p.close:SetPoint("BOTTOMRIGHT", -12, 12)
  _G.RestedUIGuideCheck = p
  tinsert(UISpecialFrames, "RestedUIGuideCheck")
  StaticPopupDialogs["RESTEDUI_ABANDON"] = {
    text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, data) ns.QuestState:Abandon(data) end,
  }
  p:Hide()
  return p
end

local function row(p, i)
  local W = ns.W
  local r = p.rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, p)
  r:SetHeight(ROW_H)
  r.text = W.Text(r, 12, "regular", "text")
  r.text:SetPoint("LEFT", 0, 0)
  r.text:SetPoint("RIGHT", -96, 0)
  r.text:SetWordWrap(false)
  r.button = W.Button(r, ns.L.CHECK_ABANDON, "secondary", function(btn)
    local q = btn:GetParent().quest
    if q then
      StaticPopup_Show("RESTEDUI_ABANDON", string.format(ns.L.CHECK_ABANDON_CONFIRM, q.title or "?"), nil, q.id)
    end
  end)
  r.button:SetSize(88, 22)
  r.button:SetPoint("RIGHT", 0, 0)
  p.rows[i] = r
  return r
end

function GC:Show(summary)
  self.popup = self.popup or makePopup()
  local p = self.popup
  p.title:SetText(ns.L.CHECK_TITLE)
  local lines = {}
  if summary.missingText then
    lines[#lines + 1] = summary.missingText
    for i = 1, math.min(#summary.missing, MAX_ROWS) do
      local m = summary.missing[i]
      lines[#lines + 1] = "  • " .. m.name .. (m.worth and "" or "  (–)")
    end
  end
  if summary.unusedText then lines[#lines + 1] = summary.unusedText end
  if summary.note then lines[#lines + 1] = summary.note end
  p.body:SetText(table.concat(lines, "\n"))
  local y = 14 + 22 + (p.body:GetStringHeight() or 0) + 12
  for i = 1, math.max(#p.rows, math.min(#summary.unused, MAX_ROWS)) do
    local r = row(p, i)
    local q = summary.unused[i]
    if q and i <= MAX_ROWS then
      r.quest = q
      r.text:SetText(q.title or tostring(q.id))
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 16, -y)
      r:SetPoint("RIGHT", -16, 0)
      r:Show()
      y = y + ROW_H
    else
      r:Hide()
    end
  end
  p:SetHeight(y + 50)
  p:Show()
end

-- Nach dem Laden eines Guides: einmal je Guide-Schlüssel und Sitzung
function GC:CheckGuide()
  if not (ns.db.quest.enabled and ns.db.quest.guideCheck and ns.QuestService and ns.QuestService.deps) then return end
  local key = ns.Adapter:GetGuideKey()
  if not key or shownFor[key] then return end
  shownFor[key] = true
  local missing = {}
  for _, p in ipairs(ns.QuestService:GuideMissing()) do
    missing[#missing + 1] = { name = p.missingName or (p.quest and p.quest.name) or "?", worth = p.worth }
  end
  local used, complete = ns.Adapter:ScanAllGuideQuests()
  local summary = GC.Summarize(missing, ns.QuestState:LogQuests(), used, complete)
  if not summary.empty then self:Show(summary) end
end
