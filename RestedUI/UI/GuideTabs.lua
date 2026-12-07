local _, ns = ...

-- Guide-Tabs (Nutzerwunsch, wie Zygor): Leiste unter dem Fenstertitel zum Wechseln zwischen Guides.
-- RestedXP merkt sich den Schritt je Guide selbst; hier nur, welche Guides offen sind und welcher aktiv ist.
-- state = { list = { { group, name, key, title } … }, active = n } (pro Charakter)
local GT = {}
ns.GuideTabs = GT

local function find(state, key)
  for i, t in ipairs(state.list) do if t.key == key then return i end end
end

local function clampActive(state)
  local n = #state.list
  if n == 0 then state.active = 1 return end
  state.active = math.max(1, math.min(n, tonumber(state.active) or 1))
end

-- Guide gewechselt (Menü am Titel, RestedXP lädt den nächsten, Tab-Klick): schon offen → nur aktiv;
-- sonst ersetzt er den aktiven Tab (Nutzer: alter Tab zu, neuer auf). true, wenn sich etwas geändert hat.
function GT.Sync(state, guide)
  if not (guide and guide.key) then return false end
  clampActive(state)
  local entry = { group = guide.group, name = guide.name, key = guide.key, title = guide.displayName or guide.name }
  local i = find(state, guide.key)
  if i then
    local changed = state.active ~= i or state.list[i].title ~= entry.title
    state.active, state.list[i].title = i, entry.title
    return changed
  end
  if #state.list == 0 then
    state.list[1], state.active = entry, 1
  else
    state.list[state.active] = entry
  end
  return true
end

-- „+“: neuer Tab ans Ende (schon offen → nur aktiv)
function GT.Add(state, entry)
  local i = find(state, entry.key)
  if not i then
    state.list[#state.list + 1] = entry
    i = #state.list
  end
  state.active = i
end

-- Tab i schließen; der letzte bleibt (RestedXP hat immer einen Guide). War i aktiv, wird der rechte, sonst der
-- linke Nachbar aktiv und zurückgegeben (zum Laden).
function GT.Close(state, i)
  if #state.list <= 1 or not state.list[i] then return nil end
  clampActive(state)
  local wasActive = state.active == i
  table.remove(state.list, i)
  if wasActive then
    state.active = math.min(i, #state.list)
    return state.list[state.active]
  end
  if state.active > i then state.active = state.active - 1 end
  return nil
end

-- Welche Tabs passen in avail neben „+“ (plusW)? Passt nicht alles, braucht „»“ (moreW) Platz. Der aktive Tab
-- bleibt immer sichtbar (an letzter Stelle). Rückgabe: Liste der sichtbaren Nummern, ob „»“ nötig ist.
function GT.Fit(widths, avail, plusW, moreW, active)
  local total = 0
  for _, w in ipairs(widths) do total = total + w end
  local shown = {}
  if total + plusW <= avail then
    for i = 1, #widths do shown[i] = i end
    return shown, false
  end
  local space, used = avail - plusW - moreW, 0
  for i, w in ipairs(widths) do
    if used + w > space then break end
    shown[#shown + 1], used = i, used + w
  end
  if active and widths[active] then
    local has = false
    for _, i in ipairs(shown) do if i == active then has = true end end
    if not has then
      while #shown > 0 and used + widths[active] > space do
        used = used - widths[shown[#shown]]
        shown[#shown] = nil
      end
      shown[#shown + 1] = active
    end
  end
  return shown, true
end

-- Leiste -------------------------------------------------------------------------
local W, Theme = ns.W, ns.Theme
local TAB_H, PAD, CLOSE_W, MIN_W, MAX_W, GAP, SIDE, BTN_W = 22, 8, 14, 48, 150, 4, 12, 22

local function L(k) return ns.L[k] end

-- gespeicherte Tabs des Charakters (alte/kaputte Werte → leer)
function GT:State()
  local s = ns.cdb and ns.cdb.tabs
  if type(s) ~= "table" or type(s.list) ~= "table" then
    s = { list = {}, active = 1 }
    if ns.cdb then ns.cdb.tabs = s end
  end
  return s
end

-- geladener Guide; RestedXPs leerer Guide (nichts geladen) zählt nicht
local function currentGuide()
  local A = ns.Adapter
  local g = A and A:IsReady() and A:GetGuide()
  return (g and not g.isEmpty) and g or nil
end

-- Schalter an und ein Guide geladen
function GT:Enabled()
  return ns.db.window.guideTabs ~= false and currentGuide() ~= nil
end

-- Kein Aufräumen hier (Review): beim Einloggen lädt RestedXP seine Guides über mehrere Frames, beim Neu-Import
-- leert es die Liste – „gibt es nicht“ hieße dann nur „noch nicht“. Aufgeräumt wird beim Laden eines Tabs (GT:Load).
function GT:OnGuideChanged()
  local g = currentGuide()
  if g then GT.Sync(self:State(), g) end
end

-- neu zeichnen: über das Fenster (es reserviert die Zeile), sonst nur die Leiste
function GT:Changed()
  if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() else self:Update(self.lastWidth) end
end

-- Tab-Guide laden; gibt es ihn nicht mehr, verschwindet der Tab still (false)
function GT:Load(entry)
  if not entry then return false end
  if ns.Adapter:HasGuide(entry.group, entry.name) then
    ns.Adapter:LoadGuide(entry.group, entry.name)
    return true
  end
  local s = self:State()
  local i = find(s, entry.key)
  if i then
    table.remove(s.list, i)
    if s.active > i then s.active = s.active - 1 end
    clampActive(s)
  end
  return false
end

-- schließen; fehlt der Guide des Nachbarn, der nächste gültige
function GT:CloseTab(i)
  local s = self:State()
  local nxt = GT.Close(s, i)
  while nxt and not self:Load(nxt) do nxt = s.list[s.active] end
  self:Changed()
end

-- „+“: Guide-Menü; der gewählte Guide kommt in einen neuen Tab
function GT:OpenAdd(anchor)
  if not ns.GuideMenu then return end
  ns.GuideMenu:Open(anchor, { onPick = function(group, name, label)
    -- ohne Schlüssel: vorläufiger; der nächste Guidewechsel (Sync) ersetzt den dann aktiven neuen Tab
    local key = ns.Adapter:GuideKey(group, name) or ("?" .. group .. "||" .. name)
    GT.Add(GT:State(), { group = group, name = name, key = key, title = label })
    ns.Adapter:LoadGuide(group, name)
    GT:Changed()
  end })
end

-- „»“: Tabs, die nicht in die Leiste passen
function GT:OpenMore(anchor)
  if not (ns.GuideMenu and ns.GuideMenu.OpenList) then return end
  local s, nodes = self:State(), {}
  for _, i in ipairs(self.hidden or {}) do
    local entry = s.list[i]
    nodes[#nodes + 1] = { label = entry.title or entry.name, run = function() GT:Load(entry); GT:Changed() end }
  end
  ns.GuideMenu:OpenList(anchor, nodes)
end

local function tooltip(owner, text)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:SetText(text, 1, 1, 1)
  GameTooltip:Show()
end

local function hideTooltip(owner)
  if GameTooltip and GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function createTab(bar)
  local t = CreateFrame("Button", nil, bar)
  W.Decorate(t, 7, "surface", "border")
  t:SetHeight(TAB_H)
  t.text = W.Text(t, 11, "semibold", "muted")
  t.text:SetPoint("LEFT", PAD, 0)
  t.text:SetJustifyH("LEFT")
  t.text:SetWordWrap(false)
  -- × beim Darüberfahren (nicht beim einzigen Tab)
  local c = CreateFrame("Button", nil, t)
  c:SetSize(CLOSE_W, CLOSE_W)
  c:SetPoint("RIGHT", -4, 0)
  c.label = W.Text(c, 12, "semibold", "muted")
  W.SymbolFont(c.label)
  c.label:SetPoint("CENTER")
  c.label:SetText("×")
  c:SetScript("OnClick", function() GT:CloseTab(t.index) end)
  c:SetScript("OnEnter", function(self) self.label:SetTextColor(Theme.RGBA("text")); tooltip(self, L("TAB_CLOSE")) end)
  c:SetScript("OnLeave", function(self)
    self.label:SetTextColor(Theme.RGBA("muted")); hideTooltip(self)
    if not t:IsMouseOver() then self:Hide() end
  end)
  c:Hide()
  t.close = c
  t:SetScript("OnClick", function(self)
    local s = GT:State()
    if self.index == s.active then return end
    local entry = s.list[self.index]
    if GT:Load(entry) then s.active = find(s, entry.key) or s.active end
    GT:Changed()
  end)
  t:SetScript("OnEnter", function(self)
    self.close:SetShown(#GT:State().list > 1)
    tooltip(self, self.title or "")
  end)
  t:SetScript("OnLeave", function(self)
    hideTooltip(self)
    if not self:IsMouseOver() then self.close:Hide() end
  end)
  return t
end

function GT:Create(parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(ns.ViewModel.H.tabs)
  self.bar = bar
  self.tabs = { items = {}, used = 0 }
  self.plus = W.Button(bar, "+", "icon", function(btn) GT:OpenAdd(btn) end)
  self.plus:SetSize(BTN_W, TAB_H)
  self.plus.tooltip = L("TAB_ADD")
  self.more = W.Button(bar, "»", "icon", function(btn) GT:OpenMore(btn) end)
  self.more:SetSize(BTN_W, TAB_H)
  self.more.tooltip = L("TAB_MORE")
  self.more:Hide()
  ns.On(ns.E.GUIDE_CHANGED, function() GT:OnGuideChanged() end)
  self:OnGuideChanged()
  return bar
end

local function styleTab(t, active)
  t:SetFill(active and "gold" or "surface", active and 0.16 or 0.9)
  t:SetBorder(active and "gold" or "border", active and 0.6 or 0.8)
  t.text:SetTextColor(Theme.RGBA(active and "gold" or "muted"))
end

-- Tabs nebeneinander, so viele wie passen; der Rest hinter „»“
function GT:Update(width)
  self.lastWidth = width
  local bar = self.bar
  if not bar then return end
  local s = self:State()
  local on = self:Enabled() and #s.list > 0
  bar:SetShown(on)
  local pool = self.tabs
  if not on then
    for _, t in ipairs(pool.items) do t:Hide() end
    pool.used = 0
    return
  end
  local widths = {}
  for i, entry in ipairs(s.list) do
    local t = pool.items[i]
    if not t then t = createTab(bar); pool.items[i] = t end
    t.index, t.title = i, entry.title or entry.name or "?"
    t.text:SetWidth(0) -- ungekürzt messen
    t.text:SetText(t.title)
    local tw = math.ceil((t.text.GetUnboundedStringWidth and t.text:GetUnboundedStringWidth()) or t.text:GetStringWidth() or 0)
    widths[i] = math.max(MIN_W, math.min(MAX_W, tw + 2 * PAD + CLOSE_W)) + GAP
  end
  for i = #s.list + 1, #pool.items do pool.items[i]:Hide() end
  pool.used = #s.list
  local avail = (width or 300) - 2 * SIDE
  local shown, more = GT.Fit(widths, avail, BTN_W + GAP, BTN_W + GAP, s.active)
  local room = avail - (BTN_W + GAP) - (more and (BTN_W + GAP) or 0)
  local visible, x = {}, SIDE
  for _, i in ipairs(shown) do
    visible[i] = true
    local t, w = pool.items[i], math.min(widths[i] - GAP, room)
    t:ClearAllPoints()
    t:SetPoint("LEFT", bar, "LEFT", x, 0)
    t:SetWidth(w)
    t.text:SetWidth(w - 2 * PAD - CLOSE_W)
    styleTab(t, i == s.active)
    t:Show()
    x = x + w + GAP
  end
  self.hidden = {}
  for i = 1, #s.list do
    if not visible[i] then pool.items[i]:Hide(); self.hidden[#self.hidden + 1] = i end
  end
  self.plus:ClearAllPoints()
  self.plus:SetPoint("LEFT", bar, "LEFT", x, 0)
  self.more:ClearAllPoints()
  self.more:SetPoint("LEFT", self.plus, "RIGHT", GAP, 0)
  self.more:SetShown(more)
end
