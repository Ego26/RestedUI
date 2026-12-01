local ADDON, ns = ...

-- Guide-Auswahl: reiner Menübaum + eigenes Popup im RestedUI-Look.
local M = {}
ns.GuideMenu = M

local function plain(s)
  s = tostring(s or "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  return s:lower()
end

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

function M.BuildTree(list)
  local main, more = {}, {}
  for _, grp in ipairs(list or {}) do
    local display = tostring(grp.display or "")
    if display:sub(1, 1) == "*" then
      more[#more + 1] = { grp = grp, label = display:sub(2) }
    else
      main[#main + 1] = { grp = grp, label = display }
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
  for _, e in ipairs(main) do tree[#tree + 1] = groupNode(e.label, e.grp.guides or {}) end
  if #more > 0 then
    local node = { label = ns.L.MORE_GUIDES, children = {} }
    for _, e in ipairs(more) do node.children[#node.children + 1] = groupNode(e.label, e.grp.guides or {}) end
    tree[#tree + 1] = node
  end
  return tree
end

-- Popup-UI ----------------------------------------------------------------------
local ROW_H, WIDTH, MAX_ROWS = 26, 240, 18
local levels = {}

local function closeFrom(depth)
  for i = depth, #levels do
    if levels[i] then levels[i]:Hide() end
  end
end

function M:Close() closeFrom(1) end

local function getLevel(depth)
  local W, Theme = ns.W, ns.Theme
  local p = levels[depth]
  if p then return p end
  p = W.Panel(UIParent, Theme.RADIUS.card, "card", "border")
  W.Shadow(p, 10)
  p:SetFrameStrata("DIALOG")
  p:SetFrameLevel(10 + depth * 5)
  p:SetClampedToScreen(true)
  p:SetWidth(WIDTH)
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
  end
  levels[depth] = p
  return p
end

local function getRow(p, i, depth)
  local W, Theme = ns.W, ns.Theme
  local b = p.rows[i]
  if b then return b end
  b = CreateFrame("Button", nil, p)
  b:SetHeight(ROW_H)
  b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW_H)
  b:SetPoint("RIGHT", -6, 0)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints()
  b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
  b.hl:SetVertexColor(Theme.RGBA("gold", 0.10))
  b.text = W.Text(b, 12, "regular", "text")
  b.text:SetPoint("LEFT", 8, 0)
  b.text:SetPoint("RIGHT", -18, 0)
  b.text:SetWordWrap(false)
  b.arrow = W.Text(b, 12, "semibold", "muted")
  b.arrow:SetPoint("RIGHT", -6, 0)
  b.arrow:SetText("›")
  b:SetScript("OnClick", function(self)
    local node = self.node
    if node.children then
      M:OpenLevel(depth + 1, node.children, self)
    else
      M:Close()
      ns.Adapter:LoadGuide(node.group, node.name)
    end
  end)
  b:SetScript("OnEnter", function(self)
    if self.node and self.node.children then
      M:OpenLevel(depth + 1, self.node.children, self)
    else
      closeFrom(depth + 1)
    end
  end)
  p.rows[i] = b
  return b
end

function M:RenderLevel(depth)
  local p = levels[depth]
  local nodes = p.nodes or {}
  local count = math.min(#nodes, MAX_ROWS)
  for i = 1, math.max(count, #p.rows) do
    local b = getRow(p, i, depth)
    local node = nodes[i + p.offset]
    if i <= count and node then
      b.node = node
      b.text:SetText(node.label)
      b.arrow:SetShown(node.children ~= nil)
      b:Show()
    else
      b:Hide()
    end
  end
  p:SetHeight(12 + math.max(1, count) * ROW_H)
end

-- Passt ein Untermenü rechts neben `anchor` noch auf den Bildschirm?
local function fitsRight(anchor)
  local r = anchor:GetRight()
  if not r then return true end
  local ui = UIParent:GetEffectiveScale()
  local rightPx = r * anchor:GetEffectiveScale()
  local screenPx = UIParent:GetRight() * ui
  return rightPx + (WIDTH + 8) * ui <= screenPx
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

function M:Open(anchor)
  if levels[1] and levels[1]:IsShown() then self:Close(); return end
  local tree = M.BuildTree(ns.Adapter:GetGuideList())
  self:OpenLevel(1, tree, anchor)
end
