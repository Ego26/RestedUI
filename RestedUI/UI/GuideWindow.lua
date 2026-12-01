local ADDON, ns = ...

-- Hauptfenster: zeigt den aktuellen RestedXP-Schritt im RestedUI-Look.
local GW = {}
ns.GuideWindow = GW

local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local H = VM.H
local CARD_X = 10
local CARD_PAD = 12
local PORTRAIT = 56 -- NPC-3D-Porträt (Teil 5)
local TEXT_X = 30 -- Badge (20) + Abstand

local function L(key) return ns.L[key] end

local function zoneName(mapID)
  if not (mapID and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, mapID)
  return ok and info and info.name or nil
end

-- Immer als TOPLEFT speichern: dann wächst das Fenster nur nach unten, und die
-- angedockte Leiste bleibt verlässlich an der Unterkante.
local function savePoint(frame, store)
  local left, top = frame:GetLeft(), frame:GetTop()
  if not (left and top) then return end
  local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local x, y = VM.TopLeftOffset(left, top, UIParent:GetHeight(), ratio)
  store.point = { "TOPLEFT", "UIParent", "TOPLEFT", x, y }
end

local function clampWidth(w)
  return math.max(VM.MIN_W, math.min(VM.MAX_W, w))
end

-- Aktuelle Breite: beim Ziehen die echte Rahmenbreite, sonst gespeichert/Standard
function GW:GetWidth()
  if self.sizing and self.frame then return clampWidth(self.frame:GetWidth()) end
  return clampWidth(ns.db.window.width or VM.DEFAULT_W)
end

local function applyPoint(frame, point)
  frame:ClearAllPoints()
  local p = point or ns.DEFAULTS.window.point
  frame:SetPoint(p[1], UIParent, p[3], p[4], p[5])
end

-- Zeilen-Pools ---------------------------------------------------------------
local function pool(create)
  return { items = {}, used = 0, create = create }
end

local function acquire(p, parent)
  p.used = p.used + 1
  local item = p.items[p.used]
  if not item then
    item = p.create(parent)
    p.items[p.used] = item
  end
  item:Show()
  return item
end

local function releaseAll(p)
  for i = 1, #p.items do p.items[i]:Hide() end
  p.used = 0
end

local function createTaskRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row.sep = row:CreateTexture(nil, "ARTWORK")
  row.sep:SetTexture("Interface\\Buttons\\WHITE8X8")
  row.sep:SetVertexColor(Theme.RGBA("sep"))
  row.sep:SetHeight(1)
  row.sep:SetPoint("TOPLEFT", 0, 0)
  row.sep:SetPoint("TOPRIGHT", 0, 0)
  row.badge = W.Badge(row)
  row.badge:SetPoint("TOPLEFT", 2, -5)
  row.text = W.Text(row, 13, "regular", "text")
  row.text:SetPoint("TOPLEFT", TEXT_X, -7)
  row.text:SetPoint("RIGHT", row, "RIGHT", -2, 0)
  -- Linksklick ist für „Pfeil auf dieses Ziel“ (Teil 2) reserviert; Rechtsklick = Menü
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, button)
    if button == "RightButton" and self.task and ns.ContextMenu then
      ns.ContextMenu:Open({ stepIndex = self.stepIndex, task = self.task })
    end
  end)
  return row
end

-- Zeile in „Nebenbei“/„Danach“: Rechtsklick = Menü, Linksklick in „Danach“ = Vorschau
local function createSmallRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, button)
    if not self.ctx then return end
    if button == "RightButton" then
      if ns.ContextMenu then ns.ContextMenu:Open({ stepIndex = self.ctx.stepIndex, task = self.ctx.task }) end
    elseif self.ctx.preview then
      GW:ShowPreview(self.ctx.stepIndex)
    end
  end)
  row.badge = W.Badge(row)
  row.badge:SetScale(0.8)
  row.badge:SetPoint("LEFT", 0, 0)
  row.text = W.Text(row, 12, "regular", "muted")
  row.text:SetPoint("LEFT", 22, 0)
  row.text:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.text:SetWordWrap(false)
  return row
end

-- Aufbau -----------------------------------------------------------------------
function GW:Create()
  if self.frame then return self.frame end
  local db = ns.db.window

  local f = W.Panel(UIParent, Theme.RADIUS.window, "bg", "border")
  W.Shadow(f, 18)
  f:SetWidth(self:GetWidth())
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetScale(db.scale or 1)
  applyPoint(f, db.point)
  self.frame = f

  -- Kopf
  local header = CreateFrame("Frame", nil, f)
  header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:SetHeight(H.header)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() if not ns.db.window.locked then f:StartMoving() end end)
  header:SetScript("OnDragStop", function() GW:StopMoving() end)

  local logo = W.Panel(header, Theme.RADIUS.button, "gold")
  logo:SetSize(22, 22)
  logo:SetPoint("LEFT", 14, 2)
  local logoText = W.Text(logo, 12, "bold", "onGold")
  logoText:SetPoint("CENTER", 0, 0)
  logoText:SetText("R")

  local collapse = W.Button(header, "–", "icon", function() GW:SetCollapsed(not ns.db.window.collapsed) end)
  collapse:SetPoint("RIGHT", -12, 2)
  self.collapseButton = collapse

  local gear = W.Button(header, "", "icon", function(btn) GW:OpenSettings(btn) end)
  gear:SetPoint("RIGHT", collapse, "LEFT", -6, 0)
  local gearIcon = gear:CreateTexture(nil, "OVERLAY")
  gearIcon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  gearIcon:SetSize(14, 14)
  gearIcon:SetPoint("CENTER")
  gearIcon:SetVertexColor(Theme.RGBA("muted"))

  local titleBtn = CreateFrame("Button", nil, header)
  titleBtn:SetPoint("LEFT", logo, "RIGHT", 10, 0)
  titleBtn:SetPoint("RIGHT", gear, "LEFT", -8, 0)
  titleBtn:SetHeight(34)
  titleBtn:RegisterForDrag("LeftButton")
  titleBtn:SetScript("OnDragStart", function() if not ns.db.window.locked then f:StartMoving() end end)
  titleBtn:SetScript("OnDragStop", function() GW:StopMoving() end)
  titleBtn:SetScript("OnClick", function(btn) if ns.GuideMenu then ns.GuideMenu:Open(btn) end end)
  self.title = W.Text(titleBtn, 13, "semibold", "text")
  self.title:SetPoint("TOPLEFT", 0, -2); self.title:SetPoint("RIGHT")
  self.title:SetWordWrap(false)
  self.titleButton = titleBtn
  -- „Schritt x von y“ öffnet die Schrittliste
  local stepBtn = CreateFrame("Button", nil, header)
  stepBtn:SetFrameLevel(titleBtn:GetFrameLevel() + 2)
  self.stepLabel = W.Text(stepBtn, 11, "regular", "muted")
  self.stepLabel:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -2)
  self.stepLabel:SetWordWrap(false)
  stepBtn:SetPoint("TOPLEFT", self.stepLabel, "TOPLEFT", -2, 2)
  stepBtn:SetPoint("BOTTOMRIGHT", self.stepLabel, "BOTTOMRIGHT", 2, -2)
  stepBtn:SetScript("OnClick", function(btn) if ns.StepList then ns.StepList:Toggle(btn) end end)
  stepBtn:SetScript("OnEnter", function() GW.stepLabel:SetTextColor(Theme.RGBA("gold")) end)
  stepBtn:SetScript("OnLeave", function() GW.stepLabel:SetTextColor(Theme.RGBA("muted")) end)

  -- Fortschritt
  self.progress = W.Progress(f)
  self.progress:SetPoint("TOPLEFT", 14, -H.header)
  self.progress:SetPoint("TOPRIGHT", -14, -H.header)

  -- Inhalt (scrollbar)
  local scroll = CreateFrame("ScrollFrame", nil, f)
  scroll:SetPoint("TOPLEFT", 0, -(H.header + H.progress))
  scroll:SetPoint("TOPRIGHT", 0, -(H.header + H.progress))
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(sf, delta)
    local maxScroll = math.max(0, (sf.contentHeight or 0) - sf:GetHeight())
    local v = math.max(0, math.min(maxScroll, sf:GetVerticalScroll() - delta * 40))
    sf:SetVerticalScroll(v)
  end)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetWidth(self:GetWidth())
  content:SetHeight(1)
  scroll:SetScrollChild(content)
  self.scroll, self.content = scroll, content

  -- Hauptkarte
  local card = W.Panel(content, Theme.RADIUS.card, "card", "sep")
  card:EnableMouse(true)
  card:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and GW.vm and GW.vm.main and ns.ContextMenu then
      ns.ContextMenu:Open({ stepIndex = GW.vm.main.index })
    end
  end)
  self.card = card

  -- Vorschau-Kopf (Zygor-artiges „Zurück“: früheren Schritt ansehen, ohne RestedXP zu ändern)
  local pv = CreateFrame("Frame", nil, content)
  pv:SetHeight(H.previewBar)
  pv.text = W.Text(pv, 11, "semibold", "gold")
  pv.text:SetPoint("TOPLEFT", 14, -4)
  pv.jump = W.Button(pv, L("JUMP_HERE"), "primary", function() GW:JumpToPreview() end)
  pv.jump:SetPoint("TOPLEFT", 10, -22)
  pv.jump:SetPoint("RIGHT", pv, "CENTER", -4, 0)
  pv.back = W.Button(pv, L("BACK_TO_CURRENT"), "secondary", function() GW:ExitPreview() end)
  pv.back:SetPoint("TOPLEFT", pv, "TOP", 4, -22)
  pv.back:SetPoint("RIGHT", -10, 0)
  pv:Hide()
  self.previewBar = pv

  local portrait = W.Panel(card, Theme.RADIUS.card, "card", "gold")
  portrait:SetSize(PORTRAIT, PORTRAIT)
  portrait:SetPoint("TOPLEFT", CARD_PAD, -CARD_PAD)
  local model = CreateFrame("PlayerModel", nil, portrait)
  model:SetPoint("TOPLEFT", 2, -2)
  model:SetPoint("BOTTOMRIGHT", -2, 2)
  self.portrait, self.model = portrait, model

  self.npcName = W.Text(card, 15, "semibold", "text")
  self.npcName:SetWordWrap(false)
  self.chip = W.Chip(card)

  self.taskRows = pool(createTaskRow)
  self.sideRows = pool(createSmallRow)
  self.nextRows = pool(createSmallRow)

  -- Vorschritt-Karte (Teil 3)
  local ps = W.Panel(content, Theme.RADIUS.card, "warnBg", "warn")
  ps.title = W.Text(ps, 13, "semibold", "warn")
  ps.title:SetPoint("TOPLEFT", CARD_PAD, -CARD_PAD)
  ps.title:SetWordWrap(true)
  ps.body = W.Text(ps, 12, "regular", "text")
  ps.body:SetPoint("TOPLEFT", ps.title, "BOTTOMLEFT", 0, -6)
  ps.body:SetWordWrap(true)
  ps.guide = W.Button(ps, L("PRESTEP_GUIDE"), "primary", function()
    if ps.questId and ns.QuestService then ns.QuestService:Guide(ps.questId) end
  end)
  ps.skip = W.Button(ps, L("PRESTEP_SKIP"), "secondary", function()
    if ps.questId and ns.QuestService then ns.QuestService:Skip(ps.questId) end
  end)
  ps:Hide()
  self.prestep = ps

  self.hearthText = W.Text(content, 11, "regular", "accept")
  self.hearthText:SetWordWrap(true)
  self.hearthText:Hide()
  -- Ruhestein-Restzeit läuft: alle 5 s neu zeichnen, solange der Hinweis sichtbar ist
  C_Timer.NewTicker(5, function() if GW.hearthShown then GW:Refresh() end end)

  self.sideTitle = W.Text(content, 10.5, "semibold", "muted")
  self.nextTitle = W.Text(content, 10.5, "semibold", "muted")

  -- Kein Guide
  local empty = CreateFrame("Frame", nil, f)
  empty:SetPoint("TOPLEFT", 0, -(H.header + H.progress))
  empty:SetPoint("TOPRIGHT", 0, -(H.header + H.progress))
  empty:SetHeight(H.noguideBody)
  local emptyText = W.Text(empty, 13, "regular", "muted")
  emptyText:SetPoint("TOP", 0, -14)
  emptyText:SetJustifyH("CENTER")
  emptyText:SetText(L("NO_GUIDE"))
  local choose = W.Button(empty, L("CHOOSE_GUIDE"), "primary", function(btn) if ns.GuideMenu then ns.GuideMenu:Open(btn) end end)
  choose:SetSize(160, 28)
  choose:SetPoint("TOP", emptyText, "BOTTOM", 0, -14)
  self.empty = empty

  -- Fuß
  local footer = CreateFrame("Frame", nil, f)
  footer:SetPoint("BOTTOMLEFT"); footer:SetPoint("BOTTOMRIGHT"); footer:SetHeight(H.footer)
  self.prevButton = W.Button(footer, L("PREV"), "secondary", function() GW:Back() end)
  self.prevButton:SetPoint("LEFT", 12, 2)
  self.prevButton:SetPoint("RIGHT", footer, "CENTER", -4, 2)
  self.nextButton = W.Button(footer, L("NEXT"), "primary", function()
    if GW.previewIndex then GW:Forward()
    elseif GW.nextIsGuide then ns.Adapter:LoadNextGuide()
    else ns.Adapter:NextStep() end
  end)
  self.nextButton:SetPoint("LEFT", footer, "CENTER", 4, 2)
  self.nextButton:SetPoint("RIGHT", -12, 2)
  self.footer = footer

  -- Größe per Ecke rechts unten
  f:SetResizable(true)
  if f.SetResizeBounds then
    f:SetResizeBounds(VM.MIN_W, VM.MIN_H, VM.MAX_W, UIParent:GetHeight())
  else
    if f.SetMinResize then f:SetMinResize(VM.MIN_W, VM.MIN_H) end
    if f.SetMaxResize then f:SetMaxResize(VM.MAX_W, UIParent:GetHeight()) end
  end
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetFrameLevel(footer:GetFrameLevel() + 5)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetScript("OnMouseDown", function()
    if ns.db.window.locked then return end
    GW.sizing = true
    f:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function() GW:StopSizing() end)
  self.grip = grip
  f:SetScript("OnSizeChanged", function() if GW.sizing then GW:Refresh() end end)

  ns.On(ns.E.GUIDE_CHANGED, function() GW:Refresh() end)
  ns.On(ns.E.STEP_CHANGED, function() GW:Refresh() end)
  ns.On(ns.E.TASKS_UPDATED, function() GW:Refresh() end)
  ns.On(ns.E.PRESTEP_CHANGED, function() GW:Refresh() end)

  f:SetShown(db.shown ~= false)
  self:ApplyAppearance() -- ruft Refresh
  return f
end

-- Restliche Abklingzeit des Ruhesteins (Item 6948) in Sekunden, nil wenn bereit
local function hearthCooldown()
  local getCD = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not getCD then return nil end
  local ok, start, duration = pcall(getCD, 6948)
  if ok and start and duration and duration > 1.5 then return start + duration - GetTime() end
  return nil
end

-- Layout ---------------------------------------------------------------------
local function layoutTaskRow(row, task, width)
  row.task = task
  row.badge:SetKind(task.completed and "done" or task.kind)
  row.text:SetWidth(width - TEXT_X - 2)
  row.text:SetText(task.text or "")
  local h = math.max(H.task, math.ceil((row.text:GetStringHeight() or 14) + 14))
  row:SetHeight(h)
  local dim = task.completed or task.skipped
  row:SetAlpha(dim and 0.45 or 1)
  return h
end

function GW:LayoutCard(main, y)
  local card = self.card
  local cardW = self:GetWidth() - 2 * CARD_X
  card:SetWidth(cardW)
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", self.content, "TOPLEFT", CARD_X, -y)
  local inner = CARD_PAD
  local innerW = cardW - 2 * CARD_PAD

  local npc, loc = main.npc, main.location
  if npc or loc then
    local hasModel = npc and npc.id and true or false
    self.portrait:SetShown(hasModel)
    if hasModel then
      local ok = pcall(self.model.SetCreature, self.model, npc.id)
      if ok and self.model.SetPortraitZoom then self.model:SetPortraitZoom(0.85) end
      self.portrait:SetShown(ok)
      hasModel = ok
    end
    local left = hasModel and (CARD_PAD + PORTRAIT + 11) or CARD_PAD
    self.npcName:ClearAllPoints()
    self.npcName:SetPoint("TOPLEFT", card, "TOPLEFT", left, -(CARD_PAD + 6))
    self.npcName:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
    self.npcName:SetText(npc and npc.name or "")
    self.npcName:SetShown(npc and npc.name and true or false)
    self.chip:ClearAllPoints()
    if npc and npc.name then
      self.chip:SetPoint("TOPLEFT", self.npcName, "BOTTOMLEFT", 0, -5)
    else
      self.chip:SetPoint("TOPLEFT", card, "TOPLEFT", left, -(CARD_PAD + 6))
    end
    self.chip:SetText(loc and zoneName(loc.mapID) or nil)
    inner = inner + PORTRAIT + 10
  else
    self.portrait:Hide(); self.npcName:Hide(); self.chip:Hide()
  end

  releaseAll(self.taskRows)
  for _, task in ipairs(main.tasks) do
    local row = acquire(self.taskRows, card)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -inner)
    row:SetWidth(innerW)
    row.stepIndex = main.index
    inner = inner + layoutTaskRow(row, task, innerW)
  end

  -- Kartenausschnitt des Ziels (Teil 5)
  local loc = main.location
  local showMap = loc and loc.mapID and loc.x and ns.db.window.mapPreview ~= false and ns.MapPreview
  if showMap then
    self.mapPreview = self.mapPreview or ns.MapPreview:Create(card)
    local mp = self.mapPreview
    mp:ClearAllPoints()
    mp:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -(inner + 6))
    local areas = {}
    if ns.QuestieData and ns.QuestieData:IsAvailable() and ns.db.nav.areas then
      for _, task in ipairs(main.tasks) do
        if not (task.completed or task.skipped) then
          for _, p in ipairs(ns.QuestieData:GetAreaPoints(task, loc.mapID)) do areas[#areas + 1] = p end
        end
      end
    end
    local ok, shown = pcall(ns.MapPreview.Show, mp, loc.mapID, loc.x / 100, loc.y / 100, areas, innerW)
    if ok and shown then
      inner = inner + 6 + ns.MapPreview.HEIGHT
    else
      mp:Hide()
    end
  elseif self.mapPreview then
    self.mapPreview:Hide()
  end

  local h = inner + CARD_PAD
  card:SetHeight(h)
  card:Show()
  return h
end

-- items: Liste von { text, kind, ctx = { stepIndex, task?, preview? } }
-- Vorschritt-Karte: Titel, Zeilen, Knöpfe „Hinführen“ (nur ungelenkt mit Ort) und „Überspringen“
function GW:LayoutPrestep(p, more, y, width)
  local ps = self.prestep
  local w = width - 2 * CARD_X
  local inner = w - 2 * CARD_PAD
  local view = VM.PrestepLines(p, p.starter and p.starter.uiMap and zoneName(p.starter.uiMap))
  ps:ClearAllPoints()
  ps:SetPoint("TOPLEFT", self.content, "TOPLEFT", CARD_X, -y)
  ps:SetWidth(w)
  ps.questId = p.questId
  ps.title:SetWidth(inner)
  ps.title:SetText(view.title .. (more > 0 and string.format("  (+%d)", more) or ""))
  ps.body:SetWidth(inner)
  ps.body:SetText(table.concat(view.lines, "\n"))
  local h = CARD_PAD + (ps.title:GetStringHeight() or 14) + 6 + (ps.body:GetStringHeight() or 14) + 10
  local showGuide = (not p.guided) and p.location ~= nil
  ps.guide:SetShown(showGuide)
  ps.guide:ClearAllPoints(); ps.skip:ClearAllPoints()
  if showGuide then
    ps.guide:SetPoint("TOPLEFT", CARD_PAD, -h)
    ps.guide:SetPoint("RIGHT", ps, "CENTER", -4, 0)
    ps.skip:SetPoint("TOPLEFT", ps, "TOP", 4, -h)
  else
    ps.skip:SetPoint("TOPLEFT", CARD_PAD, -h)
  end
  ps.skip:SetPoint("RIGHT", -CARD_PAD, 0)
  h = h + 28 + CARD_PAD
  ps:SetHeight(h)
  ps:Show()
  return h
end

local function layoutSection(self, titleFS, rowsPool, titleText, items, y)
  releaseAll(rowsPool)
  if #items == 0 then titleFS:Hide(); return y end
  titleFS:ClearAllPoints()
  titleFS:SetPoint("TOPLEFT", self.content, "TOPLEFT", 14, -(y + 6))
  titleFS:SetText(titleText)
  titleFS:Show()
  y = y + H.sectionTitle
  for _, item in ipairs(items) do
    local row = acquire(rowsPool, self.content)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 14, -y)
    row:SetSize(self:GetWidth() - 28, H.nextRow)
    row.badge:SetKind(item.kind)
    row.text:SetText(item.text)
    row.ctx = item.ctx
    y = y + H.nextRow
  end
  return y
end

function GW:Refresh()
  local f = self.frame
  if not f then return end
  local A = ns.Adapter
  local guide = A:GetGuide()
  local cur = A:GetCurrentIndex()
  local active = A:GetActiveSteps()
  local db = ns.db.window
  local nextCount = db.nextCount or VM.MAX_NEXT
  -- Vorschau eines früheren Schritts (nil, wenn der Schritt nicht mehr existiert)
  -- Vorschau gehört zu genau einem Guide; anderer Guide (nicht: neu geladen) beendet sie
  if self.previewIndex and not (guide and guide.key == self.previewKey) then
    self.previewIndex, self.previewCursor = nil, nil
  end
  local preview = self.previewIndex and A:GetStepAt(self.previewIndex)
  if self.previewIndex and not preview then self.previewIndex, self.previewCursor = nil, nil end
  -- echter Schrittwechsel: Inhalt wieder von oben zeigen
  if cur ~= self.lastCur then
    self.lastCur = cur
    if not self.previewIndex then self.scroll:SetVerticalScroll(0) end
  end
  local fromIndex = preview and preview.index or cur or 0
  local vm = VM.Build(guide, active, cur, A:GetUpcomingSteps(fromIndex, nextCount),
    { nextCount = nextCount, showSide = db.showSide ~= false, preview = preview or nil })
  self.vm = vm

  self.title:SetText(vm.title or L("NO_GUIDE"))
  self.stepLabel:SetText(vm.stepLabel or "")
  self.progress:SetValue(vm.progress or 0)
  self.collapseButton:SetLabel(ns.db.window.collapsed and "+" or "–")

  local width = self:GetWidth()
  if not self.sizing then f:SetWidth(width) end
  self.content:SetWidth(width)
  self.grip:SetShown(not ns.db.window.locked and not ns.db.window.collapsed)

  local top = H.header + H.progress
  if ns.db.window.collapsed then
    self.scroll:Hide(); self.empty:Hide(); self.footer:Hide()
    self:ApplyHeight(top)
    return
  end

  if vm.state ~= "ok" then
    self.scroll:Hide(); self.footer:Hide(); self.empty:Show()
    self:ApplyHeight((VM.Height(vm)))
    return
  end
  self.empty:Hide(); self.scroll:Show(); self.footer:Show()

  local y = 0
  local pv = self.previewBar
  if vm.isPreview then
    pv:ClearAllPoints()
    pv:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, 0)
    pv:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    pv.text:SetText(string.format(L("PREVIEW"), vm.main.index))
    pv:Show()
    y = H.previewBar
  else
    pv:Hide()
  end

  -- Vorschritt (Teil 3): fehlende Quest vor dem RestedXP-Schritt
  local presteps = (not vm.isPreview and ns.QuestService) and ns.QuestService.presteps or {}
  if presteps[1] then
    y = y + self:LayoutPrestep(presteps[1], #presteps - 1, y, width) + 10
  else
    self.prestep:Hide()
  end

  if vm.main then
    y = y + self:LayoutCard(vm.main, y) + 10
  else
    self.card:Hide()
    releaseAll(self.taskRows)
  end

  -- Ruhestein-Hinweis (nur für den aktuellen Schritt, nicht in der Vorschau)
  local hint = not vm.isPreview and VM.HearthHint(hearthCooldown(), A:FindUpcomingHearth((cur or 1) - 1, 9))
  self.hearthShown = hint and true or false
  if hint then
    self.hearthText:ClearAllPoints()
    self.hearthText:SetPoint("TOPLEFT", self.content, "TOPLEFT", 14, -y)
    self.hearthText:SetWidth(width - 28)
    self.hearthText:SetText(hint)
    self.hearthText:Show()
    y = y + math.ceil(self.hearthText:GetStringHeight() or 14) + 10
  else
    self.hearthText:Hide()
  end

  local sideItems = {}
  for _, s in ipairs(vm.side) do
    for _, t in ipairs(VM.OpenTasks(s)) do
      sideItems[#sideItems + 1] = { text = t.text or "", kind = t.kind, ctx = { stepIndex = s.index, task = t } }
    end
  end
  y = layoutSection(self, self.sideTitle, self.sideRows, L("ON_THE_SIDE"), sideItems, y)

  local nextItems = {}
  for _, s in ipairs(vm.next) do
    local t = s.tasks[1]
    nextItems[#nextItems + 1] = {
      text = t and t.text or (s.title or ""), kind = t and t.kind or "note",
      ctx = { stepIndex = s.index, preview = true },
    }
  end
  y = layoutSection(self, self.nextTitle, self.nextRows, L("NEXT_UP"), nextItems, y)

  -- Zurück nur, wenn es einen früheren besuchten Schritt gibt
  local canBack = ns.History and ns.History.Back(self:HistoryList(), self.previewCursor, cur) ~= nil
  self.prevButton:SetEnabled(canBack and true or false)
  self.prevButton:SetAlpha(canBack and 1 or 0.4)

  local contentH = math.max(1, y)
  self.content:SetHeight(contentH)
  self.scroll.contentHeight = contentH

  local fixed = self.sizing and f:GetHeight() or ns.db.window.height
  local height, scrollH = VM.WindowHeight(contentH, {
    top = top, footer = H.footer, fixedHeight = fixed, maxHeight = H.maxHeight,
  })
  self.scroll:SetHeight(scrollH)
  self:ApplyHeight(height)
  if contentH <= scrollH then self.scroll:SetVerticalScroll(0) end

  -- Weiter-Knopf wird am Guide-Ende zu „Nächster Guide“
  local atEnd = not vm.isPreview and vm.main and guide and vm.main.index == guide.stepCount and guide.next
  self.nextIsGuide = atEnd and true or false
  self.nextButton:SetLabel(self.nextIsGuide and L("NEXT_GUIDE") or L("NEXT"))
end

-- Vorschau / Verlauf ------------------------------------------------------------
function GW:HistoryList()
  local h = ns.cdb and ns.cdb.history
  local guide = ns.Adapter:GetGuide()
  if type(h) == "table" and guide and h.key == guide.key then return h.list end
  return {}
end

function GW:ShowPreview(index, cursor)
  if index == ns.Adapter:GetCurrentIndex() then return self:ExitPreview() end
  local guide = ns.Adapter:GetGuide()
  self.previewIndex, self.previewCursor = index, cursor
  self.previewKey = guide and guide.key
  self.scroll:SetVerticalScroll(0)
  self:Refresh()
end

function GW:ExitPreview()
  self.previewIndex, self.previewCursor = nil, nil
  self:Refresh()
end

function GW:Back()
  local list = self:HistoryList()
  local c = ns.History.Back(list, self.previewCursor, ns.Adapter:GetCurrentIndex())
  if c then self:ShowPreview(list[c], c) end
end

function GW:Forward()
  local list = self:HistoryList()
  local c = ns.History.Forward(list, self.previewCursor, ns.Adapter:GetCurrentIndex())
  if c then self:ShowPreview(list[c], c) else self:ExitPreview() end
end

function GW:JumpToPreview()
  local index = self.previewIndex
  self.previewIndex, self.previewCursor = nil, nil
  if index then ns.Adapter:GoToStep(index) end
  self:Refresh()
end

-- Höhe setzen; jede echte Änderung meldet WINDOW_MOVED (Andock-Leiste folgt)
function GW:ApplyHeight(h)
  local f = self.frame
  if not self.sizing then f:SetHeight(h) end
  local w, hh = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
  if w ~= self.lastW or hh ~= self.lastH then
    self.lastW, self.lastH = w, hh
    ns.Fire(ns.E.WINDOW_MOVED)
  end
end

-- Nach dem Ziehen setzt WoW einen eigenen Ankerpunkt; wir verankern sofort an
-- TOPLEFT, damit die Höhe nach unten wächst (nicht erst nach /reload).
function GW:StopMoving()
  self.frame:StopMovingOrSizing()
  savePoint(self.frame, ns.db.window)
  applyPoint(self.frame, ns.db.window.point)
  ns.Fire(ns.E.WINDOW_MOVED)
end

function GW:StopSizing()
  if not self.sizing then return end
  local f = self.frame
  f:StopMovingOrSizing()
  self.sizing = false
  ns.db.window.width = clampWidth(math.floor(f:GetWidth() + 0.5))
  ns.db.window.height = math.max(VM.MIN_H, math.floor(f:GetHeight() + 0.5))
  savePoint(f, ns.db.window)
  applyPoint(f, ns.db.window.point)
  self:Refresh()
  ns.Fire(ns.E.WINDOW_MOVED)
end

function GW:ResetSize()
  ns.db.window.width, ns.db.window.height = nil, nil
  self:Refresh()
  ns.Fire(ns.E.WINDOW_MOVED)
end

-- Zustände ---------------------------------------------------------------------
function GW:SetCollapsed(collapsed)
  ns.db.window.collapsed = collapsed and true or false
  self:Refresh()
end

function GW:Toggle()
  if not self.frame then return end
  local show = not self.frame:IsShown()
  self.frame:SetShown(show)
  ns.db.window.shown = show
  if show then self:Refresh() end
end

-- Schriftgröße und Hintergrund-Deckkraft aus den Einstellungen anwenden
function GW:ApplyAppearance()
  if not self.frame then return end
  W.ApplyFontScale(W.FontScale())
  local a = ns.db.window.bgAlpha or 1
  self.frame:SetFill("bg", a)
  self.frame:SetBorder("border", a)
  if self.frame._shadow then self.frame._shadow:SetAlpha(0.45 * a) end
  self.card:SetFill("card", a)
  ns.Fire(ns.E.APPEARANCE_CHANGED)
  self:Refresh()
end

function GW:ApplyScale()
  if self.frame then self.frame:SetScale(ns.db.window.scale or 1) end
  ns.Fire(ns.E.WINDOW_MOVED) -- Pixelgröße ändert sich: Leiste neu andocken
end

function GW:ResetPosition()
  if not self.frame then return end
  ns.db.window.point = nil
  ns.ApplyDefaults(ns.db, ns.DEFAULTS)
  applyPoint(self.frame, ns.db.window.point)
  ns.Fire(ns.E.WINDOW_MOVED)
end

-- Einstellungs-Popup (Zahnrad) --------------------------------------------------
local SCALES = { 0.8, 0.9, 1.0, 1.1, 1.25 }

local function nextScale(current)
  for i, s in ipairs(SCALES) do
    if math.abs(s - (current or 1)) < 0.01 then return SCALES[i % #SCALES + 1] end
  end
  return 1.0
end

function GW:OpenSettings(anchor)
  local p = self.settings
  if not p then
    p = W.Panel(UIParent, Theme.RADIUS.card, "card", "border")
    p:SetFrameStrata("DIALOG")
    p:SetWidth(220)
    p:EnableMouse(true)
    p:Hide()
    self.settings = p
    _G.RestedUISettingsPopup = p
    tinsert(UISpecialFrames, "RestedUISettingsPopup")

    local rows = {
      { label = function() return L("FOCUS_MODE") end, get = function() return ns.db.focus.enabled end,
        toggle = function() if ns.FocusBar then ns.FocusBar:SetEnabled(not ns.db.focus.enabled) end end },
      { label = function() return L("LOCK") end, get = function() return ns.db.window.locked end,
        toggle = function() ns.db.window.locked = not ns.db.window.locked; GW:Refresh() end },
      { label = function() return L("SCALE") .. ": " .. math.floor((ns.db.window.scale or 1) * 100 + 0.5) .. " %" end,
        get = function() return nil end,
        toggle = function() ns.db.window.scale = nextScale(ns.db.window.scale); GW:ApplyScale() end },
      { label = function() return L("FONT_SIZE") .. ": " .. L("FONT_" .. (ns.db.window.fontSize or "normal")) end,
        get = function() return nil end,
        toggle = function()
          ns.db.window.fontSize = ns.Cycle(ns.FONT_SIZES, ns.db.window.fontSize)
          GW:ApplyAppearance()
        end },
      { label = function() return L("OPACITY") .. ": " .. math.floor((ns.db.window.bgAlpha or 1) * 100 + 0.5) .. " %" end,
        get = function() return nil end,
        toggle = function()
          ns.db.window.bgAlpha = ns.Cycle(ns.BG_ALPHAS, ns.db.window.bgAlpha)
          GW:ApplyAppearance()
        end },
      { label = function() return string.format(L("NEXT_COUNT"), ns.db.window.nextCount or 3) end,
        get = function() return nil end,
        toggle = function()
          ns.db.window.nextCount = ns.Cycle(ns.NEXT_COUNTS, ns.db.window.nextCount)
          GW:Refresh()
        end },
      { label = function() return L("SHOW_SIDE") end, get = function() return ns.db.window.showSide ~= false end,
        toggle = function() ns.db.window.showSide = ns.db.window.showSide == false; GW:Refresh() end },
      { label = function() return L("MAP_PREVIEW") end, get = function() return ns.db.window.mapPreview ~= false end,
        toggle = function() ns.db.window.mapPreview = ns.db.window.mapPreview == false; GW:Refresh() end },
      { label = function() return L("RESET_SIZE") end, get = function() return nil end,
        toggle = function() GW:ResetSize() end },
      { label = function() return L("OPT_ALL_SETTINGS") end, get = function() return nil end,
        toggle = function()
          if GW.settings then GW.settings:Hide() end
          if ns.OptionsWindow then ns.OptionsWindow:Open() end
        end },
      { label = function() return L("NAV_ARROW") end, get = function() return ns.db.nav.arrow end,
        toggle = function()
          ns.db.nav.arrow = not ns.db.nav.arrow
          if ns.navigationReady then ns.Adapter:SetRXPNavigationVisible(not ns.db.nav.arrow) end
          if ns.MapOverlay then ns.MapOverlay:Schedule() end
        end },
      { label = function() return L("NAV_MAPLINE") end, get = function() return ns.db.nav.mapLine end,
        toggle = function()
          ns.db.nav.mapLine = not ns.db.nav.mapLine
          if ns.MapOverlay then ns.MapOverlay:Schedule() end
        end },
      { label = function() return L("NAV_AREAS") end, get = function() return ns.db.nav.areas end,
        toggle = function()
          ns.db.nav.areas = not ns.db.nav.areas
          if ns.MapOverlay then ns.MapOverlay:Schedule() end
        end },
      { label = function() return L("SHOW_RXP") end, get = function() return ns.db.showRXPWindow end,
        toggle = function() ns.SetRXPWindowShown(not ns.db.showRXPWindow) end },
    }
    p.rows = {}
    for i, def in ipairs(rows) do
      local b = CreateFrame("Button", nil, p)
      b:SetHeight(28)
      b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 28)
      b:SetPoint("RIGHT", -8, 0)
      b.dot = b:CreateTexture(nil, "ARTWORK")
      b.dot:SetTexture(Theme.TEX.circle)
      b.dot:SetSize(10, 10)
      b.dot:SetPoint("LEFT", 4, 0)
      b.text = W.Text(b, 12, "regular", "text")
      b.text:SetPoint("LEFT", 22, 0)
      b.hl = b:CreateTexture(nil, "HIGHLIGHT")
      b.hl:SetAllPoints()
      b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
      b.hl:SetVertexColor(1, 1, 1, 0.04)
      b.def = def
      b:SetScript("OnClick", function(self) self.def.toggle(); GW:UpdateSettings() end)
      p.rows[i] = b
    end
    p:SetHeight(16 + #rows * 28)
  end
  if p:IsShown() then p:Hide(); return end
  p:ClearAllPoints()
  p:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
  self:UpdateSettings()
  p:Show()
end

function GW:UpdateSettings()
  local p = self.settings
  if not p then return end
  for _, b in ipairs(p.rows) do
    b.text:SetText(b.def.label())
    local on = b.def.get()
    if on == nil then
      b.dot:SetVertexColor(Theme.RGBA("muted", 0.5))
    else
      b.dot:SetVertexColor(Theme.RGBA(on and "gold" or "surface"))
    end
  end
end
