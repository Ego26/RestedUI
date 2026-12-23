local ADDON, ns = ...

-- Hauptfenster: zeigt den aktuellen RestedXP-Schritt im RestedUI-Look.
local GW = {}
ns.GuideWindow = GW

local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local H = VM.H
local CARD_X = 10
local CARD_PAD = 12
local COMPACT_PAD = 8 -- Ansicht „Kompakt“: Rand oben/unten statt Kopf und Fuß
local PORTRAIT = 56 -- NPC-3D-Porträt
local TEXT_X = 34 -- Badge (24, W.BADGE_SIZE) + Abstand
local DIM_ALPHA = 0.45 -- abgehakte, erledigte oder abgeblendete Zeilen

-- Ort der Schrittkarte als Vergleichswert (Pfeil springt im Schritt weiter → Karte neu)
local function locKey(loc)
  return loc and string.format("%s:%.2f:%.2f", tostring(loc.mapID), loc.x or 0, loc.y or 0) or nil
end
-- Aufbau Jetzt / Nebenbei / Danach: Überschrift jedes Blocks über seiner Karte
local SECTION_HEAD = 20
-- Questkopf und Einzug der Aufgaben darunter; Streifen links hält Kopf und Aufgaben einer Quest zusammen
local GROUP_HEAD, GROUP_INDENT, STRIPE_W = 22, 12, 3

local function L(key) return ns.L[key] end

local zoneName = ns.Text.MapName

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

-- dy: Ansicht „Kompakt“ rückt das Fenster um die obere Leiste nach unten (GW:PlaceWindow)
local function applyPoint(frame, point, dy)
  frame:ClearAllPoints()
  local p = point or ns.DEFAULTS.window.point
  frame:SetPoint(p[1], UIParent, p[3], p[4], p[5] - (dy or 0))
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

-- Karte über die volle Breite (width, sonst Fensterbreite) bei y in den Inhalt setzen → Kartenbreite
local function placeCard(self, card, y, width)
  local w = (width or self:GetWidth()) - 2 * CARD_X
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", self.content, "TOPLEFT", CARD_X, -y)
  card:SetWidth(w)
  return w
end

-- 1-px-Linie in der Farbe token (Theme, Standard „sep“), mit eigener Deckkraft, falls angegeben
local function hairline(parent, token, alpha)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetTexture("Interface\\Buttons\\WHITE8X8")
  t:SetVertexColor(Theme.RGBA(token or "sep", alpha))
  t:SetHeight(1)
  return t
end
GW.Hairline = hairline

-- Trennlinie oben an einer Zeile
local function topSeparator(row, token, alpha)
  local t = hairline(row, token, alpha)
  t:SetPoint("TOPLEFT", 0, 0)
  t:SetPoint("TOPRIGHT", 0, 0)
  return t
end

-- Symbol einer Zeile neu zeichnen: row.badgeKind, auf Wunsch in row.badgeColor (Questfarbe in „Danach“)
local function paintBadge(row)
  row.badge:SetKind(row.badgeKind or "note")
  local c = row.badgeColor
  if c then
    row.badge:SetFill(c, 0.2)
    row.badge.icon:SetVertexColor(Theme.RGBA(c))
    row.badge.glyph:SetTextColor(Theme.RGBA(c))
  end
  row.badge:SetAlpha(1)
end

-- Haken auf dem Symbol (Nutzerwunsch, wie Zygor): Klick hakt von Hand ab bzw. nimmt den Haken zurück
-- (RestedXPs Kästchen), Maus darüber zeigt den Haken schon blass. row.tickState "open"/"ticked",
-- row.tickTasks = Aufgaben dahinter (eine Aufgabe oder ein ganzer Schritt in „Danach“)
local function attachTick(row)
  local b = CreateFrame("Button", nil, row)
  b:SetAllPoints(row.badge)
  b:SetFrameLevel(row:GetFrameLevel() + 3)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", function()
    if row.tickState == "open" then row.badge:SetKind("done"); row.badge:SetAlpha(0.6) end
    if GameTooltip then
      GameTooltip:SetOwner(b, "ANCHOR_LEFT")
      GameTooltip:SetText(L(row.tickState == "ticked" and "UNTICK_TIP" or "TICK_TIP"), 1, 1, 1)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function()
    paintBadge(row)
    if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
  end)
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then return row:GetScript("OnClick")(row, button) end -- Menü wie auf der Zeile
    if row.tickState ~= "open" and row.tickState ~= "ticked" then return end
    if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    local on = row.tickState == "open"
    for _, t in ipairs(VM.TickTargets(row.tickTasks, on)) do
      if row.keepTicked and GW.sideKeep then GW.sideKeep[t] = true end
      ns.Adapter:SetTaskSkipped(t, on)
    end
  end)
  b:Hide()
  row.tick = b
end

-- Haken-Zustand einer Zeile setzen; abgehakt zeigt den Haken statt des Symbols
local function setTick(row, state, tasks)
  row.tickState, row.tickTasks = state, tasks
  row.tick:SetShown(state == "open" or state == "ticked")
  if state == "done" or state == "ticked" then row.badgeKind, row.badgeColor = "done", nil end
end

-- „Click here …“-Zeile (RestedXPs .link): Linksklick öffnet RestedXPs Fenster zum Kopieren der Adresse
-- (Reddit: mit RestedUI tat der Klick nichts). Tooltip nur bei solchen Zeilen
function GW.LinkTip(task)
  return task and task.url and L("LINK_TIP") or nil
end

local function openLink(task)
  if task and task.url and ns.Adapter and ns.Adapter.OpenLink then return ns.Adapter:OpenLink(task) end
  return false
end

-- Zeile mit Gegenständen (Spec 2026-12-11): Shift-Klick in den Chat, bei offenem Auktionshaus Suche dort;
-- true, wenn der Klick damit erledigt ist – sonst bleibt alles wie bisher
local function itemClick(row, task, button)
  local S = ns.Shopping
  if not (S and task and task.items) then return false end
  return S.Click(row, task.items, button)
end

local function showItemTip(row, task, lead)
  local S = ns.Shopping
  if not (S and task and task.items and S.Enabled()) then return false end
  return S.ShowTooltip(row, task.items, lead)
end

-- Linksklick ist für „Pfeil auf dieses Ziel“ reserviert; Rechtsklick = Menü
-- Sammelzeile „N Ziele erledigt“: Linksklick klappt die erledigten Ziele auf und zu
function GW.TaskRowClick(row, button)
  if button == "LeftButton" and row.summary then
    GW.showDone = not GW.showDone
    GW:Refresh()
  elseif button == "LeftButton" then
    if not itemClick(row, row.task, button) then openLink(row.task) end
  elseif button == "RightButton" and row.task and ns.ContextMenu then
    ns.ContextMenu:Open({ stepIndex = row.stepIndex, task = row.task })
  end
end

-- Zeile in „Nebenbei“/„Danach“: Rechtsklick = Menü, Linksklick in „Danach“ = Vorschau, sonst Adresse
function GW.SmallRowClick(row, button)
  local ctx = row.ctx
  if not ctx then return end
  if button == "RightButton" then
    if ns.ContextMenu then ns.ContextMenu:Open({ stepIndex = ctx.stepIndex, task = ctx.task }) end
  elseif ctx.preview then
    GW:ShowPreview(ctx.stepIndex)
  elseif not itemClick(row, ctx.task, button) then
    openLink(ctx.task)
  end
end

local function showLinkTip(row, task)
  local tip = GW.LinkTip(task)
  if not (tip and GameTooltip) then return false end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:SetText(tip, 1, 1, 1, 1, true)
  GameTooltip:AddLine(task.url, 0.7, 0.7, 0.75, true)
  GameTooltip:Show()
  return true
end

local function hideTip(row)
  if GameTooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

local function createTaskRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row.sep = topSeparator(row)
  row.badge = W.Badge(row)
  row.badge:SetPoint("TOPLEFT", 2, -3) -- Mitte auf Höhe der ersten Textzeile
  attachTick(row)
  row.text = W.Text(row, 13, "regular", "text")
  row.text:SetPoint("TOPLEFT", TEXT_X, -7)
  -- Fortschritt eines Questziels rechts („4/10“), Guide-Text dazu klein darunter
  row.count = W.Text(row, 12, "semibold", "muted")
  row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -8)
  row.count:SetJustifyH("RIGHT")
  row.note = W.Text(row, 11, "regular", "muted")
  row.note:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 0, -3)
  row.note:SetJustifyH("LEFT")
  -- Ruf für Abgabe/Annahme (ns.RepCheck): fehlt → orange mit Leiste und eigenem Stand,
  -- erreicht → grüner Haken
  row.rep = W.Text(row, 11, "semibold", "warn")
  row.rep:SetJustifyH("LEFT")
  row.rep:Hide()
  row.repIcon = row:CreateTexture(nil, "ARTWORK")
  ns.W.SetIcon(row.repIcon, Theme.Icon("done"), 11)
  row.repIcon:SetVertexColor(Theme.RGBA("turnin"))
  row.repIcon:Hide()
  row.repTrack = row:CreateTexture(nil, "ARTWORK")
  row.repTrack:SetTexture("Interface\\Buttons\\WHITE8X8")
  row.repTrack:SetVertexColor(Theme.RGBA("surface"))
  row.repTrack:SetHeight(4)
  row.repTrack:Hide()
  row.repFill = row:CreateTexture(nil, "OVERLAY")
  row.repFill:SetTexture("Interface\\Buttons\\WHITE8X8")
  row.repFill:SetVertexColor(Theme.RGBA("warn"))
  row.repFill:SetHeight(4)
  row.repFill:Hide()
  row.repDetail = W.Text(row, 11, "regular", "muted")
  row.repDetail:SetJustifyH("LEFT")
  row.repDetail:Hide()
  -- Gruppe auf demselben Schritt: Stand der anderen an diesem Ziel
  row.party = W.Text(row, 11, "regular", "muted")
  row.party:SetJustifyH("LEFT")
  row.party:Hide()
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", GW.TaskRowClick)
  row:SetScript("OnEnter", function(self)
    if not showLinkTip(self, self.task) then showItemTip(self, self.task) end
  end)
  row:SetScript("OnLeave", hideTip)
  return row
end

-- „Nebenbei“ nach Quest (Spieltest): Überschrift mit Punkt in der Questfarbe (wie auf der Karte)
-- Questkopf über den Aufgaben einer Quest (Name in der Questfarbe); Klick öffnet sie im Questlog
local function createGroupHead(parent)
  local f = CreateFrame("Button", nil, parent)
  f.text = W.Text(f, 12, "semibold", "text")
  f.text:SetPoint("LEFT", f, "LEFT", 0, 0)
  f.text:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  f.text:SetJustifyH("LEFT")
  f.text:SetWordWrap(false)
  f:SetScript("OnEnter", function(b)
    if not (GameTooltip and b.questId) then return end
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetText(b.title or "", 1, 1, 1)
    local inLog = ns.QuestState and ns.QuestState:IsInLog(b.questId)
    GameTooltip:AddLine(L(inLog and "QUEST_OPEN_TIP" or "QUEST_NOT_IN_LOG"), 0.7, 0.7, 0.75)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function(b)
    if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
  end)
  f:SetScript("OnClick", function(b)
    if ns.QuestState and b.questId then ns.QuestState:OpenInLog(b.questId) end
  end)
  return f
end

local function placeQuestHead(headPool, parent, x, y, width, block)
  local head = acquire(headPool, parent)
  head:ClearAllPoints()
  head:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
  head:SetSize(width, GROUP_HEAD)
  head.text:SetTextColor(Theme.RGBA(block.color or "text"))
  head.text:SetText(block.title)
  head.questId, head.title = block.questId, block.title
  return GROUP_HEAD
end

-- senkrechter Streifen, der Kopf und Aufgaben einer Quest zusammenhält
local function createStripe(parent)
  local f = CreateFrame("Frame", nil, parent)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetTexture("Interface\\Buttons\\WHITE8X8")
  f.tex:SetAllPoints()
  return f
end

local function placeStripe(stripePool, parent, x, top, bottom, color)
  local line = acquire(stripePool, parent)
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -top)
  line:SetSize(STRIPE_W, math.max(1, bottom - top))
  line.tex:SetVertexColor(Theme.RGBA(color or "muted", 0.9))
end

-- Questname: Spiel (Questlog), sonst Questdaten (Questie/Guides)
local function questTitle(id)
  local api = C_QuestLog and C_QuestLog.GetTitleForQuestID
  if api then
    local ok, t = pcall(api, id)
    if ok and type(t) == "string" and t ~= "" then return t end
  end
  local QD = ns.QuestData
  local ok, q = pcall(function() return QD and QD:GetQuest(id) end)
  return ok and q and q.name or nil
end

-- Zeile in „Nebenbei“/„Danach“: Rechtsklick = Menü, Linksklick in „Danach“ = Vorschau
local function createSmallRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", GW.SmallRowClick)
  -- wie die Aufgaben der Schrittkarte (Spieltest: Symbole und Text saßen anders als oben)
  row.sep = topSeparator(row)
  row.badge = W.Badge(row)
  -- volle Größe (Spieltest: bei 80 % waren die Symbole nicht zu erkennen)
  row.badge:SetScale(1)
  row.badge:SetPoint("TOPLEFT", 2, -3) -- Mitte auf Höhe der ersten Textzeile
  attachTick(row)
  -- bis zu drei Zeilen (Spieltest: zwei schnitten zu oft ab); noch länger → voller Text beim Darüberfahren
  row.text = W.Text(row, 13, "regular", "muted")
  row.text:SetPoint("TOPLEFT", TEXT_X, -7)
  -- „Hierhin zeigt der Pfeil“ (Nebenbei-Schritt mit dem Pfeilziel)
  row.mark = row:CreateTexture(nil, "OVERLAY")
  row.mark:SetTexture(Theme.TEX.arrow)
  row.mark:SetSize(12, 12)
  row.mark:SetPoint("TOPRIGHT", -2, -8)
  row.mark:SetVertexColor(Theme.RGBA("gold"))
  row.mark:Hide()
  row.text:SetJustifyV("TOP")
  row.text:SetWordWrap(true)
  if row.text.SetMaxLines then pcall(row.text.SetMaxLines, row.text, 3) end
  row:SetScript("OnEnter", function(self)
    if self.ctx and not self.ctx.preview and showLinkTip(self, self.ctx.task) then return end
    local cut = self.text.IsTruncated and self.text:IsTruncated()
    if self.ctx and not self.ctx.preview and showItemTip(self, self.ctx.task, cut and self.text:GetText() or nil) then
      return
    end
    if not (GameTooltip and cut) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.text:GetText() or "", 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function(self)
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
  return row
end

-- für die Karten neben dem Schritt (UI/WindowCards.lua): gemeinsame Maße und Hilfen
GW.private = {
  CARD_X = CARD_X, CARD_PAD = CARD_PAD, L = L, zoneName = zoneName, pool = pool, acquire = acquire,
  releaseAll = releaseAll, placeCard = placeCard, hairline = hairline, topSeparator = topSeparator,
}

-- Aufbau -----------------------------------------------------------------------
-- Kopf: Logo, Guide-Titel (öffnet das Guide-Menü), Zahnrad, Einklappen; darunter der Fortschrittsbalken
local function buildHeader(self, f)
  local header = CreateFrame("Frame", nil, f)
  self.header = header
  header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:SetHeight(H.header)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() if not ns.db.window.locked then f:StartMoving() end end)
  header:SetScript("OnDragStop", function() GW:StopMoving() end)

  local logo = header:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(Theme.TEX.logoSmall)
  logo:SetSize(22, 22)
  logo:SetPoint("LEFT", 14, 2)

  local collapse = W.FollowOpacity(W.Button(header, "–", "icon", function() GW:SetCollapsed(not ns.db.window.collapsed) end))
  collapse:SetPoint("RIGHT", -12, 2)
  self.collapseButton = collapse

  local gear = W.FollowOpacity(W.Button(header, "", "icon", function(btn) GW:OpenSettings(btn) end))
  self.gearButton = gear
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
  -- Kopf zeigt nur den Guide-Titel; „Schritt x von y“ steht mittig im Fortschrittsbalken
  self.title = W.Text(titleBtn, 14, "semibold", "heading")
  self.title:SetPoint("LEFT", 0, 0); self.title:SetPoint("RIGHT")
  self.title:SetWordWrap(false)
  self.titleButton = titleBtn
  -- Nutzer-Kommentar „wo wähle ich einen anderen Guide?“: Winkel ▾ hinter dem Titel und Tooltip zeigen,
  -- dass der Titel das Guide-Menü öffnet (Schalter guideHint)
  self.titleCaret = titleBtn:CreateTexture(nil, "ARTWORK")
  self.titleCaret:SetVertexColor(Theme.RGBA("muted"))
  titleBtn:SetScript("OnEnter", function(btn)
    if ns.db.window.guideHint == false then return end
    GW.titleCaret:SetVertexColor(Theme.RGBA("text"))
    if GameTooltip then
      GameTooltip:SetOwner(btn, "ANCHOR_BOTTOMLEFT")
      GameTooltip:SetText(L("TITLE_TIP"), 1, 1, 1)
      GameTooltip:Show()
    end
  end)
  titleBtn:SetScript("OnLeave", function(btn)
    GW.titleCaret:SetVertexColor(Theme.RGBA("muted"))
    if GameTooltip and GameTooltip:IsOwned(btn) then GameTooltip:Hide() end
  end)

  -- Fortschritt mit „Schritt x von y“; Klick öffnet die Schrittliste
  self.progress = W.FollowOpacity(W.ProgressPill(f, 16))
  self.progress:SetPoint("TOPLEFT", 14, -(H.header + 2))
  self.progress:SetPoint("TOPRIGHT", -14, -(H.header + 2))
  self.progress:SetScript("OnClick", function(btn) if ns.StepList then ns.StepList:Toggle(btn) end end)
  self.stepLabel = self.progress.label

  -- Guide-Tabs (Schalter guideTabs): eigene Zeile zwischen Kopf und Balken; Lage setzt PlaceChrome
  if ns.GuideTabs then
    self.tabBar = ns.GuideTabs:Create(f)
    self.tabBar:Hide()
  end
end

-- Inhalt (scrollbar); gibt die Inhaltsfläche zurück
local function buildScroll(self, f)
  local scroll = CreateFrame("ScrollFrame", nil, f)
  scroll:SetPoint("TOPLEFT", 0, -self:TopHeight())
  scroll:SetPoint("TOPRIGHT", 0, -self:TopHeight())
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
  self.scrollDecor = W.ScrollDecor(scroll, function() return scroll.contentHeight end, "bg", CARD_X)
  return content
end

-- Hauptkarte: Porträt, NPC-Name, Chip; dazu die Zeilen-Pools aller Karten
local function buildStepCard(self, content)
  local card = W.Panel(content, Theme.RADIUS.card, "card", "sep")
  card:EnableMouse(true)
  card:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and GW.vm and GW.vm.main and ns.ContextMenu then
      ns.ContextMenu:Open({ stepIndex = GW.vm.main.index })
    end
  end)
  self.card = card

  local portrait = W.Panel(card, Theme.RADIUS.card, "card", "gold")
  portrait:SetSize(PORTRAIT, PORTRAIT)
  portrait:SetPoint("TOPLEFT", CARD_PAD, -CARD_PAD)
  local model = CreateFrame("PlayerModel", nil, portrait)
  model:SetPoint("TOPLEFT", 2, -2)
  model:SetPoint("BOTTOMRIGHT", -2, 2)
  self.portrait, self.model = portrait, model

  self.npcName = W.Text(card, 15, "semibold", "heading")
  self.npcName:SetWordWrap(false)
  self.chip = W.Chip(card)

  self.taskRows = pool(createTaskRow)
  self.sideRows = pool(createSmallRow)
  self.groupHeads = pool(createGroupHead)
  self.sideStripes = pool(createStripe)
  self.nextStripes = pool(createStripe)
  self.cardHeads = pool(createGroupHead)
  self.cardStripes = pool(createStripe)
  self.nextRows = pool(createSmallRow)
end

local function buildPreviewBar(self, content)
  -- Vorschau-Kopf (Zygor-artiges „Zurück“: früheren Schritt ansehen, ohne RestedXP zu ändern)
  local pv = CreateFrame("Frame", nil, content)
  pv:SetHeight(H.previewBar)
  pv.text = W.Text(pv, 11, "semibold", "gold")
  pv.text:SetPoint("TOPLEFT", 14, -4)
  pv.jump = W.FollowOpacity(W.Button(pv, L("JUMP_HERE"), "primary", function() GW:JumpToPreview() end))
  pv.jump:SetPoint("TOPLEFT", 10, -22)
  pv.jump:SetPoint("RIGHT", pv, "CENTER", -4, 0)
  pv.back = W.FollowOpacity(W.Button(pv, L("BACK_TO_CURRENT"), "secondary", function() GW:ExitPreview() end))
  pv.back:SetPoint("TOPLEFT", pv, "TOP", 4, -22)
  pv.back:SetPoint("TOPRIGHT", -10, -22)
  pv:Hide()
  self.previewBar = pv
end

local function buildFlightBar(self, content)
  -- Flugleiste (Nutzer-Kommentar: Fluguhr fehlte): Flugsymbol, „Flug nach … · 1:42“, dünner Fortschritt;
  -- zählt selbst herunter, ohne das Fenster neu aufzubauen
  local fb = CreateFrame("Frame", nil, content)
  fb:SetHeight(H.flightBar)
  fb.icon = fb:CreateTexture(nil, "ARTWORK")
  ns.W.SetIcon(fb.icon, Theme.Icon("fly"), 14)
  fb.icon:SetVertexColor(Theme.RGBA("turnin"))
  fb.icon:SetPoint("LEFT", 16, 2)
  fb.text = W.Text(fb, 12, "semibold", "text")
  fb.text:SetPoint("LEFT", fb.icon, "RIGHT", 8, 0)
  fb.text:SetPoint("RIGHT", fb, "RIGHT", -14, 2)
  fb.text:SetWordWrap(false)
  fb.track = fb:CreateTexture(nil, "ARTWORK")
  fb.track:SetTexture("Interface\\Buttons\\WHITE8X8")
  fb.track:SetVertexColor(Theme.RGBA("surface"))
  fb.track:SetHeight(2)
  fb.track:SetPoint("BOTTOMLEFT", 14, 4)
  fb.track:SetPoint("BOTTOMRIGHT", -14, 4)
  fb.fill = fb:CreateTexture(nil, "OVERLAY")
  fb.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
  fb.fill:SetVertexColor(Theme.RGBA("turnin"))
  fb.fill:SetHeight(2)
  fb.fill:SetPoint("BOTTOMLEFT", fb.track, "BOTTOMLEFT", 0, 0)
  function fb:Update()
    local text, frac = VM.FlightLine(ns.FlightTimes and ns.FlightTimes:Current())
    self.text:SetText(text or L("FLIGHT_UNKNOWN"))
    local w = self.track:GetWidth() or 0
    self.fill:SetShown(frac ~= nil and w > 0)
    if frac and w > 0 then self.fill:SetWidth(math.max(1, w * frac)) end
  end
  local acc = 0
  fb:SetScript("OnUpdate", function(self, elapsed)
    acc = acc + elapsed
    if acc < 0.5 then return end
    acc = 0
    self:Update()
  end)
  fb:Hide()
  self.flightBar = fb
end

local function buildSideAndNext(self, content)
  -- „Nebenbei“ und „Danach“ je auf einer Karte wie der Schritt (Spieltest: Hintergrund passte nicht)
  self.sideCard = W.Panel(content, Theme.RADIUS.card, "card", "sep")
  self.sideCard:Hide()
  self.nextCard = W.Panel(content, Theme.RADIUS.card, "card", "sep")
  self.nextCard:Hide()
  self.sideTitle = W.Text(self.sideCard, 12, "semibold", "headingMuted")
  -- Überschrift über dem aktuellen Schritt („Jetzt · Schritt 50“), Stil wie „Nebenbei“ und „Danach“
  self.nowTitle = W.Text(content, 12, "semibold", "headingMuted")
  self.nowTitle:Hide()
  -- „Nebenbei“ oben (Schalter): Kopfzeile klappt die Aufgaben auf und zu
  self.sideCaret = self.sideCard:CreateTexture(nil, "OVERLAY")
  self.sideCaret:SetVertexColor(Theme.RGBA("muted"))
  self.sideCaret:Hide()
  local st = CreateFrame("Button", nil, self.sideCard)
  -- Überschriftzeile über der Karte
  st:SetPoint("BOTTOMLEFT", self.sideCard, "TOPLEFT", 0, 0)
  st:SetPoint("BOTTOMRIGHT", self.sideCard, "TOPRIGHT", 0, 0)
  st:SetHeight(SECTION_HEAD)
  st:SetScript("OnClick", function()
    ns.db.window.sideOpen = not ns.db.window.sideOpen
    GW:Refresh()
  end)
  st:SetScript("OnEnter", function()
    GW.sideTitle:SetTextColor(Theme.RGBA("text")); GW.sideCaret:SetVertexColor(Theme.RGBA("text"))
  end)
  st:SetScript("OnLeave", function()
    GW.sideTitle:SetTextColor(Theme.RGBA("headingMuted")); GW.sideCaret:SetVertexColor(Theme.RGBA("muted"))
  end)
  st:Hide()
  self.sideToggle = st
  self.nextTitle = W.Text(self.nextCard, 12, "semibold", "headingMuted")
end

local function buildEmpty(self, f)
  -- Kein Guide
  local empty = CreateFrame("Frame", nil, f)
  empty:SetPoint("TOPLEFT", 0, -self:TopHeight())
  empty:SetPoint("TOPRIGHT", 0, -self:TopHeight())
  empty:SetHeight(H.noguideBody)
  local emptyText = W.Text(empty, 13, "regular", "muted")
  emptyText:SetPoint("TOP", 0, 0) -- Block ohne eigene Ränder; Lage rechnet VM.EmptyLayout
  emptyText:SetJustifyH("CENTER")
  emptyText:SetText(L("NO_GUIDE"))
  local choose = W.Button(empty, L("CHOOSE_GUIDE"), "primary", function(btn) if ns.GuideMenu then ns.GuideMenu:Open(btn) end end)
  choose:SetSize(160, 28)
  choose:SetPoint("TOP", emptyText, "BOTTOM", 0, -14)
  self.empty, self.emptyText, self.chooseButton = empty, emptyText, choose
end

local function buildFooter(self, f)
  -- Fuß
  local footer = CreateFrame("Frame", nil, f)
  footer:SetPoint("BOTTOMLEFT"); footer:SetPoint("BOTTOMRIGHT"); footer:SetHeight(H.footer)
  self.prevButton = W.FollowOpacity(W.Button(footer, L("PREV"), "secondary", function() GW:Back() end))
  self.prevButton:SetPoint("LEFT", 12, 2)
  self.prevButton:SetPoint("RIGHT", footer, "CENTER", -4, 2)
  self.nextButton = W.Button(footer, L("NEXT"), "primary", function(btn) GW:Next(btn) end)
  W.FollowOpacity(self.nextButton)
  self.nextButton:SetPoint("LEFT", footer, "CENTER", 4, 2)
  self.nextButton:SetPoint("RIGHT", -12, 2)
  self.footer = footer
end

local function buildGrip(self, f)
  local footer = self.footer
  -- Größe per Ecke rechts unten
  f:SetResizable(true)
  if f.SetResizeBounds then
    f:SetResizeBounds(VM.MIN_W, VM.MIN_H, VM.MAX_W, UIParent:GetHeight())
  else
    if f.SetMinResize then f:SetMinResize(VM.MIN_W, VM.MIN_H) end
    if f.SetMaxResize then f:SetMaxResize(VM.MAX_W, UIParent:GetHeight()) end
  end
  -- Griff ganz innerhalb der runden Ecke (Radius 14; Spieltest: die eckige Grafik ragte über die Rundung),
  -- greifbar bleibt die ganze Ecke
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(11, 11)
  grip:SetPoint("BOTTOMRIGHT", -5, 5)
  grip:SetHitRectInsets(-4, -5, -4, -5)
  grip:SetFrameLevel(footer:GetFrameLevel() + 5)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetScript("OnMouseDown", function()
    if ns.db.window.locked then return end
    GW:StartSizing()
  end)
  grip:SetScript("OnMouseUp", function() GW:StopSizing() end)
  self.grip = grip
end

local function buildShells(self, f)
  -- Ansicht „Kompakt“: Kopf und Balken erscheinen bei Maus über dem Fenster, „Danach“ und die Knöpfe
  -- darunter (Mockup) – der Schritt selbst bleibt an seiner Stelle
  self.shellTop = W.Panel(f, Theme.RADIUS.window, "bg", "border")
  self.shellTop:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 4)
  self.shellTop:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 4)
  self.shellTop:SetHeight(self:TopHeight())
  -- Leisten selbst fangen keine Klicks (Spieltest: Guide-Titel und Schrittliste waren nicht klickbar);
  -- ob die Maus darüber ist, sagt IsMouseOver trotzdem
  self.shellTop:EnableMouse(false)
  self.shellTop:Hide()
  self.shellBottom = W.Panel(f, Theme.RADIUS.window, "bg", "border")
  self.shellBottom:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
  self.shellBottom:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -4)
  self.shellBottom:SetHeight(H.footer)
  self.shellBottom:EnableMouse(false)
  self.shellBottom:Hide()
end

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

  buildHeader(self, f)
  local content = buildScroll(self, f)
  buildStepCard(self, content)
  buildPreviewBar(self, content)
  buildFlightBar(self, content)
  self:BuildCharCard(content)
  self:BuildPrestep(content)
  self:BuildHearthHint(content)
  buildSideAndNext(self, content)
  self:BuildPartyCard(content)
  self:BuildDepCard(content)
  self:BuildFinishedCard(content)
  buildEmpty(self, f)
  buildFooter(self, f)
  buildGrip(self, f)
  buildShells(self, f)

  -- Spieltest: Ziehen ruckelte (bei jedem Größen-Ereignis kompletter Neuaufbau samt RestedXP-/Questie-
  -- Abfragen). Jetzt: nur vormerken; neu angeordnet wird höchstens ~30×/s mit gemerkten Daten.
  -- HookScript: im Blizzard-Look hängt hier schon die Rahmen-Anpassung (BackdropTemplateMixin)
  f:HookScript("OnSizeChanged", function() if GW.sizing then GW.sizePending = true end end)

  local refresh = ns.Coalesce(function() GW:Refresh() end)
  for _, e in ipairs({ "GUIDE_CHANGED", "STEP_CHANGED", "TASKS_UPDATED", "PRESTEP_CHANGED", "FLIGHT_CHANGED" }) do
    ns.On(ns.E[e], refresh)
  end
  -- Pfeil wechselt auf/von einem Nebenbei-Schritt: Markierung in der Liste nachziehen
  ns.On(ns.E.NAV_CHANGED, function()
    if GW.vm and GW:ArrowSideStep() ~= GW.arrowSide then GW:Refresh(); return end
    -- Pfeil springt im selben Schritt zum nächsten Ort: Karte in der Schrittkarte zieht mit
    local main = GW.vm and GW.vm.main
    if main and locKey(GW:CardLocation(main)) ~= GW.cardLocKey then GW:Refresh() end
  end)

  f:SetShown(ns.WindowShown())
  self:ApplyAppearance() -- ruft Refresh
  return f
end

-- Layout ---------------------------------------------------------------------
-- Blöcke einer Aufgabenzeile, von oben nach unten. Jeder hängt unter below und gibt zurück: zusätzliche Höhe,
-- neues unterstes Element.

-- Hinweise unter dem Aufgabentext (Questziel-Notizen)
local function layoutTaskNotes(row, item, width, below)
  local notes = {}
  for _, n in ipairs(item.notes or {}) do notes[#notes + 1] = n.text or "" end
  if #notes == 0 then
    row.note:SetText("")
    row.note:Hide()
    return 0, below
  end
  row.note:SetWidth(width - TEXT_X - 2)
  row.note:SetText(table.concat(notes, "\n"))
  row.note:Show()
  return math.ceil((row.note:GetStringHeight() or 12) + 3), row.note
end

-- Ruf- bzw. Fortschrittsziel: Zeile (erreicht: grüner Haken, blass), schmale Leiste wie der Rufbalken des Spiels,
-- Stand darunter
local function layoutTaskRep(row, rep, width, below)
  row.repIcon:Hide(); row.repTrack:Hide(); row.repFill:Hide(); row.repDetail:Hide()
  if row.repBtn then row.repBtn:Hide() end
  if not rep then
    row.rep:SetText("")
    row.rep:Hide()
    return 0, below
  end
  local h, textW = 0, width - TEXT_X - 2
  row.rep:ClearAllPoints()
  if rep.met then
    row.repIcon:ClearAllPoints()
    row.repIcon:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -4)
    row.repIcon:Show()
    row.rep:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 16, -3)
    row.rep:SetWidth(textW - 16)
    row.rep:SetTextColor(Theme.RGBA("turnin"))
    row.rep:SetAlpha(0.85)
  else
    row.rep:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -3)
    row.rep:SetWidth(textW)
    row.rep:SetTextColor(Theme.RGBA("warn"))
    row.rep:SetAlpha(1)
  end
  -- Farmschritt/Rufziel: die Aufgabe nennt das Ziel schon, dann nur Leiste und Stand
  if rep.title then
    row.rep:SetText(rep.title)
    row.rep:Show()
    h = h + math.ceil((row.rep:GetStringHeight() or 12) + 3)
    below = row.rep
  else
    row.rep:SetText("")
    row.rep:Hide()
  end
  -- Knopf unter dem Hinweis („Reise überspringen“)
  if rep.action then
    if not row.repBtn then
      row.repBtn = W.FollowOpacity(W.Button(row, "", "secondary", function(b) if b.run then b.run() end end))
      row.repBtn:SetHeight(22)
    end
    local b = row.repBtn
    b.run = rep.action.run
    b.label:SetText(rep.action.label or "")
    b:SetWidth(math.ceil((b.label:GetStringWidth() or 80) + 24))
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", below, "BOTTOMLEFT", rep.met and rep.title and -16 or 0, -5)
    b:Show()
    h = h + 27
    below = b
  end
  if rep.met then return h, below end
  -- Stand in der aktuellen Stufe
  if rep.progress then
    row.repTrack:ClearAllPoints()
    row.repTrack:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -5)
    row.repTrack:SetWidth(textW)
    row.repTrack:Show()
    row.repFill:ClearAllPoints()
    row.repFill:SetPoint("TOPLEFT", row.repTrack, "TOPLEFT", 0, 0)
    row.repFill:SetWidth(math.max(1, textW * rep.progress))
    row.repFill:SetVertexColor(Theme.RGBA(rep.tone or "warn"))
    row.repFill:Show()
    h = h + 9
    below = row.repTrack
  end
  if rep.detail then
    row.repDetail:ClearAllPoints()
    row.repDetail:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -4)
    row.repDetail:SetWidth(textW)
    row.repDetail:SetText(rep.detail)
    row.repDetail:Show()
    h = h + math.ceil((row.repDetail:GetStringHeight() or 12) + 4)
    below = row.repDetail
  end
  return h, below
end

-- Gruppe: wer bei diesem Ziel wie weit ist
local function layoutTaskParty(row, item, width, below)
  local partyText = item.party and ns.Party and ns.Party.ProgressText(item.party, ns.Party.ClassHex, Theme.Hex("turnin"))
  if not partyText then
    row.party:SetText("")
    row.party:Hide()
    return 0, below
  end
  row.party:ClearAllPoints()
  row.party:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -3)
  row.party:SetWidth(width - TEXT_X - 2)
  row.party:SetText(partyText)
  row.party:Show()
  return math.ceil((row.party:GetStringHeight() or 12) + 3), row.party
end

-- item: {task} (Zeile wie bisher), Questziel {task, name, count, notes} oder Sammelzeile {summary, text}
local function layoutTaskRow(row, item, width)
  local task = item.task
  row.task, row.summary = task, item.summary
  -- item.tick: Haken-Zustand (nur mit „Abhaken per Klick“)
  row.badgeKind = (item.summary or (task and task.completed)) and "done" or task.icon or task.kind
  row.badgeColor = nil
  setTick(row, item.tick, { task })
  paintBadge(row)
  local countW = 0
  if item.count then
    row.count:SetText(item.count)
    row.count:Show()
    countW = math.ceil(row.count:GetStringWidth() or 0) + 8
  else
    row.count:Hide()
  end
  row.text:SetWidth(width - TEXT_X - 2 - countW)
  row.text:SetText(item.summary and item.text or item.name or (task and task.text) or "")
  local h = math.ceil((row.text:GetStringHeight() or 14) + 14)
  local add, below = layoutTaskNotes(row, item, width, row.text)
  h = h + add
  add, below = layoutTaskRep(row, item.rep, width, below)
  h = h + add
  h = h + layoutTaskParty(row, item, width, below)
  h = math.max(H.task, h)
  row:SetHeight(h)
  local dim = task and (task.completed or task.skipped)
  row:SetAlpha(item.summary and 0.6 or dim and DIM_ALPHA or 1)
  return h
end

-- partyRows: Gruppe (ns.Party.Rows), einmal je Aufbau gelesen; nil in der Vorschau
-- 3D-Porträt des NPCs; nur bei anderem NPC neu laden: SetCreature bei jeder Aktualisierung (RestedXP ~2 s,
-- Ruhestein-Ticker 5 s) ließ das Modell blinken → ob ein Modell steht
local function loadPortrait(self, npc)
  -- Kreatur noch nicht im Cache → Modell leer (kein FileID): dann erneut versuchen
  local hasApi = self.model.GetModelFileID ~= nil
  local okF, fid
  if hasApi then okF, fid = pcall(self.model.GetModelFileID, self.model) end
  if not VM.ModelNeedsLoad(self.modelId, npc.id, okF, fid, hasApi) then return true end
  local id, model = npc.id, self.model
  local function zoom() if model.SetPortraitZoom then model:SetPortraitZoom(0.85) end end
  local ok
  if ns.CreatureCache then
    -- Kreatur unbekannt (noch nie in Sichtweite) → beim Server anfragen und nachladen
    ok = ns.CreatureCache.Load(model, id, function() return self.modelId == id end,
      function(loadedOk) if loadedOk then zoom() end end)
  else
    ok = pcall(model.SetCreature, model, id)
  end
  if ok then zoom() end
  self.modelId = ok and id or nil
  return ok
end

-- Name wie im Spiel (Forever weicht von RestedXPs Übersetzung ab: „Stormpike“ statt „Sturmlanze“)
local function npcGameName(npc)
  local shown = npc and npc.name
  if shown and npc.id and ns.CreatureCache then
    local okG, game = pcall(ns.CreatureCache.Name, npc.id)
    if okG and game then shown = game end
  end
  return shown
end

-- Titel des NPCs (z. B. „Gastwirt“): zuerst wie im Spiel (deutsch), dann Questie (oft englisch), sonst
-- selbst gelernt (unter RestedXPs Namen oder dem Namen im Spiel, shown)
local function npcSubtitle(npc, shown)
  if not npc then return nil end
  local sub
  if npc.id and ns.CreatureCache then
    local okS, s = pcall(ns.CreatureCache.Sub, npc.id)
    sub = okS and s or nil
  end
  if not sub and npc.id and ns.QuestieData and ns.QuestieData:IsAvailable() then
    sub = ns.QuestieData:GetNpcSubName(npc.id)
  end
  if not sub and npc.name and ns.NpcBook then
    sub = ns.NpcBook.SubByName(ns.gdb.npcs, npc.name) or ns.NpcBook.SubByName(ns.gdb.npcs, shown)
  end
  return sub
end

-- Gruppe: Stand der Mitglieder auf demselben Schritt je Ziel (nur aktueller Schritt, keine Vorschau)
-- → { [task] = Stand }
local function partyProgress(main, partyRows)
  local partyOf = {}
  if not (partyRows and #partyRows > 0 and main.index == ns.Adapter:GetCurrentIndex()) then return partyOf end
  local names, objTasks = {}, {}
  for _, t in ipairs(main.tasks or {}) do
    if (t.kind == "complete" or t.kind == "collect") and not t.info then
      names[#names + 1] = (VM.ObjectiveName(t.text))
      objTasks[#names] = t
    end
  end
  local prog = ns.Party.TaskProgress(partyRows, names)
  for i, t in ipairs(objTasks) do if #prog[i] > 0 then partyOf[t] = prog[i] end end
  return partyOf
end

-- Hinweiszeile unter einer Aufgabe (erste, die zutrifft) → { met, title?, tone?, progress?, detail? } oder nil
local function taskHint(task)
  local hint
  -- Flug in das Gebiet, in dem du schon bist (ns.TravelStep, Spieltest Tanaris): grüne Zeile mit „Reise überspringen“
  if ns.TravelStep and ns.Adapter.AlreadyThere then
    local okT, th = pcall(ns.TravelStep.Hint, task, function(s) return ns.Adapter:AlreadyThere(s) end, ns.L)
    if okT and th then
      th.action.run = function() ns.Adapter:NextStep() end
      hint = th
    end
  end
  -- Abgabe/Annahme, für die der Ruf noch nicht reicht (Spieltest Uthek die Weise)
  if not hint and ns.RepCheck then
    local okRep, rep = pcall(ns.RepCheck.ForTask, ns.RepCheck, task)
    hint = okRep and rep or nil
    -- Fehler nicht verschlucken (Spieltest: Hinweis fehlte ohne jede Meldung), einmal melden
    if not okRep and not GW.repErrorShown then
      GW.repErrorShown = true
      if ns.ReportError then ns.ReportError(rep) end
    end
  end
  -- XP-Farmschritt: eigener Stand und wie viele Gegner noch fehlen (Schalter „XP-Fortschritt“)
  if not hint and ns.XPGoal and ns.db.window.xpProgress ~= false then
    local okXP, xp = pcall(ns.XPGoal.ForTask, ns.XPGoal, task)
    if okXP then hint = xp end
  end
  -- Ruhestein-Schritt zu einem anderen Ort als dem Heimatort (Spieltest: „nach Die Nijelspitze“,
  -- Heimatort Beutebucht): orange Zeile wie bei fehlendem Ruf
  if not hint and ns.Hearth and ns.Hearth.TaskWarning then
    local warn = ns.Hearth.TaskWarning(task, ns.Hearth.Bind(), L("HEARTH_WRONG_BIND"))
    if warn then hint = { met = false, title = warn } end
  end
  -- Boot/Zeppelin/Flug zum Heimatort, Ruhestein bereit (Spieltest: im Fenster stand nur „Nehmt das Boot“):
  -- grüne Zeile „Schneller: Ruhestein nach Booty Bay“
  if not hint and ns.Hearth and ns.Hearth.TripTask then
    local okT, trip = pcall(ns.Hearth.TripTask, { { tasks = { task } } })
    if okT and trip then hint = { met = true, title = string.format(L("HEARTH_BOAT_HINT"), ns.Hearth.Bind() or "?") } end
  end
  return hint
end

-- Zeilen der Schrittkarte: Ziele zuerst (wie Zygor) mit Fortschritt, Gruppe, Haken und Hinweis, Guide-Text
-- darunter; Erledigtes als eine Sammelzeile (aufklappbar). „Abhaken per Klick“: erledigte Ziele bleiben
-- abgehakt an ihrer Stelle, keine Sammelzeile
local function objectiveItems(main, partyRows)
  local ticks = ns.db.window.ticks ~= false
  local items, done = VM.ObjectiveRows(main.tasks, ticks)
  local partyOf = partyProgress(main, partyRows)
  for _, it in ipairs(items) do
    if it.task and it.name then it.party = partyOf[it.task] end
    if ticks then it.tick = VM.TickState(it.task) end
    if it.task then it.rep = taskHint(it.task) end
  end
  if GW.showDoneStep ~= main.index then GW.showDone, GW.showDoneStep = false, main.index end
  if #done > 0 then
    items[#items + 1] = { summary = true, text = #done == 1 and ns.L.OBJECTIVES_DONE_ONE
      or string.format(ns.L.OBJECTIVES_DONE, #done) }
    if GW.showDone then
      for _, o in ipairs(done) do
        items[#items + 1] = { task = o.task, name = o.name, count = o.count, party = partyOf[o.task] }
      end
    end
  end
  return items
end

-- Ort der Schrittkarte (Karte, Zone): Ort des Schritts bzw. Gebiet (Rundweg), beim aktuellen Schritt der Ort, zu
-- dem der Pfeil gerade führt (VM.CardLocation)
function GW:CardLocation(main)
  local A = ns.Adapter
  local okT, target = pcall(function() return A.GetArrowTarget and A:GetArrowTarget() or nil end)
  return VM.CardLocation(main.location or main.area, main.index, okT and target or nil, self.vm and self.vm.isPreview)
end

-- Kartenausschnitt des Ziels unter den Aufgaben der Schrittkarte (ab Höhe inner) → neue Höhe
local function layoutMapPreview(self, card, main, loc, inner, innerW)
  if not (loc and loc.mapID and loc.x and loc.y and ns.db.window.mapPreview ~= false and ns.MapPreview) then
    if self.mapPreview then self.mapPreview:Hide() end
    return inner
  end
  if not self.mapPreview then
    self.mapPreview = ns.MapPreview:Create(card)
    local a = ns.db.window.bgAlpha or 1
    ns.MapPreview.SetCardAlpha(self.mapPreview, GW.CardAlpha(a))
    ns.MapPreview.SetTileAlpha(self.mapPreview, a)
  end
  local mp = self.mapPreview
  mp:ClearAllPoints()
  mp:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -(inner + 6))
  -- Questgebiete der offenen Aufgaben (beim Größe-Messen einmal gesammelt)
  local sc = self.sizing and self.sizeCache
  local areas = sc and sc.areas or {}
  if not (sc and sc.areas) and ns.QuestieData and ns.QuestieData:IsAvailable() and ns.db.nav.areas then
    local colors = self.questColors
    for _, task in ipairs(main.tasks) do
      if not (task.completed or task.skipped) then
        for _, p in ipairs(ns.QuestieData:GetAreaPoints(task, loc.mapID)) do
          areas[#areas + 1] = { x = p.x, y = p.y, color = task.questId and colors[task.questId] or nil }
        end
      end
    end
  end
  if sc then sc.areas = areas end
  -- „Im Gasthaus“/„Im Gebäude“: Gasthaus-Schritt oder selbst gelernt (drinnen angesprochen);
  -- nicht bei Töte-/Sammel-Schritten: dort ist der Name ein Gegner draußen
  local npcName = main.npc and main.npc.name
  local gameName = main.npc and VM.GameName(main.npc.id, nil)
  local indoor = npcName and ns.NpcBook and not ns.NpcBook.FieldStep(main)
    and (ns.NpcBook.IndoorByName(ns.gdb.npcs, npcName) == true
      or (gameName and ns.NpcBook.IndoorByName(ns.gdb.npcs, gameName) == true)) or false
  -- Routenkarte: live (Spieler + Route) nur für den aktuellen Schritt, nicht in der Vorschau
  local ok, shown = pcall(ns.MapPreview.Show, mp, { mapID = loc.mapID, x = loc.x / 100, y = loc.y / 100,
    areas = areas, width = innerW, live = not (self.vm and self.vm.isPreview),
    inn = VM.IsInn(main, self.npcSub), indoor = indoor, patrols = ns.Patrol and ns.Patrol:All() or nil })
  if ok and shown then return inner + 6 + ns.MapPreview.HEIGHT end
  mp:Hide()
  return inner
end

function GW:LayoutCard(main, y, partyRows)
  local card = self.card
  local cardW = placeCard(self, card, y)
  local inner = CARD_PAD
  local innerW = cardW - 2 * CARD_PAD

  local npc, loc = main.npc, self:CardLocation(main)
  self.cardLocKey = locKey(loc)
  if npc or loc then
    local hasModel = npc and npc.id and ns.db.window.portrait ~= false and loadPortrait(self, npc) or false
    self.portrait:SetShown(hasModel)
    local left = hasModel and (CARD_PAD + PORTRAIT + 11) or CARD_PAD
    self.npcName:ClearAllPoints()
    self.npcName:SetPoint("TOPLEFT", card, "TOPLEFT", left, -(CARD_PAD + 6))
    -- Stern rechts im Kopf: NPC des Schritts auswählen und markieren (Taste wie Zygors Aktionsleiste)
    local starW = 0
    if ns.NpcMarker then
      local okS, w = pcall(ns.NpcMarker.Update, ns.NpcMarker, card, main, -CARD_PAD, -(CARD_PAD + 4))
      starW = okS and w or 0
    end
    self.npcName:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD - starW, 0)
    local shown = npcGameName(npc)
    self.npcName:SetText(shown or "")
    self.npcName:SetShown(npc and npc.name and true or false)
    self.chip:ClearAllPoints()
    if npc and npc.name then
      self.chip:SetPoint("TOPLEFT", self.npcName, "BOTTOMLEFT", 0, -5)
    else
      self.chip:SetPoint("TOPLEFT", card, "TOPLEFT", left, -(CARD_PAD + 6))
    end
    -- Titel des NPCs (z. B. „Gastwirt“) vor der Zone: sagt, wo man suchen muss
    local sub = npcSubtitle(npc, shown)
    local zone = loc and zoneName(loc.mapID)
    -- so breit wie die Karte neben dem Porträt Platz hat (bei Stern bis unter den Stern)
    self.chip:SetMaxWidth(cardW - left - CARD_PAD)
    self.chip:SetText((sub and zone) and (sub .. " · " .. zone) or sub or zone)
    self.npcSub = sub
    -- Kopf nur so hoch wie nötig (Spieltest: ohne NPC stand oben eine Porträt-hohe Lücke)
    local nameH = (npc and npc.name) and self.npcName:GetStringHeight() or nil
    local chipH = self.chip:IsShown() and self.chip:GetHeight() or 0
    inner = inner + VM.HeaderHeight(hasModel, nameH, chipH, PORTRAIT) + 10
  else
    self.portrait:Hide(); self.npcName:Hide(); self.chip:Hide()
    if ns.NpcMarker then pcall(ns.NpcMarker.Update, ns.NpcMarker, card, nil) end
  end

  releaseAll(self.taskRows)
  local items = objectiveItems(main, partyRows)
  local showQuest = ns.db.window.questNames ~= false
  -- je Quest ein Block: Name als Kopf (Schalter „Questnamen“), Aufgaben eingerückt, links ein
  -- Streifen in der Kartenfarbe über Kopf und Aufgaben; Aufgaben ohne Quest ohne Kopf und Streifen.
  -- Reihenfolge wie bei RestedXP
  releaseAll(self.cardHeads); releaseAll(self.cardStripes)
  for _, block in ipairs(VM.QuestBlocks(items, questTitle, self.questColors, showQuest)) do
    local indent, top = block.questId and GROUP_INDENT or 0, inner
    if block.title then
      inner = inner + placeQuestHead(self.cardHeads, card, CARD_PAD + indent, inner, innerW - indent, block)
    end
    for k, item in ipairs(block.rows) do
      local row = acquire(self.taskRows, card)
      -- unter dem Questkopf keine Trennlinie: Kopf und erste Aufgabe gehören zusammen
      row.sep:SetShown(not (k == 1 and block.title))
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD + indent, -inner)
      row:SetWidth(innerW - indent)
      row.stepIndex = main.index
      inner = inner + layoutTaskRow(row, item, innerW - indent)
    end
    if block.questId then placeStripe(self.cardStripes, card, CARD_PAD, top + 3, inner - 3, block.color) end
  end

  inner = layoutMapPreview(self, card, main, loc, inner, innerW)

  local h = inner + CARD_PAD
  card:SetHeight(h)
  card:Show()
  return h
end

-- Schritt des Pfeilziels, wenn es ein Nebenbei-Schritt ist (nur Vorschau: keiner)
function GW:ArrowSideStep()
  local vm = self.vm
  if not vm or vm.isPreview then return nil end
  local nav = ns.Navigator and ns.Navigator:GetState()
  return VM.SideTarget(vm.side, ns.NavGoalStep(nav), vm.main and vm.main.index)
end

-- Abschnitt als Karte: Überschrift darüber (wie „Jetzt“), Zeilen mit dem Einzug der Schrittkarte. Die
-- Überschrift bleibt Kind der Karte, damit sie mitwandert („Danach“ unter dem Fenster in Kompakt)
local function openSection(self, card, titleFS, titleText, y)
  local cardW = placeCard(self, card, y + SECTION_HEAD)
  card:Show()
  titleFS:ClearAllPoints()
  titleFS:SetPoint("BOTTOMLEFT", card, "TOPLEFT", CARD_PAD, 5)
  titleFS:SetText(titleText)
  titleFS:Show()
  return CARD_PAD, cardW - 2 * CARD_PAD
end

local function closeSection(card, inner, y)
  local h = inner + CARD_PAD - 4
  card:SetHeight(h)
  return y + SECTION_HEAD + h + 10
end

-- kleine Zeile (Nebenbei, Danach) an x, y füllen → Höhe. o = { text, badge, color?, tick?, tickTasks?, marked?, ctx }
-- Abgehakt bleibt sie blass stehen; marked: Pfeil zeigt auf diese Aufgabe (Symbol, helle Schrift)
local function fillSmallRow(row, card, x, y, w, o)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
  row.badgeKind, row.badgeColor = o.badge, o.color
  setTick(row, o.tick, o.tickTasks)
  paintBadge(row)
  row:SetAlpha((o.tick == "ticked" or o.tick == "done") and DIM_ALPHA or 1)
  row.mark:SetShown(o.marked and true or false)
  row.text:SetTextColor(Theme.RGBA(o.marked and "text" or "muted"))
  row.text:SetWidth(w - TEXT_X - 2 - (o.marked and 16 or 0))
  row.text:SetText(o.text)
  local h = math.max(H.nextRow, math.ceil(row.text:GetStringHeight() or 14) + 14)
  row:SetSize(w, h)
  row.ctx = o.ctx
  return h
end

-- „Nebenbei“ in Gruppen je Quest: Überschrift (Punkt + Name in Questfarbe), Aufgaben eingerückt mit Linie
-- atTop: oben als Leiste mit Anzahl, per Klick auf- und zuklappbar (eingeklappt nur Questnamen)
local function layoutSideGroups(self, groups, y, arrowStep, atTop)
  releaseAll(self.sideRows); releaseAll(self.groupHeads); releaseAll(self.sideStripes)
  local card = self.sideCard
  if #groups == 0 then card:Hide(); return y end
  local outerY = y
  local rowW
  -- Überschrift immer mit Anzahl; oben als Leiste eingeklappt nur Questnamen und Pfeil-Aufgabe
  local open = not atTop or (ns.db.window.sideOpen and true or false)
  -- Questnamen aus: ohne Titel, damit eingeklappt die erste Aufgabe für die Quest steht (sonst leere Karte)
  local showNames = ns.db.window.questNames ~= false
  if not showNames then for _, g in ipairs(groups) do g.title = nil end end
  local count
  groups, count = VM.SideCollapsed(groups, open, arrowStep)
  local title = VM.SideHeading(count)
  if atTop then
    local c = self.sideCaret
    W.SetIcon(c, Theme.Icon("caret"), 10)
    -- Pfeil nach unten = aufklappen, nach oben = zuklappen
    if open then c:SetTexCoord(0, 1, 1, 0) else c:SetTexCoord(0, 1, 0, 1) end
    c:ClearAllPoints()
    c:SetPoint("BOTTOMRIGHT", card, "TOPRIGHT", -CARD_PAD, 7)
    c:Show()
    self.sideToggle:Show()
  else
    self.sideCaret:Hide(); self.sideToggle:Hide()
  end
  y, rowW = openSection(self, card, self.sideTitle, title, y)
  -- wie im Schritt: Questkopf (Schalter „Questnamen“), Aufgaben eingerückt, Streifen in der
  -- Kartenfarbe über Kopf und Aufgaben; ohne Quest weder Kopf noch Streifen
  for _, g in ipairs(groups) do
    local indent, top = g.questId and GROUP_INDENT or 0, y
    if showNames and g.title then
      y = y + placeQuestHead(self.groupHeads, card, CARD_PAD + indent, y, rowW - indent, g)
    end
    for k, it in ipairs(g.items) do
      local row = acquire(self.sideRows, card)
      -- unter dem Questkopf keine Trennlinie: Kopf und erste Aufgabe gehören zusammen
      row.sep:SetShown(not (k == 1 and showNames and g.title))
      -- Haken: abgehakt bleibt die Zeile stehen, bis der Schritt wechselt
      row.keepTicked = true
      -- erste Aufgabe des Nebenbei-Schritts, auf den der Pfeil zeigt
      local marked = arrowStep ~= nil and it.stepIndex == arrowStep
      if marked then arrowStep = nil end
      y = y + fillSmallRow(row, card, CARD_PAD + indent, y, rowW - indent, {
        text = it.text, badge = it.icon or it.kind, marked = marked,
        tick = ns.db.window.ticks ~= false and VM.TickState(it.task) or nil, tickTasks = { it.task },
        ctx = { stepIndex = it.stepIndex, task = it.task } })
    end
    if g.questId and y > top then placeStripe(self.sideStripes, card, CARD_PAD, top + 3, y - 3, g.color) end
    y = y + 4
  end
  return closeSection(card, y, outerY)
end

-- „Danach“: items = Liste von { text, kind, icon?, color?, tick?, tickTasks?, ctx = { stepIndex, task?, preview? } }
local function layoutSection(self, card, titleFS, rowsPool, titleText, items, y)
  releaseAll(rowsPool); releaseAll(self.nextStripes)
  if #items == 0 then card:Hide(); return y end
  local outerY = y
  local inner, rowW = openSection(self, card, titleFS, titleText, y)
  y = inner
  for _, item in ipairs(items) do
    -- „Danach“: Symbol in der Questfarbe – zeigt, zu welcher Quest der Schritt gehört; Haken für den
    -- ganzen Schritt
    local row = acquire(rowsPool, card)
    local h = fillSmallRow(row, card, CARD_PAD, y, rowW, { text = item.text, badge = item.icon or item.kind,
      color = item.color, tick = item.tick, tickTasks = item.tickTasks, ctx = item.ctx })
    -- schmaler Streifen in der Questfarbe (wie Schritt und Nebenbei) im Rand der Karte
    if item.quest then placeStripe(self.nextStripes, card, CARD_PAD - 7, y + 4, y + h - 4, item.color) end
    y = y + h
  end
  return closeSection(card, y, outerY)
end

-- Winkel ▾ direkt hinter dem Titeltext (Schalter guideHint); langer Titel wird davor gekürzt
function GW:UpdateTitleHint()
  local c, t = self.titleCaret, self.title
  if not (c and t) then return end
  local on = ns.db.window.guideHint ~= false
  t:ClearAllPoints()
  t:SetPoint("LEFT", 0, 0)
  t:SetPoint("RIGHT", on and -16 or 0, 0)
  if not on then c:Hide(); return end
  W.SetIcon(c, Theme.Icon("caret"), 10)
  local maxW = (tonumber(self.titleButton:GetWidth()) or 200) - 16
  local w = math.min(math.ceil(t:GetStringWidth() or 0), maxW)
  c:ClearAllPoints()
  c:SetPoint("LEFT", t, "LEFT", w + 5, -1)
  c:Show()
end

-- Daten für den Aufbau holen (beim Ziehen der Größe einmal) und die Vorschau prüfen → vm, guide, cur;
-- nil, solange ein kurzes „kein Guide“ überbrückt wird
function GW:BuildView()
  local A = ns.Adapter
  -- beim Ziehen der Größe: Daten einmal holen und merken, danach nur neu anordnen
  local sc = self.sizing and self.sizeCache
  if sc and not sc.active then
    sc.guide, sc.cur, sc.active = A:GetGuide(), A:GetCurrentIndex(), A:GetActiveSteps()
  end
  local guide = sc and sc.guide or A:GetGuide()
  local cur = sc and sc.cur or A:GetCurrentIndex()
  local active = sc and sc.active or A:GetActiveSteps()
  -- Farbe je Quest (wie Karte): für Kartenvorschau, „Nebenbei“ und „Danach“
  self.questColors = VM.QuestColors(active)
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
  -- in „Nebenbei“ abgehakt: bleibt bis zum nächsten Schritt stehen (Fehlklick zurücknehmbar)
  if self.sideKeepStep ~= cur then self.sideKeep, self.sideKeepStep = {}, cur end
  local vm = VM.Build(guide, active, cur, A:GetUpcomingSteps(fromIndex, nextCount),
    { nextCount = nextCount, showSide = db.showSide ~= false, preview = preview or nil, sideKeep = self.sideKeep })
  -- Spieltest: RestedXP-Profil gewechselt → RestedXP lädt den Guide neu, das Fenster blinkte („kein Guide“).
  -- Kurz ohne Guide: alte Anzeige stehen lassen und danach noch einmal nachsehen.
  local now = GetTime and GetTime() or 0
  if vm.state == "ok" then
    self.okAt = now
  elseif self.vm and self.vm.state == "ok" and VM.HoldGap(self.okAt, now) then
    if not self.holdPending and C_Timer and C_Timer.After then
      self.holdPending = true
      C_Timer.After(VM.GAP_HOLD, function() GW.holdPending = false; GW:Refresh() end)
    end
    return nil
  end
  self.vm = vm
  return vm, guide, cur
end

-- ohne Guide: Hinweis mit „Guide wählen“, darüber die Karte für neue Charaktere
function GW:LayoutEmpty(vm)
  local f = self.frame
  self.scroll:Hide(); self.footer:Hide(); self.empty:Show()
  -- Spieltest: neuer Charakter hat meist noch keinen Guide – der Hinweis gehört auch hierher
  -- nur der Kopf zählt: der Balken darunter ist ohne Guide unsichtbar (Spieltest: Block saß zu tief)
  local base = H.header
  local hint = self:PlaceCharHint(f, base, vm, 8)
  local stored = self.sizing and f:GetHeight() or ns.db.window.height
  local block = math.ceil(self.emptyText:GetStringHeight() or 16) + 14 + math.ceil(self.chooseButton:GetHeight() or 28)
  local height, off = VM.EmptyLayout(stored, base, hint, block)
  self.empty:SetHeight(block)
  self.empty:ClearAllPoints()
  self.empty:SetPoint("TOPLEFT", 0, -off)
  self.empty:SetPoint("TOPRIGHT", 0, -off)
  self:ApplyHeight(height)
end

-- oben im Inhalt: Flugleiste, Karte für neue Charaktere, Vorschau-Leiste → belegte Höhe
function GW:LayoutTopBars(vm)
  local y = 0
  -- im Flug: Flugleiste ganz oben (nicht in der Vorschau)
  local fb = self.flightBar
  if ns.db.window.flightBar ~= false and ns.FlightTimes and ns.FlightTimes.flying and not vm.isPreview
     and VM.FlightLine(ns.FlightTimes:Current()) then
    fb:ClearAllPoints()
    fb:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, 0)
    fb:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    fb:Show()
    fb:Update()
    y = H.flightBar
  else
    fb:Hide()
  end
  -- neuer Charakter: Karte (unter der Flugleiste)
  y = y + self:PlaceCharHint(self.content, y, vm)
  local pv = self.previewBar
  if vm.isPreview then
    pv:ClearAllPoints()
    pv:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -y)
    pv:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    pv.text:SetText(string.format(L("PREVIEW"), vm.main.index))
    pv:Show()
    y = y + H.previewBar
  else
    pv:Hide()
  end
  return y
end

-- „Danach“: kommende Schritte mit Symbol in der Questfarbe; unter dem Fenster (Kompakt mit Maus oder
-- abgesetzt), im Fenster oder gar nicht → neues y
function GW:LayoutNext(vm, parts, y)
  local nextItems = {}
  for _, s in ipairs(vm.next) do
    local t = s.tasks[1]
    local q
    for _, task in ipairs(s.tasks or {}) do if task.questId then q = task.questId break end end
    nextItems[#nextItems + 1] = {
      text = VM.Numbered(t and t.text or (s.title or ""), s.index, ns.db.window.stepNumbers ~= false),
      kind = t and t.kind or "note", icon = t and t.icon,
      color = q and (self.questColors[q] or self.questColors[-q]) or nil, quest = q,
      ctx = { stepIndex = s.index, preview = true },
      tick = ns.db.window.ticks ~= false and VM.StepTickState(s.tasks) or nil, tickTasks = s.tasks,
    }
  end
  if parts.bottom == "outside" then
    -- Kompakt mit Maus oder Normal abgesetzt: „Danach“ und die Knöpfe unter dem Fenster
    if self.nextCard:GetParent() ~= self.shellBottom then
      self.nextCard:SetParent(self.shellBottom)
      self.nextCard:SetFrameLevel(self.shellBottom:GetFrameLevel() + 2)
    end
    local nh = layoutSection(self, self.nextCard, self.nextTitle, self.nextRows, L("NEXT_UP"), nextItems, 0)
    if nh > 0 then
      self.nextCard:ClearAllPoints()
      self.nextCard:SetPoint("TOPLEFT", self.shellBottom, "TOPLEFT", CARD_X, -(COMPACT_PAD + SECTION_HEAD))
      self.nextCard:SetWidth(self:GetWidth() - 2 * CARD_X)
    end
    local sh = (nh > 0 and (COMPACT_PAD + nh - 4) or 0) + H.footer
    if self.shellBottom:GetHeight() ~= sh then
      self.shellBottom:SetHeight(sh)
      ns.Fire(ns.E.WINDOW_MOVED) -- angedockte RestedXP-Fenster richten sich nach der Gesamthöhe
    end
  elseif parts.next then
    self:NextCardHome()
    y = layoutSection(self, self.nextCard, self.nextTitle, self.nextRows, L("NEXT_UP"), nextItems, y)
  else
    releaseAll(self.nextRows)
    self.nextCard:Hide()
  end
  return y
end

-- Weiter-Knopf wird am Guide-Ende zu „Nächster Guide“ (ohne Nachfolger: „Guide wählen“). Maßgeblich ist
-- RestedXPs aktueller Schritt: dessen „Weiter“ bleibt am Ende stehen, solange ein Nebenbei-Schritt offen ist
-- (Spieltest: 94/94, übrig „Fliegt nach Ratchet“, Klick ohne Wirkung)
function GW:UpdateNextButton(vm, guide)
  local atEnd = not vm.isPreview and vm.atLast and guide
  self.nextIsGuide = atEnd and guide.next and true or false
  self.endNoNext = atEnd and not guide.next and true or false
  self.nextButton:SetLabel(self.nextIsGuide and L("NEXT_GUIDE") or self.endNoNext and L("CHOOSE_GUIDE") or L("NEXT"))
  -- am Guide-Ende voll deckend statt nach der Fensterdeckkraft (Spieltest: „wirkt so durchsichtig“)
  local solid = self.nextIsGuide or self.endNoNext
  if self.nextButton._followOpacity == solid then
    self.nextButton._followOpacity = not solid
    self.nextButton:Repaint()
  end
end

-- Kopfzeile: Titel, Schrittzahl, Balken, Einklappen
function GW:RefreshHeader(vm)
  self.title:SetText(vm.title or L("NO_GUIDE"))
  self:UpdateTitleHint()
  self.stepLabel:SetText(vm.stepLabel or "")
  self.progress:SetValue(vm.progress or 0)
  -- ohne Guide kein leerer, klickbarer Balken
  self.progress:SetShown(vm.state == "ok")
  self.collapseButton:SetLabel(ns.db.window.collapsed and "+" or "–")
end

-- Rahmen je Ansicht: Kopf und Knöpfe innen, außen oder versteckt, Tabs, Griff, Lage des Fensters und des
-- Scrollbereichs → parts (VM.CompactParts), top (Abstand des Scrollbereichs oben)
function GW:RefreshChrome(vm, width)
  local f = self.frame
  if not self.sizing then f:SetWidth(width) end
  self.content:SetWidth(width)
  -- Ansicht „Kompakt“: ohne Maus nur der Inhalt; eingeklappt oder ohne Guide wie Normal
  local open = not ns.db.window.collapsed and vm.state == "ok"
  local compact = ns.db.window.view == "compact" and open
  self:WatchHover(compact)
  local parts = VM.CompactParts(compact and "compact" or "normal", self.hovered)
  if self.tabBar then ns.GuideTabs:Update(width) end
  self:PlaceChrome(parts)
  if self.tabBar and parts.top == "hidden" then self.tabBar:Hide() end
  self.progress:SetShown(vm.state == "ok" and parts.top ~= "hidden")
  self.grip:SetShown(not ns.db.window.locked and not ns.db.window.collapsed and not compact)

  -- Kopf außen oder versteckt: Fenster um die obere Leiste tiefer, damit sie dort sitzt, wo sonst der Kopf ist
  local shift = parts.top ~= "inside" and (self:TopHeight() + 4) or 0
  if shift ~= (self.compactShift or 0) then
    self.compactShift = shift
    self:PlaceWindow()
    ns.Fire(ns.E.WINDOW_MOVED)
  end

  local top = parts.top == "inside" and self:TopHeight() or COMPACT_PAD
  if self.scrollTop ~= top then
    self.scrollTop = top
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -top)
    self.scroll:SetPoint("TOPRIGHT", 0, -top)
  end
  return parts, top
end

-- „Jetzt“: Überschrift über allem zum aktuellen Schritt (Vorschritt, Karte, Ruhestein, Bevor du gehst, Gruppe)
function GW:LayoutNowHeading(vm, y)
  if not vm.main then
    self.nowTitle:Hide()
    return y
  end
  self.nowTitle:ClearAllPoints()
  self.nowTitle:SetPoint("BOTTOMLEFT", self.content, "TOPLEFT", CARD_X + CARD_PAD, -(y + SECTION_HEAD - 5))
  self.nowTitle:SetText(VM.NowHeading(vm.main.index, vm.isPreview))
  self.nowTitle:Show()
  return y + SECTION_HEAD
end

-- Gruppe: einmal lesen, für die Ziele der Karte und die Gruppen-Karte (nicht in der Vorschau)
local function readParty(vm)
  if vm.isPreview or not ns.Party then return nil end
  local okP, rows = pcall(ns.Party.Rows, ns.Party)
  return okP and rows or nil
end

-- Inhalt von oben nach unten → Höhe des Inhalts
function GW:LayoutBody(vm, cur, parts, width)
  local y = self:LayoutTopBars(vm)

  -- „Nebenbei“ oben als schmale Leiste (Schalter, Nutzer-Kommentar: stand zu weit unten)
  local sideTop = ns.db.window.sideTop ~= false
  ns.db.window.sideOpen = VM.SideOpenAfter(ns.db.window.sideOpen, self.sideStep, cur)
  self.sideStep = cur
  self.arrowSide = self:ArrowSideStep()
  if sideTop then
    y = layoutSideGroups(self, VM.SideGroups(vm.side, questTitle, self.questColors, self.sideKeep), y, self.arrowSide, true)
  end

  y = self:LayoutNowHeading(vm, y)

  -- Vorschritt: fehlende Quest vor dem RestedXP-Schritt
  local presteps = (not vm.isPreview and ns.QuestService) and ns.QuestService.presteps or {}
  if presteps[1] then
    y = y + self:LayoutPrestep(presteps[1], #presteps - 1, y, width) + 10
  else
    self.prestep:Hide()
  end

  local partyRows = readParty(vm)
  if vm.finished then
    y = y + (self.finishPad or 0)
    y = y + self:LayoutFinished(vm.finished, y, width) + 10
  elseif self.finishedCard then
    self.finishedCard:Hide()
  end
  if vm.main then
    y = y + self:LayoutCard(vm.main, y, partyRows) + 10
  else
    self.card:Hide()
    releaseAll(self.taskRows)
  end

  y = self:LayoutHearthHint(vm, cur, y, width)

  -- „Bevor du gehst“: nur für den aktuellen Schritt, im Ort mit Gasthaus und weitem Ziel
  local depState = not vm.isPreview and ns.Departure and ns.Departure.state
  if depState and depState.visible then
    y = y + self:LayoutDeparture(depState, y, width) + 10
  elseif self.depCard then
    self.depCard:Hide()
  end

  -- Gruppe: wer auf welchem Schritt ist
  if partyRows and #partyRows > 0 then
    y = y + self:LayoutParty(partyRows, y, width) + 10
  elseif self.partyCard then
    self.partyCard:Hide()
  end

  -- „Nebenbei“ nach Quest gruppiert, Farbe je Quest wie auf der Karte (Spieltest)
  if not sideTop then
    y = layoutSideGroups(self, VM.SideGroups(vm.side, questTitle, self.questColors, self.sideKeep), y, self.arrowSide)
  end

  -- „Aufräumen · …“ nur, wenn es etwas gibt (ns.CleanupUI)
  if ns.CleanupUI then
    local okC, ny = pcall(ns.CleanupUI.Layout, ns.CleanupUI, self, vm, y, width)
    if okC then y = ny elseif ns.ReportError then ns.ReportError(ny) end
  end

  return self:LayoutNext(vm, parts, y)
end

-- Zurück nur, wenn es einen früheren besuchten Schritt gibt
function GW:UpdateBackButton(cur)
  local canBack = ns.History and ns.History.Back(self:HistoryList(), self.previewCursor, cur) ~= nil
  self.prevButton:SetEnabled(canBack and true or false)
  self.prevButton:SetAlpha(canBack and 1 or 0.4)
end

-- Höhe von Inhalt, Scrollbereich und Fenster.
-- gespeichert wird die Höhe der Normal-Ansicht mit allem im Fenster; Kompakt und „abgesetzt“ ziehen Kopf
-- bzw. Knöpfe ab (Spieltest: mit fester Höhe wurde Kompakt sonst kaum kürzer); ohne feste Höhe so hoch
-- wie der Inhalt
function GW:FitHeight(y, parts, top)
  local contentH = math.max(1, y)
  self.content:SetHeight(contentH)
  self.scroll.contentHeight = contentH
  local fixed = self.sizing and self.frame:GetHeight() or VM.ChromeFixed(ns.db.window.height, parts, self:ChromeDims())
  local height, scrollH = VM.WindowHeight(contentH, {
    top = top, footer = parts.bottom == "inside" and H.footer or COMPACT_PAD, fixedHeight = fixed,
    maxHeight = H.maxHeight,
    -- „Danach“ unter dem Fenster füllt nichts mehr auf: eigene Höhe nur als Obergrenze (Spieltest: unten leer);
    -- beim Ziehen an der Ecke genau die gezogene Höhe
    fit = parts.bottom ~= "inside" and not self.sizing,
  })
  self.scroll:SetHeight(scrollH)
  self:ApplyHeight(height)
  if contentH <= scrollH then self.scroll:SetVerticalScroll(0) end
  self.scrollDecor:Update()
end

function GW:Refresh()
  if not self.frame then return end
  local vm, guide, cur = self:BuildView()
  if not vm then return end

  self:RefreshHeader(vm)
  local width = self:GetWidth()
  local parts, top = self:RefreshChrome(vm, width)
  if ns.db.window.collapsed then
    self.scroll:Hide(); self.empty:Hide(); self.footer:Hide()
    self:ApplyHeight(top)
    return
  end
  if vm.state ~= "ok" then self:LayoutEmpty(vm); return end
  self.empty:Hide(); self.scroll:Show(); self.footer:SetShown(parts.bottom ~= "hidden")

  self.finishPad = 0
  local y = self:LayoutBody(vm, cur, parts, width)
  self:UpdateBackButton(cur)
  self:FitHeight(y, parts, top)
  -- Abschluss senkrecht mittig im freien Platz (Nutzerwunsch: „immer mittig, je nachdem wie groß das Fenster ist“)
  if vm.finished then
    local pad = VM.CenterPad(self.scroll:GetHeight(), y)
    if pad > 0 then
      self.finishPad = pad
      y = self:LayoutBody(vm, cur, parts, width)
      self:FitHeight(y, parts, top)
    end
  end
  self:UpdateNextButton(vm, guide)
end

-- Ansicht „Kompakt“ ---------------------------------------------------------------
function GW:ChromeDims()
  return { top = self:TopHeight(), footer = H.footer, pad = COMPACT_PAD }
end

-- Guide-Tabs: Höhe ihrer Zeile (0 = Schalter aus, kein Guide oder noch kein Tab)
function GW:TabsHeight()
  local GT = ns.GuideTabs
  return (self.tabBar and GT and GT:Enabled() and #GT:State().list > 0) and H.tabs or 0
end

-- obere Leiste: Kopf, Tabs, Fortschrittsbalken
function GW:TopHeight()
  return H.header + self:TabsHeight() + H.progress
end

-- Kopf/Balken (parts.top) und Knöpfe (parts.bottom) innen, versteckt oder in den Leisten außen
function GW:PlaceChrome(parts)
  local tabsH = self:TabsHeight()
  local key = parts.top .. "/" .. parts.bottom .. "/" .. tabsH
  if self.chromeState == key then return end
  self.chromeState, self.chromeParts = key, parts
  local f, header, progress, footer = self.frame, self.header, self.progress, self.footer
  local up = parts.top == "outside" and self.shellTop or f
  header:SetParent(up)
  header:ClearAllPoints()
  header:SetPoint("TOPLEFT", up, "TOPLEFT"); header:SetPoint("TOPRIGHT", up, "TOPRIGHT")
  progress:SetParent(up)
  progress:ClearAllPoints()
  progress:SetPoint("TOPLEFT", up, "TOPLEFT", 14, -(H.header + tabsH + 2))
  progress:SetPoint("TOPRIGHT", up, "TOPRIGHT", -14, -(H.header + tabsH + 2))
  if self.tabBar then
    self.tabBar:SetParent(up)
    self.tabBar:ClearAllPoints()
    self.tabBar:SetPoint("TOPLEFT", up, "TOPLEFT", 0, -H.header)
    self.tabBar:SetPoint("TOPRIGHT", up, "TOPRIGHT", 0, -H.header)
    self.tabBar:SetFrameLevel(up:GetFrameLevel() + 5)
  end
  self.shellTop:SetHeight(self:TopHeight())
  local down = parts.bottom == "outside" and self.shellBottom or f
  footer:SetParent(down)
  footer:ClearAllPoints()
  footer:SetPoint("BOTTOMLEFT", down, "BOTTOMLEFT"); footer:SetPoint("BOTTOMRIGHT", down, "BOTTOMRIGHT")
  -- Knöpfe immer über ihrer Fläche (nach SetParent sonst gleiche Ebene wie die Leiste)
  header:SetFrameLevel(up:GetFrameLevel() + 5)
  progress:SetFrameLevel(up:GetFrameLevel() + 5)
  footer:SetFrameLevel(down:GetFrameLevel() + 5)
  self.grip:SetFrameLevel(footer:GetFrameLevel() + 5)
  header:SetShown(parts.top ~= "hidden")
  self.shellTop:SetShown(parts.top == "outside")
  self.shellBottom:SetShown(parts.bottom == "outside")
  -- „Danach“ gehört außer bei „außen“ wieder in den Inhalt
  if parts.bottom ~= "outside" then self:NextCardHome() end
  ns.Fire(ns.E.WINDOW_MOVED)
end

-- „Danach“ zurück in den Inhalt (nach Kompakt mit Maus), wieder über dem Inhalt
function GW:NextCardHome()
  local card = self.nextCard
  if card:GetParent() == self.content then return end
  card:SetParent(self.content)
  card:SetFrameLevel(self.content:GetFrameLevel() + 1)
end

-- offene Menüs des Fensters halten Kopf und Knöpfe sichtbar
local POPUPS = { "RestedUISettingsPopup", "RestedUIGuideMenu", "RestedUIStepList", "RestedUIContextMenu",
  "RestedUIOptionList", "RestedUICleanup" }
local function popupOpen()
  for _, name in ipairs(POPUPS) do
    local p = _G[name]
    if p and p.IsShown and p:IsShown() then return true end
  end
  return false
end

-- Maus über Fenster oder Leisten? Kurz nachlaufen lassen, damit der Weg zwischen Fenster und Leiste nicht
-- zuklappt; bei einem Wechsel neu aufbauen
local HOVER_GRACE, HOVER_TICK = 0.4, 0.1
function GW:WatchHover(on)
  self.hoverDriver = self.hoverDriver or CreateFrame("Frame")
  local d = self.hoverDriver
  if not on then
    if d:GetScript("OnUpdate") then d:SetScript("OnUpdate", nil) end
    self.hovered, self.hoverUntil = false, nil
    return
  end
  if d:GetScript("OnUpdate") then return end
  local acc = 0
  d:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < HOVER_TICK then return end
    acc = 0
    local f, top, bottom = GW.frame, GW.shellTop, GW.shellBottom
    local over = f:IsShown() and (f:IsMouseOver() or (top:IsShown() and top:IsMouseOver())
      or (bottom:IsShown() and bottom:IsMouseOver()) or popupOpen())
    local now = GetTime()
    if over then GW.hoverUntil = now + HOVER_GRACE end
    local want = now < (GW.hoverUntil or 0)
    if want ~= (GW.hovered or false) then
      GW.hovered = want
      GW:Refresh()
    end
  end)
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
  if ns.MapOverlay and ns.MapOverlay.Schedule then ns.MapOverlay:Schedule() end -- Karte folgt der Vorschau
end

function GW:ExitPreview()
  local was = self.previewIndex
  self.previewIndex, self.previewCursor = nil, nil
  self:Refresh()
  if was and ns.MapOverlay and ns.MapOverlay.Schedule then ns.MapOverlay:Schedule() end
end

function GW:Back()
  local list = self:HistoryList()
  local c = ns.History.Back(list, self.previewCursor, ns.Adapter:GetCurrentIndex())
  if c then self:ShowPreview(list[c], c) end
end

-- Fuß-Knopf „Weiter“ und die Taste dazu: in der Vorschau vorwärts, am Guide-Ende der nächste Guide (ohne
-- nächsten das Guide-Menü), sonst der nächste Schritt
function GW:Next(anchor)
  if self.previewIndex then self:Forward()
  elseif self.nextIsGuide then ns.Adapter:LoadNextGuide()
  elseif self.endNoNext then self:ChooseGuide(anchor)
  else ns.Adapter:NextStep() end
end

-- Tasten, die etwas im Fenster zeigen (Zurück, Guide wählen): Fenster zurückholen, auch aus dem Fokus-Modus
function GW:Reveal()
  if not self.frame then return false end
  self:LeaveFocus()
  if ns.db.window.shown == false then self:SetShown(true) end
  return true
end

function GW:ChooseGuide(anchor)
  if not (self:Reveal() and ns.GuideMenu) then return end
  ns.GuideMenu:Open(anchor or self.titleButton)
end

function GW:Forward()
  local list = self:HistoryList()
  local c = ns.History.Forward(list, self.previewCursor, ns.Adapter:GetCurrentIndex())
  if c then self:ShowPreview(list[c], c) else self:ExitPreview() end
end

-- Klick auf einen Kartenpunkt: Fenster zeigen (ausgeklappt), den Schritt als Vorschau
-- (aktueller Schritt: normale Ansicht)
function GW:FocusStep(index)
  if not self.frame then return end
  self:LeaveFocus()
  if not self.frame:IsShown() then self:SetShown(true) end
  ns.db.window.collapsed = false
  if index and index ~= ns.Adapter:GetCurrentIndex() then
    self:ShowPreview(index)
  else
    self:ExitPreview()
  end
  self:Flash()
end

-- Rand kurz gold aufleuchten lassen und zurück zur normalen Farbe (≈ 1,2 s)
local FLASH_SEC = 1.2
function GW:Flash()
  local f = self.frame
  if not (f and f.SetBorder) then return end
  local t = 0
  self.flasher = self.flasher or CreateFrame("Frame")
  self.flasher:SetScript("OnUpdate", function(fl, dt)
    t = t + dt
    local k = math.max(0, 1 - t / FLASH_SEC)
    local gr, gg, gb = Theme.RGBA("gold")
    local br, bg, bb = Theme.RGBA("border")
    if k > 0 then
      -- Blizzard-Aussehen: Spiel-Rahmen statt runder Randstücke
      if f._look == "frame" and f.SetBackdropBorderColor then
        f:SetBackdropBorderColor(br + (gr - br) * k, bg + (gg - bg) * k, bb + (gb - bb) * k, 1)
      end
      for _, s in pairs(f._border or {}) do
        if type(s) == "table" and s.SetVertexColor then
          s:SetVertexColor(br + (gr - br) * k, bg + (gg - bg) * k, bb + (gb - bb) * k, 1)
        end
      end
    else
      f:SetBorder("border")
      fl:SetScript("OnUpdate", nil)
    end
  end)
end

function GW:JumpToPreview()
  local index = self.previewIndex
  self.previewIndex, self.previewCursor = nil, nil
  if index then ns.JumpToStep(index) end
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
  -- gespeichert wird die Lage der Normal-Ansicht (Kompakt sitzt um die obere Leiste tiefer)
  local p = ns.db.window.point
  if p and (self.compactShift or 0) ~= 0 then p[5] = p[5] + self.compactShift end
  self:PlaceWindow()
  -- Fenster auf die andere Bildschirmseite gezogen: Schnell-Einstellungen wechseln die Seite mit
  if self.settings and self.settings:IsShown() then self:DockSettings() end
  ns.Fire(ns.E.WINDOW_MOVED)
end

-- Fenster an die gespeicherte Stelle; in Kompakt um die obere Leiste tiefer, damit sie dort erscheint,
-- wo in Normal der Kopf sitzt (Spieltest: oben am Bildschirmrand verschwand sie sonst)
function GW:PlaceWindow()
  if self.frame then applyPoint(self.frame, ns.db.window.point, self.compactShift) end
end

local SIZE_TICK = 1 / 30
function GW:StartSizing()
  self.sizing, self.sizePending, self.sizeCache = true, false, {}
  self.sizeDriver = self.sizeDriver or CreateFrame("Frame")
  local acc = 0
  self.sizeDriver:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < SIZE_TICK or not GW.sizePending then return end
    acc, GW.sizePending = 0, false
    GW:Refresh()
  end)
  self.frame:StartSizing("BOTTOMRIGHT")
end

function GW:StopSizing()
  if not self.sizing then return end
  local f = self.frame
  f:StopMovingOrSizing()
  self.sizing = false
  if self.sizeDriver then self.sizeDriver:SetScript("OnUpdate", nil) end
  self.sizeCache, self.sizePending = nil, false
  ns.db.window.width = clampWidth(math.floor(f:GetWidth() + 0.5))
  -- gespeichert als Höhe der Normal-Ansicht mit Knöpfen im Fenster (siehe ChromeFixed)
  local parts = self.chromeParts or VM.CompactParts("normal", false)
  ns.db.window.height = math.max(VM.MIN_H, math.floor(VM.ChromeStored(f:GetHeight(), parts, self:ChromeDims()) + 0.5))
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

-- Klick auf den Hinweis am Pfeil: Fenster zeigen (ausgeklappt, aktueller Schritt) mit der Liste
function GW:FocusDeparture()
  if not self.frame then return end
  self:LeaveFocus()
  if not self.frame:IsShown() then self:SetShown(true) end
  ns.db.window.collapsed = false
  self:ExitPreview() -- zeichnet neu
  self:Flash()
end

-- Zustände ---------------------------------------------------------------------
function GW:SetCollapsed(collapsed)
  ns.db.window.collapsed = collapsed and true or false
  self:Refresh()
end

-- Fenster ein-/ausblenden; Pfeil und Kartenlinien folgen (ns.NavShown). Im Fokus-Modus bleibt das
-- Fenster selbst weg, dann zeigt sich die Fokus-Pille (ns.WindowShown, ns.FocusShown)
function GW:SetShown(show)
  if not self.frame then return end
  ns.db.window.shown = show and true or false
  self.frame:SetShown(ns.WindowShown())
  if show then self:Refresh() end
  ns.Fire(ns.E.VISIBILITY_CHANGED)
end

function GW:Toggle()
  if not self.frame then return end
  self:SetShown(ns.db.window.shown == false)
end

-- Klick auf einen Kartenpunkt oder den Hinweis am Pfeil im Fokus-Modus: zurück zum Fenster
function GW:LeaveFocus()
  if ns.db.focus.enabled and ns.FocusBar then ns.FocusBar:SetEnabled(false) end
end

-- Hinweiskarten (Bevor du gehst, neuer Charakter) bleiben mindestens so deckend
GW.DEP_MIN_ALPHA = 0.9

-- Karten liegen auf dem Fenstergrund: ihre Fläche doppelt ausblenden, sonst bleiben sie dunkel und nur der
-- Rand um sie wird durchsichtig (Reddit; Zygor macht es genauso: stepbackalpha = Deckkraft²)
function GW.CardAlpha(a)
  return a * a
end

-- Kartenumriss als helle Haarlinie (wie durchsichtige Fenster in macOS/Windows): 8 % Weiß über dem Fenstergrund
-- ergibt das bisherige Grau; je durchsichtiger, desto kräftiger – so bleibt die Karte auch vor dunklem Gras
-- sichtbar (Spieltest: dunkle Linie gemessen 22 gegen 19)
function GW.HairlineAlpha(a)
  return 0.08 + 0.1 * (1 - a)
end

-- Schriftgröße und Hintergrund-Deckkraft aus den Einstellungen anwenden
function GW:ApplyAppearance()
  if not self.frame then return end
  W.ApplyFontScale(W.FontScale())
  -- mindestens 20 % (kleinste Stufe, wie der Regler in OwnOptions); ältere Werte darunter anheben
  local a = math.max(0.2, ns.db.window.bgAlpha or 1)
  ns.db.window.bgAlpha = a
  local ca = GW.CardAlpha(a)
  W.SetSurfaceAlpha(a) -- Knöpfe, Balken, Tabs des Fensters
  self.frame:SetFill("bg", a)
  self.frame:SetBorder("border", a)
  if self.frame._shadow then self.frame._shadow:SetAlpha(0.45 * a) end
  if self.scrollDecor then self.scrollDecor:SetEdgeAlpha(a) end
  -- Rand als Umrisslinie (früher volle Fläche unter der Füllung: hielt die Karte dunkel, Spieltest 20 %), als helle
  -- Haarlinie: so hebt sich die Karte auf jedem Hintergrund ab (Spieltest 40 %: erst ab 70 %)
  local line = GW.HairlineAlpha(a)
  local function card(p)
    if not p then return end
    if p.UseOutline then p:UseOutline() end
    p:SetFill("card", ca); p:SetBorder("hairline", line)
  end
  card(self.card); card(self.prestep); card(self.sideCard); card(self.nextCard)
  if self.shellTop then self.shellTop:SetFill("bg", a); self.shellBottom:SetFill("bg", a) end
  -- Hinweiskarte bleibt lesbar, auch bei durchsichtigem Fenster (Spieltest Deckkraft 40 %: Gras schien durch)
  if self.depCard then
    self.depCard:SetFill("card", math.max(a, GW.DEP_MIN_ALPHA)); self.depCard:SetBorder("warn", 0.35)
  end
  if self.charCard then
    self.charCard:SetFill("card", math.max(a, GW.DEP_MIN_ALPHA)); self.charCard:SetBorder("gold", 0.35)
  end
  card(self.partyCard)
  if self.mapPreview then
    ns.MapPreview.SetCardAlpha(self.mapPreview, ca)
    ns.MapPreview.SetTileAlpha(self.mapPreview, a)
  end

  -- neue Schriftgröße oder -art: Popover und offene Optionsseite mit passenden Maßen neu aufbauen
  local fontKey = W.LayoutScale() .. "|" .. tostring(ns.db.window.fontFace)
  if self.lastFontKey and self.lastFontKey ~= fontKey then
    self:RebuildSettings()
    local OW = ns.OptionsWindow
    if OW and OW.frame and OW.frame:IsShown() and OW.current then OW:Select(OW.current) end
  end
  self.lastFontKey = fontKey
  ns.Fire(ns.E.APPEARANCE_CHANGED)
  self:Refresh()
end

function GW:ApplyPosition()
  self:PlaceWindow()
  if self.frame then self.frame:SetShown(ns.WindowShown()) end
  ns.Fire(ns.E.WINDOW_MOVED)
  ns.Fire(ns.E.VISIBILITY_CHANGED)
end

-- inPlace (Regler): linke obere Ecke (Kopf) bleibt stehen; gerechnet an der sichtbaren Lage (Kompakt sitzt
-- tiefer), gespeichert wird wie beim Ziehen die Normal-Lage. Ohne (Profilwechsel): Lage gehört zum Profil.
function GW:ApplyScale(inPlace)
  local f = self.frame
  if f then
    local db, new, shift = ns.db.window, ns.db.window.scale or 1, self.compactShift or 0
    if inPlace then
      local p = db.point or ns.DEFAULTS.window.point
      local q = ns.ScaledPoint({ p[1], p[2], p[3], p[4], p[5] - shift },
        f:GetWidth(), f:GetHeight(), f:GetScale(), new, "TOPLEFT")
      q[5] = q[5] + shift
      db.point = q
    end
    f:SetScale(new)
    self:PlaceWindow()
  end
  if ns.FocusBar then ns.FocusBar:ApplyScale() end
  if W.FitBorders then W.FitBorders() end
  ns.Fire(ns.E.WINDOW_MOVED) -- Pixelgröße ändert sich: Leiste neu andocken
end

function GW:ResetPosition()
  if not self.frame then return end
  ns.db.window.point = nil
  ns.ApplyDefaults(ns.db, ns.DEFAULTS)
  self:PlaceWindow()
  ns.Fire(ns.E.WINDOW_MOVED)
end
