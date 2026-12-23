local ADDON, ns = ...

-- Guide-Auswahl: reiner Menübaum + eigenes Popup im RestedUI-Look.
local M = {}
ns.GuideMenu = M

local function plain(s) return ns.Text.Plain(s):lower() end

local function byLabel(a, b) return plain(a.label) < plain(b.label) end

local function leavesFor(guides)
  local leaves = {}
  for _, g in ipairs(guides) do
    leaves[#leaves + 1] = { label = g.displayName or g.name, group = g.group, name = g.name }
  end
  table.sort(leaves, byLabel)
  return leaves
end

local function groupNode(label, guides)
  local subs, order = {}, {}
  for _, g in ipairs(guides) do
    local key = g.subgroup or ""
    if not subs[key] then
      subs[key] = {}
      order[#order + 1] = key
    end
    table.insert(subs[key], g)
  end
  local node = { label = label }
  if #order > 1 then
    node.children = {}
    for _, key in ipairs(order) do
      node.children[#node.children + 1] = { label = key ~= "" and key or label, children = leavesFor(subs[key]) }
    end
    table.sort(node.children, byLabel)
  else
    node.children = leavesFor(guides)
  end
  return node
end

-- „RestedXP “ steht vor jedem Gruppennamen und schnitt die Namen im Menü ab
local function groupLabel(display)
  return (display:gsub("^RestedXP%s+", ""))
end

-- Menübaum wie bei RestedXP: „Verfügbare Guides“, „Ungenutzte Guides“ (*-Gruppen, nur mit RestedXPs
-- Option showUnused), darunter Aktionen (Guide importieren, Einstellungen) nach einem Trenner.
-- Knoten: { header = true, label } | { separator = true } | { label, children } | { label, group, name }
-- | { label, icon, run }
function M.BuildTree(list, opts)
  opts = opts or {}
  local main, more = {}, {}
  for _, grp in ipairs(list or {}) do
    local display = tostring(grp.display or "")
    if display:sub(1, 1) == "*" then
      more[#more + 1] = { grp = grp, label = groupLabel(display:sub(2)) }
    else
      main[#main + 1] = { grp = grp, label = groupLabel(display) }
    end
  end
  local function sortGroups(t)
    table.sort(t, function(a, b)
      local wa, wb = a.grp.weight or 0, b.grp.weight or 0
      if wa ~= wb then return wa < wb end
      return plain(a.label) < plain(b.label)
    end)
  end
  sortGroups(main)
  sortGroups(more)

  local tree = {}
  if #main > 0 then
    tree[#tree + 1] = { header = true, label = ns.L.GUIDES_AVAILABLE }
    for _, e in ipairs(main) do tree[#tree + 1] = groupNode(e.label, e.grp.guides or {}) end
  end
  if opts.showUnused and #more > 0 then
    tree[#tree + 1] = { header = true, label = ns.L.GUIDES_UNUSED }
    for _, e in ipairs(more) do tree[#tree + 1] = groupNode(e.label, e.grp.guides or {}) end
  end
  local actions = opts.actions or {}
  if #actions > 0 and #tree > 0 then tree[#tree + 1] = { separator = true } end
  for _, a in ipairs(actions) do
    tree[#tree + 1] = { label = a.label, icon = a.icon, run = a.run }
  end
  return tree
end

-- Fortschritt je Guide (Spec 2026-12-23, Spieltest 45-46 Tanaris „bin ich wirklich fertig?“): Status aus
-- ns.GuideProgress → { check = true } (alle Quests abgegeben) oder { text = "N offen" } – auch bei einem Guide,
-- den du noch nicht angefangen hast (Spieltest: leeres Feld neben 46-47 Feralas sah nach „nichts zu tun“ aus)
function M.ProgressLabel(status)
  if not status then return nil end
  if status.state == "done" then return { check = true } end
  if #(status.open or {}) > 0 then return { text = string.format(ns.L.GUIDE_OPEN, #status.open) } end
  return nil
end

-- Tooltip-Zeilen: Überschrift und offene Quests (name(q) → Questname), lange Listen gekürzt
M.TIP_MAX = 12
function M.ProgressTooltip(status, label, name)
  if not status then return nil end
  if status.state == "done" then return { ns.L.GUIDE_ALL_DONE } end
  if #(status.open or {}) == 0 then return nil end
  -- Teile einer Questreihe heißen oft gleich (Der vermisste Diplomat ×3): eine Zeile mit Anzahl
  local order, count = {}, {}
  for _, q in ipairs(status.open) do
    local n = name(q)
    if not count[n] then order[#order + 1] = n end
    count[n] = (count[n] or 0) + 1
  end
  local lines = { string.format(ns.L.GUIDE_OPEN_TIP, ns.Text.Plain(label or "")) }
  for i, n in ipairs(order) do
    if i > M.TIP_MAX then
      lines[#lines + 1] = string.format(ns.L.GUIDE_OPEN_MORE, #order - M.TIP_MAX)
      break
    end
    lines[#lines + 1] = "• " .. (count[n] > 1 and string.format(ns.L.GUIDE_OPEN_PARTS, n, count[n]) or n)
  end
  return lines
end

-- Popup-UI ----------------------------------------------------------------------
-- Zeilenarten: Überschrift (klein, gedämpft), Trenner (feine Linie), Eintrag (mit Pfeil oder Symbol)
local ROW_H, HEADER_H, SEP_H, MAX_ROWS = 26, 22, 11, 18
local MIN_W, MAX_W = 200, 340
local levels = {}

-- Ablauf-Spur für /rui debug (Spieltest: Klick auf „Guide importieren“ schloss nur das Menü)
M.trace = {}
local function trace(s)
  M.trace[#M.trace + 1] = tostring(s)
  if #M.trace > 8 then table.remove(M.trace, 1) end
end
M.Trace = trace

local function closeFrom(depth)
  for i = depth, #levels do
    if levels[i] then levels[i]:Hide() end
  end
end

function M:Close() closeFrom(1) end

-- Methode IsMouseOver statt des globalen MouseIsOver: das gibt es im Forever-Client nicht mehr
-- (Spieltest: jeder Klick galt als „daneben“ und schloss das Menü, bevor er die Zeile erreichte)
local function over(f)
  return f and f.IsMouseOver and f:IsShown() and f:IsMouseOver() and true or false
end

local function overMenu()
  for _, p in ipairs(levels) do
    if over(p) then return true end
  end
  return over(M.anchor)
end

local function getLevel(depth)
  local W, Theme = ns.W, ns.Theme
  local p = levels[depth]
  if p then return p end
  p = W.Panel(UIParent, Theme.RADIUS.card, "card", "border")
  W.Shadow(p, 10)
  p:SetFrameStrata("DIALOG")
  p:SetFrameLevel(10 + depth * 5)
  p:SetClampedToScreen(true)
  p:SetWidth(MIN_W)
  p:EnableMouse(true)
  p:EnableMouseWheel(true)
  p.rows, p.offset = {}, 0
  p:SetScript("OnMouseWheel", function(self, delta)
    local maxOff = math.max(0, #(self.nodes or {}) - MAX_ROWS)
    self.offset = math.max(0, math.min(maxOff, self.offset - delta))
    M:RenderLevel(depth)
  end)
  if depth == 1 then
    _G.RestedUIGuideMenu = p
    tinsert(UISpecialFrames, "RestedUIGuideMenu")
    p:SetScript("OnHide", function() closeFrom(2) end)
    -- Klick daneben schließt (wie Kontextmenü und Einstellungs-Popover)
    pcall(p.RegisterEvent, p, "GLOBAL_MOUSE_DOWN")
    p:SetScript("OnEvent", function(self)
      if not self:IsShown() then return end
      local over = overMenu()
      trace("down over=" .. tostring(over))
      if not over then M:Close() end
    end)
  end
  levels[depth] = p
  return p
end

local function getRow(p, i, depth)
  local W, Theme = ns.W, ns.Theme
  local b = p.rows[i]
  if b then return b end
  b = CreateFrame("Button", nil, p)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints()
  b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
  b.hl:SetVertexColor(Theme.RGBA("gold", 0.10))
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(14, 14)
  b.icon:SetPoint("LEFT", 8, 0)
  b.text = W.Text(b, 12, "regular", "text")
  b.text:SetWordWrap(false)
  b.arrow = W.Text(b, 12, "semibold", "muted")
  b.arrow:SetPoint("RIGHT", -6, 0)
  b.arrow:SetText("›")
  W.SymbolFont(b.arrow)
  -- Fortschritt rechts: ✓ oder „N offen“
  b.status = W.Text(b, 11, "regular", "muted")
  b.status:SetPoint("RIGHT", -8, 0)
  b.status:SetWordWrap(false)
  b.check = b:CreateTexture(nil, "ARTWORK")
  b.check:SetSize(12, 12)
  b.check:SetPoint("RIGHT", -8, 0)
  b.line = b:CreateTexture(nil, "ARTWORK")
  b.line:SetTexture("Interface\\Buttons\\WHITE8X8")
  b.line:SetVertexColor(Theme.RGBA("border"))
  b.line:SetHeight(1)
  b.line:SetPoint("LEFT", 8, 0)
  b.line:SetPoint("RIGHT", -8, 0)
  b:SetScript("OnClick", function(self, button)
    local node = self.node
    trace("click " .. tostring(button) .. " " .. tostring(node and node.label))
    if not node or node.header or node.separator then return end
    if node.children then
      M:OpenLevel(depth + 1, node.children, self)
    elseif node.run then
      M:Close()
      local ok, err = pcall(node.run)
      trace("run ok=" .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))
      if not ok and ns.ReportError then ns.ReportError(err) end
    else
      local onPick = M.onPick
      M:Close()
      if onPick then onPick(node.group, node.name, node.label) else ns.Adapter:OpenGuide(node.group, node.name, "menu") end
    end
  end)
  b:SetScript("OnEnter", function(self)
    if self.node and self.node.children then
      M:OpenLevel(depth + 1, self.node.children, self)
    else
      closeFrom(depth + 1)
      local lines = self.node and ns.GuideProgress
        and M.ProgressTooltip(self.node.progress, self.node.label, ns.GuideProgress.QuestName)
      if lines and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for i, l in ipairs(lines) do
          if i == 1 then GameTooltip:AddLine(l, 1, 0.82, 0) else GameTooltip:AddLine(l, 1, 1, 1) end
        end
        GameTooltip:Show()
        self.ownsTip = true
      end
    end
  end)
  b:SetScript("OnLeave", function(self)
    if self.ownsTip and GameTooltip then GameTooltip:Hide() end
    self.ownsTip = nil
  end)
  p.rows[i] = b
  return b
end

local function styleRow(b, node)
  local Theme = ns.Theme
  local plainRow = not (node.header or node.separator)
  b.line:SetShown(node.separator == true)
  b.arrow:SetShown(node.children ~= nil)
  b.icon:SetShown(node.icon ~= nil)
  b.hl:SetShown(plainRow)
  b:EnableMouse(plainRow)
  b.text:ClearAllPoints()
  -- Guide-Eintrag: Fortschritt (lädt die Quest-Liste beim ersten Anzeigen, ein Guide pro Bild)
  local leaf = node.group and node.name and not node.children
  node.progress = leaf and ns.GuideProgress and ns.GuideProgress:Get(node.group, node.name) or nil
  local mark = M.ProgressLabel(node.progress)
  b.check:SetShown(mark ~= nil and mark.check == true)
  b.status:SetShown(mark ~= nil and mark.text ~= nil)
  b.markW = 0
  if mark and mark.check then
    ns.W.SetIcon(b.check, Theme.Icon("done"), 12)
    b.check:SetVertexColor(Theme.RGBA("turnin"))
    b.text:SetPoint("RIGHT", b.check, "LEFT", -8, 0)
    b.markW = 20
  elseif mark and mark.text then
    b.status:SetText(mark.text)
    b.text:SetPoint("RIGHT", b.status, "LEFT", -8, 0)
    b.markW = math.ceil(b.status:GetStringWidth() or 0) + 8
  else
    b.text:SetPoint("RIGHT", -18, 0)
  end
  if node.separator then
    b.text:SetText("")
    return SEP_H
  elseif node.header then
    b.text:SetPoint("LEFT", 8, -2)
    b.text:SetText(node.label)
    b.text:SetTextColor(Theme.RGBA("gold"))
    return HEADER_H
  end
  if node.icon then
    ns.W.SetIcon(b.icon, Theme.Icon(node.icon), 14)
    b.icon:SetVertexColor(Theme.RGBA("muted"))
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
  else
    b.text:SetPoint("LEFT", 8, 0)
  end
  b.text:SetText(node.label)
  b.text:SetTextColor(Theme.RGBA("text"))
  return ROW_H
end

function M:RenderLevel(depth)
  local p = levels[depth]
  local nodes = p.nodes or {}
  local count = math.min(#nodes, MAX_ROWS)
  local y, width = 6, MIN_W
  for i = 1, math.max(count, #p.rows) do
    local b = getRow(p, i, depth)
    local node = nodes[i + p.offset]
    if i <= count and node then
      b.node = node
      local h = styleRow(b, node)
      b:SetHeight(h)
      b:ClearAllPoints()
      -- nur oben verankern: „RIGHT“ legt auch die senkrechte Mitte fest, dann überdecken sich
      -- die Zeilen und Klicks landen auf der falschen (Spieltest: Import/Einstellungen ohne Wirkung)
      b:SetPoint("TOPLEFT", 6, -y)
      b:SetPoint("TOPRIGHT", -6, -y)
      y = y + h
      if not node.separator then
        local extra = (node.icon and 22 or 0) + (node.children and 18 or 0) + 36 + (b.markW or 0)
        local tw = b.text.GetUnboundedStringWidth and b.text:GetUnboundedStringWidth() or b.text:GetStringWidth()
        width = math.max(width, math.ceil(tw + extra))
      end
      b:Show()
    else
      b:Hide()
    end
  end
  p:SetWidth(math.min(MAX_W, width))
  p:SetHeight(y + 6)
end

-- Passt ein Untermenü rechts neben `anchor` noch auf den Bildschirm?
local function fitsRight(anchor)
  local r = anchor:GetRight()
  if not r then return true end
  local ui = UIParent:GetEffectiveScale()
  local rightPx = r * anchor:GetEffectiveScale()
  local screenPx = UIParent:GetRight() * ui
  return rightPx + (MAX_W + 8) * ui <= screenPx
end

function M:OpenLevel(depth, nodes, anchor)
  closeFrom(depth)
  local p = getLevel(depth)
  p.nodes, p.offset = nodes, 0
  p:ClearAllPoints()
  if depth == 1 then
    p.leftward = false
    p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
  else
    local parent = levels[depth - 1]
    p.leftward = (parent and parent.leftward) or not fitsRight(anchor)
    if p.leftward then
      p:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -8, 6)
    else
      p:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 6)
    end
  end
  self:RenderLevel(depth)
  p:Show()
end

-- Offenes Menü schließen. true, wenn es von demselben Knopf kam (Klick schaltet es nur aus); von einem
-- anderen Knopf (Titel, „+“, „»“) öffnet der Aufrufer danach sein eigenes (Review Guide-Tabs)
local function closeIfOpen(anchor)
  if not (levels[1] and levels[1]:IsShown()) then return false end
  local same = M.anchor == anchor
  M:Close()
  return same
end

-- einfache Liste (Guide-Tabs „»“): nodes = { { label, run } … }
function M:OpenList(anchor, nodes)
  if closeIfOpen(anchor) then return end
  self.onPick = nil
  self.anchor = anchor -- Klick auf den Knopf zählt nicht als „daneben“
  self:OpenLevel(1, nodes, anchor)
end

-- opts.onPick(group, name, label): Guide-Wahl an den Aufrufer (Guide-Tabs „+“) statt selbst zu laden
function M:Open(anchor, opts)
  if closeIfOpen(anchor) then return end
  self.onPick = opts and opts.onPick or nil
  local A, L = ns.Adapter, ns.L
  local actions = {}
  if A:CanImport() then
    actions[#actions + 1] = { label = L.GUIDE_IMPORT, icon = "import", run = function() A:OpenImport() end }
  end
  actions[#actions + 1] = { label = L.GUIDE_MENU_SETTINGS, icon = "gear",
    run = function() if ns.OptionsWindow then ns.OptionsWindow:Open() end end }
  local tree = M.BuildTree(A:GetGuideList(), { showUnused = A:ShowUnusedGuides(), actions = actions })
  -- Fortschritt geladen: offene Ebenen neu zeichnen (Häkchen erscheinen nacheinander)
  if ns.GuideProgress then
    ns.GuideProgress.onReady = function()
      for d, p in ipairs(levels) do if p:IsShown() then M:RenderLevel(d) end end
    end
  end
  self.anchor = anchor
  trace("open import=" .. tostring(A:CanImport()))
  self:OpenLevel(1, tree, anchor)
end
