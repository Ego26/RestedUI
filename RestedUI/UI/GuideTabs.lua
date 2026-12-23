local _, ns = ...

-- Guide-Tabs (Nutzerwunsch, wie Zygor): Leiste unter dem Fenstertitel zum Wechseln zwischen Guides.
-- RestedXP merkt sich den Schritt je Guide selbst; hier nur, welche Guides offen sind und welcher aktiv ist.
-- state = { list = { { group, name, key, title } … }, active = n } (pro Charakter)
local GT = {}
ns.GuideTabs = GT

-- Tab mit diesem Schlüssel; sonst (group, name angegeben) derselbe Guide unter anderem Schlüssel – RestedXP kann
-- ihn ändern (Update, Neu-Import), „+“ vergibt vorläufige (Review: sonst zweimal derselbe Guide)
local function find(state, key, group, name)
  for i, t in ipairs(state.list) do if t.key == key then return i end end
  if not (group and name) then return nil end
  for i, t in ipairs(state.list) do if t.group == group and t.name == name then return i end end
end

local function clampActive(state)
  local n = #state.list
  if n == 0 then state.active = 1 return end
  state.active = math.max(1, math.min(n, tonumber(state.active) or 1))
end

-- Guide gewechselt (Menü am Titel, RestedXP lädt den nächsten, Tab-Klick): schon offen → nur aktiv;
-- sonst ersetzt er den aktiven Tab (Nutzer: alter Tab zu, neuer auf). true, wenn sich etwas geändert hat.
-- from = Schlüssel des fertigen Guides, wenn RestedXP zum nächsten weitergeht: ist der nächste schon offen, wird
-- dessen Tab aktiv und der fertige geschlossen (Nutzerwunsch)
function GT.Sync(state, guide, from)
  if not (guide and guide.key) then return false end
  clampActive(state)
  local entry = { group = guide.group, name = guide.name, key = guide.key, title = guide.displayName or guide.name }
  local i = find(state, guide.key, guide.group, guide.name)
  if i and from and state.active ~= i and state.list[state.active] and state.list[state.active].key == from then
    table.remove(state.list, state.active)
    if i > state.active then i = i - 1 end
    state.active = i
  end
  if i then
    local t = state.list[i]
    local changed = state.active ~= i or t.title ~= entry.title or t.key ~= entry.key
    state.active, t.title, t.key = i, entry.title, entry.key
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
  local i = find(state, entry.key, entry.group, entry.name)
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
-- MAX_W: lange Namen mit „…“ kürzen, zwei Tabs passen nebeneinander (Spieltest)
local TAB_H, PAD, CLOSE_W, MIN_W, MAX_W, GAP, SIDE, BTN_W = 22, 10, 14, 48, 120, 2, 12, 20

local function L(k) return ns.L[k] end

-- brauchbarer gespeicherter Tab: Tabelle mit Gruppe, Name und Schlüssel
local function validEntry(t)
  return type(t) == "table" and type(t.group) == "string" and type(t.name) == "string" and t.key ~= nil
end
local checked = setmetatable({}, { __mode = "k" }) -- einmal je geladener Liste prüfen

-- gespeicherte Tabs des Charakters (alte/kaputte Werte → leer, unbrauchbare Einträge fallen weg)
function GT:State()
  local s = ns.cdb and ns.cdb.tabs
  if type(s) ~= "table" or type(s.list) ~= "table" then
    s = { list = {}, active = 1 }
    if ns.cdb then ns.cdb.tabs = s end
  end
  if not checked[s] then
    local list = {}
    for _, t in ipairs(s.list) do if validEntry(t) then list[#list + 1] = t end end
    s.list = list
    clampActive(s)
    checked[s] = true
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
  local from = ns.Adapter and ns.Adapter.nextFrom
  if ns.Adapter then ns.Adapter.nextFrom = nil end
  if g then GT.Sync(self:State(), g, from ~= g.key and from or nil) end
end

-- neu zeichnen: über das Fenster (es reserviert die Zeile), sonst nur die Leiste
function GT:Changed()
  if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() else self:Update(self.lastWidth) end
end

-- Tab-Guide laden; gibt es ihn nicht mehr, verschwindet der Tab still (false)
function GT:Load(entry)
  if not entry then return false end
  if ns.Adapter:HasGuide(entry.group, entry.name) then
    ns.Adapter:OpenGuide(entry.group, entry.name, "tab")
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
    ns.Adapter:OpenGuide(group, name, "menu")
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

-- unter der Leiste (Spieltest, Blizzard-Look: oben angehängt lag der Tooltip über der Tab-Zeile und dem ×)
local function tooltip(owner, text)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
  GameTooltip:SetText(text, 1, 1, 1)
  GameTooltip:Show()
end

local function hideTooltip(owner)
  if GameTooltip and GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function createTab(bar)
  local t = CreateFrame("Button", nil, bar)
  W.Decorate(t, 5, "surface", "border")
  t:SetHeight(TAB_H)
  t.text = W.Text(t, 12, "semibold", "muted")
  t.text:SetPoint("LEFT", PAD, 0)
  t.text:SetJustifyH("LEFT")
  t.text:SetWordWrap(false)
  -- × immer sichtbar (Nutzerwunsch), nur nicht beim einzigen Tab; hell beim Darüberfahren
  local c = CreateFrame("Button", nil, t)
  c:SetSize(CLOSE_W, CLOSE_W)
  c:SetPoint("RIGHT", -4, 0)
  c.label = W.Text(c, 12, "semibold", "muted")
  W.SymbolFont(c.label)
  c.label:SetPoint("CENTER")
  c.label:SetText("×")
  c:SetScript("OnClick", function() GT:CloseTab(t.index) end)
  c:SetScript("OnEnter", function(self) self.label:SetTextColor(Theme.RGBA("text")) end) -- × erklärt sich selbst
  c:SetScript("OnLeave", function(self) self.label:SetTextColor(Theme.RGBA("muted")) end)
  c:Hide()
  t.close = c
  t:SetScript("OnClick", function(self)
    local s = GT:State()
    if self.index == s.active then return end
    local entry = s.list[self.index]
    if GT:Load(entry) then s.active = find(s, entry.key) or s.active end
    GT:Changed()
  end)
  t:SetScript("OnEnter", function(self) tooltip(self, self.title or "") end)
  t:SetScript("OnLeave", function(self) hideTooltip(self) end)
  return t
end

-- „+“ und „»“ wie bei Zygor nur als Zeichen, ohne eigene Fläche; hell beim Darüberfahren
local function glyphButton(parent, glyph, tip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(BTN_W, TAB_H)
  b.label = W.Text(b, 16, "semibold", "muted")
  W.SymbolFont(b.label)
  b.label:SetPoint("CENTER")
  b.label:SetText(glyph)
  b:SetScript("OnClick", function(self) onClick(self) end)
  b:SetScript("OnEnter", function(self) self.label:SetTextColor(Theme.RGBA("text")); tooltip(self, tip) end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(Theme.RGBA("muted")); hideTooltip(self) end)
  return b
end

function GT:Create(parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(ns.ViewModel.H.tabs)
  self.bar = bar
  self.tabs = { items = {}, used = 0 }
  self.plus = glyphButton(bar, "+", L("TAB_ADD"), function(btn) GT:OpenAdd(btn) end)
  self.more = glyphButton(bar, "»", L("TAB_MORE"), function(btn) GT:OpenMore(btn) end)
  self.more:Hide()
  ns.On(ns.E.GUIDE_CHANGED, function() GT:OnGuideChanged() end)
  self:OnGuideChanged()
  return bar
end

-- wie Zygor (Spieltest: der goldene Block war zu wuchtig): aktiver Tab als ruhige helle Fläche mit weißer
-- Schrift, die übrigen nur angedeutet
local function styleTab(t, active)
  local k = ns.W and ns.W.surface or 1 -- Deckkraft-Regler des Fensters
  t:SetFill("surface", (active and 1 or 0.45) * k)
  t:SetBorder("border", (active and 1 or 0) * k)
  t.text:SetTextColor(Theme.RGBA(active and "text" or "muted"))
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
  local closeW = #s.list > 1 and CLOSE_W or 0 -- einziger Tab hat kein ×
  for i, entry in ipairs(s.list) do
    local t = pool.items[i]
    if not t then t = createTab(bar); pool.items[i] = t end
    t.index, t.title = i, entry.title or entry.name or "?"
    t.text:SetWidth(0) -- ungekürzt messen
    t.text:SetText(t.title)
    local tw = math.ceil((t.text.GetUnboundedStringWidth and t.text:GetUnboundedStringWidth()) or t.text:GetStringWidth() or 0)
    widths[i] = math.max(MIN_W, math.min(MAX_W, tw + 2 * PAD + closeW)) + GAP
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
    t:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x, 0)
    t:SetWidth(w)
    t.text:SetWidth(w - 2 * PAD - closeW)
    styleTab(t, i == s.active)
    t.close:SetShown(closeW > 0)
    t:Show()
    x = x + w + GAP
  end
  self.hidden = {}
  for i = 1, #s.list do
    if not visible[i] then pool.items[i]:Hide(); self.hidden[#self.hidden + 1] = i end
  end
  self.plus:ClearAllPoints()
  self.plus:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x, 0)
  self.more:ClearAllPoints()
  self.more:SetPoint("LEFT", self.plus, "RIGHT", GAP, 0)
  self.more:SetShown(more)
end
