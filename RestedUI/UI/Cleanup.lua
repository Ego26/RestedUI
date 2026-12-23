local ADDON, ns = ...

-- Aufräumen am Guide-Ende (ns.Cleanup, Adapter:GuideCleanup). Nutzerwunsch: „die soll erst zum Schluss kommen vom
-- Guide, damit nochmal alles aufgeräumt wird, was den Guide betrifft“. Leiste im Abschluss, Klick öffnet die Liste:
-- übrige Quest-Gegenstände („Löschen“), Quests, die kein kommender Guide braucht („Aufgeben“), und fertige Quests,
-- die kein kommender Guide abgibt (Hinweis, Klick öffnet sie im Questlog). Löschen und Aufgeben fragen vorher.
-- Schalter „Aufräumen anbieten“.
local CU = {}
ns.CleanupUI = CU

CU.items, CU.abandon, CU.turnin = {}, {}, {}
local WIDTH, ROW_H, HEAD_H, MAX_ROWS = 320, 26, 22, 8
local pending, suppressUntil, inited = false, 0, false
local popup

local function on()
  return not (ns.db and ns.db.window and ns.db.window.cleanup == false)
end

local function now() return GetTime and GetTime() or 0 end

function CU:Summary()
  if not (on() and ns.Cleanup) then return nil end
  return ns.Cleanup.Summary(#self.items, #self.abandon, #self.turnin, ns.L)
end

function CU:Changed()
  if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
  if popup and popup:IsShown() then self:Render() end
end

function CU:Refresh()
  pending = false
  if not (ns.Adapter and ns.Adapter.GuideCleanup) then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local before = self:Summary()
  local data
  if on() then
    local ok, res = pcall(ns.Adapter.GuideCleanup, ns.Adapter)
    if ok then data = res elseif ns.ReportError then ns.ReportError(res) end
    -- das Lesen der Questtexte wählt Quests im Log an; die Meldungen danach nicht wieder als Anlass nehmen
    suppressUntil = now() + 1
  end
  data = type(data) == "table" and data or {}
  self.items, self.abandon, self.turnin = data.items or {}, data.abandon or {}, data.turnin or {}
  if self:Summary() ~= before or (popup and popup:IsShown()) then self:Changed() end
  if popup and popup:IsShown() and not self:Summary() then popup:Hide() end
end

function CU:Schedule(delay)
  if pending or not (C_Timer and C_Timer.After) or now() < suppressUntil then return end
  pending = true
  C_Timer.After(delay or 2, function() CU:Refresh() end)
end

function CU:Init()
  if inited or not CreateFrame then return end
  inited = true
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "PLAYER_REGEN_ENABLED" }) do f:RegisterEvent(e) end
  -- Questlog-Meldungen kommen bei jedem Ziel-Fortschritt: seltener prüfen
  f:SetScript("OnEvent", function(_, e) CU:Schedule(e == "QUEST_LOG_UPDATE" and 5 or 2) end)
  ns.On(ns.E.GUIDE_CHANGED, function() CU:Schedule(1) end)
  ns.On(ns.E.STEP_CHANGED, function() CU:Schedule(1) end)
  self:Schedule(3)
end

-- Leiste im Fenster bei y (nicht in der Vorschau) → neues y. Nutzerwunsch („könnte man besser darstellen“): flache
-- Leiste über die volle Breite mit Rucksack, „Aufräumen“ und der Anzahl als goldene Plakette, statt grauer Textzeile.
local BAR_H = 32

local function buildBar(gw)
  local W, Theme = ns.W, ns.Theme
  local b = CreateFrame("Button", nil, gw.content)
  b.bg = W.Panel(b, Theme.RADIUS.card, "card", "sep")
  b.bg:SetAllPoints()
  b.bg:SetFrameLevel(b:GetFrameLevel())
  b.icon = b:CreateTexture(nil, "ARTWORK")
  W.SetIcon(b.icon, Theme.Icon("collect"), 16)
  b.icon:SetVertexColor(Theme.RGBA("gold"))
  b.icon:SetPoint("LEFT", 10, 0)
  b.text = W.Text(b, 12, "semibold", "text")
  b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
  b.text:SetText(ns.L.CLEANUP)
  b.caret = b:CreateTexture(nil, "ARTWORK")
  W.SetIcon(b.caret, Theme.Icon("caret"), 10)
  b.caret:SetVertexColor(Theme.RGBA("muted"))
  b.caret:SetPoint("RIGHT", -10, 0)
  b.pill = W.Panel(b, 9, "gold", nil, 0.18)
  b.pill:SetHeight(18)
  b.pill:SetPoint("RIGHT", b.caret, "LEFT", -6, 0)
  b.count = W.Text(b.pill, 11, "semibold", "gold")
  b.count:SetPoint("CENTER", 0, 0)
  b:SetScript("OnClick", function(self) CU:Toggle(self) end)
  b:SetScript("OnEnter", function(self)
    self.bg:SetBorder("gold", 0.6)
    self.caret:SetVertexColor(Theme.RGBA("gold"))
  end)
  b:SetScript("OnLeave", function(self)
    self.bg:SetBorder("sep")
    self.caret:SetVertexColor(Theme.RGBA("muted"))
  end)
  gw.cleanupRow = b
  return b
end

function CU:Layout(gw, vm, y, width)
  self:Init()
  local count = not vm.isPreview and on() and ns.Cleanup
    and ns.Cleanup.Count(#self.items, #self.abandon, #self.turnin, ns.L)
  local b = gw.cleanupRow
  if not count then
    if b then b:Hide() end
    return y
  end
  b = b or buildBar(gw)
  local P = gw.private
  local x = P and P.CARD_X or 12
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", gw.content, "TOPLEFT", x, -y)
  b:SetSize(width - 2 * x, BAR_H)
  b.count:SetText(count)
  b.pill:SetWidth(math.ceil((b.count:GetStringWidth() or 40) + 16))
  b:Show()
  return y + BAR_H + 10
end

-- Löschen mit Rückfrage; nur wo der Gegenstand noch liegt (ns.Cleanup.DeleteSafe)
local function deleteEntry(entry)
  if InCombatLockdown and InCombatLockdown() then return end
  local C = C_Container
  local info = C and C.GetContainerItemInfo or GetContainerItemInfo
  local pickup = C and C.PickupContainerItem or PickupContainerItem
  ns.Cleanup.DeleteSafe(entry, {
    itemAt = function(bag, slot)
      local i = info(bag, slot)
      if type(i) == "table" then return i.itemID end
      return (C and C.GetContainerItemID or GetContainerItemID)(bag, slot)
    end,
    pickup = pickup,
    delete = DeleteCursorItem,
  })
  if ClearCursor then ClearCursor() end
  CU:Schedule(0.5)
end

local function itemLabel(e)
  return (e.count or 1) > 1 and string.format("%s (%d)", e.name, e.count) or e.name
end

local function confirm(kind, entry)
  if not (StaticPopupDialogs and StaticPopup_Show) then return end
  if kind == "item" then
    StaticPopupDialogs.RESTEDUI_CLEANUP_DELETE = StaticPopupDialogs.RESTEDUI_CLEANUP_DELETE or {
      text = "%s", button1 = _G.DELETE or "OK", button2 = _G.CANCEL or "Cancel",
      OnAccept = function(_, data) if data then deleteEntry(data) end end,
      timeout = 0, whileDead = 1, hideOnEscape = 1, showAlert = 1, preferredIndex = 3,
    }
    StaticPopup_Show("RESTEDUI_CLEANUP_DELETE", string.format(ns.L.CLEANUP_CONFIRM, itemLabel(entry)), nil, entry)
  else
    StaticPopupDialogs.RESTEDUI_CLEANUP_ABANDON = StaticPopupDialogs.RESTEDUI_CLEANUP_ABANDON or {
      text = "%s", button1 = ns.L.CLEANUP_ABANDON, button2 = _G.CANCEL or "Cancel",
      OnAccept = function(_, data)
        if data and ns.QuestState and ns.QuestState.Abandon then ns.QuestState:Abandon(data.id) end
        CU:Schedule(1)
      end,
      timeout = 0, whileDead = 1, hideOnEscape = 1, showAlert = 1, preferredIndex = 3,
    }
    StaticPopup_Show("RESTEDUI_CLEANUP_ABANDON", string.format(ns.L.CLEANUP_ABANDON_CONFIRM, entry.name), nil, entry)
  end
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
  popup.rows, popup.heads = {}, {}
  _G.RestedUICleanup = popup
  if UISpecialFrames then table.insert(UISpecialFrames, "RestedUICleanup") end
  popup:Hide()
  return popup
end

local function getHead(p, i)
  local h = p.heads[i]
  if h then return h end
  h = ns.W.Text(p, 10.5, "semibold", "headingMuted")
  h:SetJustifyH("LEFT")
  p.heads[i] = h
  return h
end

local function showTooltip(self)
  local e = self.entry
  if not (e and GameTooltip) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if self.kind == "item" and GameTooltip.SetItemByID then
    GameTooltip:SetItemByID(e.id)
  else
    GameTooltip:SetText(e.name)
  end
  local why = (self.kind == "item" and ns.L.CLEANUP_WHY) or (self.kind == "abandon" and ns.L.CLEANUP_ABANDON_WHY)
    or ns.L.CLEANUP_TURNIN_WHY
  GameTooltip:AddLine(why, ns.Theme.RGBA("turnin"))
  GameTooltip:Show()
end

local function getRow(p, i)
  local r = p.rows[i]
  if r then return r end
  local W = ns.W
  r = CreateFrame("Button", nil, p)
  r:SetHeight(ROW_H)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(18, 18)
  r.icon:SetPoint("LEFT", 4, 0)
  r.act = W.Button(r, "", "secondary", function(b) if b.entry then confirm(b.kind, b.entry) end end)
  r.act:SetHeight(20)
  r.act:SetPoint("RIGHT", -2, 0)
  r.text = W.Text(r, 12, "regular", "text")
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:SetScript("OnEnter", showTooltip)
  r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  -- fertige Quest: im Questlog zeigen
  r:SetScript("OnClick", function(self)
    if self.kind == "turnin" and self.entry and ns.QuestState then ns.QuestState:OpenInLog(self.entry.id) end
  end)
  p.rows[i] = r
  return r
end

-- Abschnitte: { Überschrift, Art, Einträge } – nur die mit Einträgen
local function sections(self)
  local L = ns.L
  local out = {}
  if #self.items > 0 then out[#out + 1] = { L.CLEANUP_SEC_ITEMS, "item", self.items } end
  if #self.abandon > 0 then out[#out + 1] = { L.CLEANUP_SEC_ABANDON, "abandon", self.abandon } end
  if #self.turnin > 0 then out[#out + 1] = { L.CLEANUP_SEC_TURNIN, "turnin", self.turnin } end
  return out
end

local function turninText(e)
  local L = ns.L
  local at = e.npc and (e.zone and string.format(L.CLEANUP_TURNIN_AT_ZONE, e.npc, e.zone)
    or string.format(L.CLEANUP_TURNIN_AT, e.npc))
  return at and (e.name .. "  |cff8a8a8a" .. at .. "|r") or e.name
end

function CU:Render()
  local p = popup
  if not p then return end
  local Theme = ns.Theme
  local y, ri, hi = 10, 0, 0
  for _, sec in ipairs(sections(self)) do
    hi = hi + 1
    local head = getHead(p, hi)
    head:ClearAllPoints()
    head:SetPoint("TOPLEFT", 14, -y)
    head:SetText(sec[1])
    head:Show()
    y = y + HEAD_H
    for n, e in ipairs(sec[3]) do
      if n > MAX_ROWS then break end
      ri = ri + 1
      local r = getRow(p, ri)
      r.kind, r.entry, r.act.kind, r.act.entry = sec[2], e, sec[2], e
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 8, -y)
      r:SetPoint("TOPRIGHT", -8, -y)
      if sec[2] == "item" then
        local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id)) or (GetItemIcon and GetItemIcon(e.id))
        r.icon:SetTexture(icon)
        r.icon:SetVertexColor(1, 1, 1, 1)
        r.text:SetText(itemLabel(e))
      else
        ns.W.SetIcon(r.icon, Theme.Icon(sec[2] == "abandon" and "leave" or "done"), 16)
        r.icon:SetVertexColor(Theme.RGBA(sec[2] == "abandon" and "muted" or "turnin"))
        r.text:SetText(sec[2] == "turnin" and turninText(e) or e.name)
      end
      local label = (sec[2] == "item" and ns.L.CLEANUP_DELETE) or (sec[2] == "abandon" and ns.L.CLEANUP_ABANDON) or nil
      r.act:SetShown(label ~= nil)
      r.text:ClearAllPoints()
      r.text:SetPoint("LEFT", 28, 0)
      if label then
        r.act:SetLabel(label)
        r.act:SetWidth(math.ceil((r.act.label:GetStringWidth() or 50) + 20))
        r.text:SetPoint("RIGHT", r.act, "LEFT", -8, 0)
      else
        r.text:SetPoint("RIGHT", r, "RIGHT", -4, 0)
      end
      r:Show()
      y = y + ROW_H
    end
    y = y + 6
  end
  for i = ri + 1, #p.rows do p.rows[i].entry, p.rows[i].act.entry = nil, nil; p.rows[i]:Hide() end
  for i = hi + 1, #p.heads do p.heads[i]:Hide() end
  p:SetHeight(y + 6)
end

function CU:Toggle(anchor)
  local p = getPopup()
  if p:IsShown() then p:Hide(); return end
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
  self:Render()
  p:Show()
end
