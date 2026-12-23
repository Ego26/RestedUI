local ADDON, ns = ...

-- Aufräumen im Fenster (ns.Cleanup): Zeile „Aufräumen · 3 Gegenstände, 2 Quests“ nur, wenn es etwas gibt. Klick
-- öffnet die Liste: übrige Quest-Gegenstände mit Tooltip und „Löschen“ (mit Rückfrage), darunter RestedXPs eigenes
-- „Quests aufräumen“. Schalter „Aufräumen anbieten“.
local CU = {}
ns.CleanupUI = CU

CU.items, CU.quests = {}, 0
local WIDTH, ROW_H, MAX_ROWS = 300, 26, 12
local pending, suppressUntil, inited = false, 0, false
local popup

local function on()
  return not (ns.db and ns.db.window and ns.db.window.cleanup == false)
end

local function now() return GetTime and GetTime() or 0 end

function CU:Summary()
  if not (on() and ns.Cleanup) then return nil end
  return ns.Cleanup.Summary(#self.items, self.quests, ns.L)
end

function CU:Changed()
  if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
  if popup and popup:IsShown() then self:Render() end
end

function CU:Refresh()
  pending = false
  if not (on() and ns.Adapter and ns.Adapter.CleanupItems) then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local before = self:Summary()
  local ok, list = pcall(ns.Adapter.CleanupItems, ns.Adapter)
  -- das Lesen der Questtexte wählt Quests im Log an; die Meldungen danach nicht wieder als Anlass nehmen
  suppressUntil = now() + 1
  if ok then self.items = list elseif ns.ReportError then ns.ReportError(list) end
  local okQ, started = pcall(ns.Adapter.CountOrphanQuests, ns.Adapter, function(n)
    local b = CU:Summary()
    CU.quests = n
    if CU:Summary() ~= b then CU:Changed() end
  end)
  -- jetzt nicht zählbar (z. B. am angehaltenen Guide-Ende): keine alte Zahl stehen lassen
  -- (ein laufender Suchlauf zählt nicht: dann bleibt die Zahl bis zum nächsten Mal)
  if not (okQ and started) and not ns.Adapter:CanQuestCleanup() then self.quests = 0 end
  if self:Summary() ~= before or (popup and popup:IsShown()) then self:Changed() end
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
  ns.On(ns.E.STEP_CHANGED, function() CU:Schedule() end)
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
  local count = not vm.isPreview and on() and ns.Cleanup and ns.Cleanup.Count(#self.items, self.quests, ns.L)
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

local function confirmDelete(entry)
  if not StaticPopupDialogs then return end
  StaticPopupDialogs.RESTEDUI_CLEANUP_DELETE = StaticPopupDialogs.RESTEDUI_CLEANUP_DELETE or {
    text = "%s", button1 = _G.DELETE or "OK", button2 = _G.CANCEL or "Cancel",
    OnAccept = function(_, data) if data then deleteEntry(data) end end,
    timeout = 0, whileDead = 1, hideOnEscape = 1, showAlert = 1, preferredIndex = 3,
  }
  local label = entry.count > 1 and string.format("%s (%d)", entry.name, entry.count) or entry.name
  StaticPopup_Show("RESTEDUI_CLEANUP_DELETE", string.format(ns.L.CLEANUP_CONFIRM, label), nil, entry)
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
  popup.rows = {}
  popup.title = W.Text(popup, 10.5, "semibold", "headingMuted")
  popup.title:SetPoint("TOPLEFT", 14, -10)
  popup.empty = W.Text(popup, 12, "regular", "muted")
  popup.empty:SetPoint("TOPLEFT", 14, -32)
  popup.empty:SetWidth(WIDTH - 28)
  popup.empty:SetJustifyH("LEFT")
  popup.quests = W.Button(popup, "", "secondary", function()
    popup:Hide()
    ns.Adapter:ShowQuestCleanup()
  end)
  popup.quests:SetHeight(24)
  _G.RestedUICleanup = popup
  tinsert(UISpecialFrames, "RestedUICleanup")
  popup:Hide()
  return popup
end

local function getRow(p, i)
  local r = p.rows[i]
  if r then return r end
  local W, Theme = ns.W, ns.Theme
  r = CreateFrame("Frame", nil, p)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", 8, -28 - (i - 1) * ROW_H)
  r:SetPoint("TOPRIGHT", -8, -28 - (i - 1) * ROW_H)
  r:EnableMouse(true)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(18, 18)
  r.icon:SetPoint("LEFT", 4, 0)
  r.del = W.Button(r, ns.L.CLEANUP_DELETE, "secondary", function(b) if b.entry then confirmDelete(b.entry) end end)
  r.del:SetHeight(20)
  r.del:SetPoint("RIGHT", -2, 0)
  r.text = W.Text(r, 12, "regular", "text")
  r.text:SetPoint("LEFT", 28, 0)
  r.text:SetPoint("RIGHT", r.del, "LEFT", -8, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:SetScript("OnEnter", function(self)
    if not (self.entry and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.entry.id) else GameTooltip:SetText(self.entry.name) end
    GameTooltip:AddLine(ns.L.CLEANUP_WHY, Theme.RGBA("turnin"))
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  p.rows[i] = r
  return r
end

function CU:Render()
  local p = popup
  if not p then return end
  p.title:SetText(ns.L.CLEANUP)
  local items = self.items or {}
  local n = math.min(#items, MAX_ROWS)
  for i = 1, math.max(n, #p.rows) do
    local r = getRow(p, i)
    local e = items[i]
    if i <= n and e then
      r.entry, r.del.entry = e, e
      local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id)) or (GetItemIcon and GetItemIcon(e.id))
      r.icon:SetTexture(icon)
      r.text:SetText(e.count > 1 and string.format("%s (%d)", e.name, e.count) or e.name)
      r.del:SetWidth(math.ceil((r.del.label:GetStringWidth() or 50) + 20))
      r:Show()
    else
      r.entry, r.del.entry = nil, nil
      r:Hide()
    end
  end
  local h = 28 + n * ROW_H
  p.empty:SetShown(n == 0)
  if n == 0 then
    p.empty:SetText(ns.L.CLEANUP_NO_ITEMS)
    h = h + math.ceil(p.empty:GetStringHeight() or 14) + 8
  end
  local canQuests = ns.Adapter:CanQuestCleanup()
  p.quests:SetShown(canQuests)
  if canQuests then
    local label = (self.quests or 0) > 0 and string.format(ns.L.CLEANUP_QUESTS_BTN_N, self.quests) or ns.L.CLEANUP_QUESTS_BTN
    p.quests.label:SetText(label)
    p.quests:SetWidth(math.ceil((p.quests.label:GetStringWidth() or 120) + 24))
    p.quests:ClearAllPoints()
    p.quests:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -(h + 6))
    h = h + 6 + 24
  end
  p:SetHeight(h + 12)
end

function CU:Toggle(anchor)
  local p = getPopup()
  if p:IsShown() then p:Hide(); return end
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
  self:Render()
  p:Show()
end
