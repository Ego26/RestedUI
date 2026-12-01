-- Schriftskalierung der Bausteine (mit minimalen WoW-Attrappen)
local function fontString()
  local fs = {}
  function fs:SetFont(path, size) self.path, self.size = path, size; return true end
  function fs:SetTextColor() end
  function fs:SetJustifyH() end
  function fs:SetJustifyV() end
  function fs:SetWordWrap() end
  return fs
end

local function load(fontSize)
  local oldCF, oldUI = _G.CreateFrame, _G.UIParent
  _G.CreateFrame, _G.UIParent = nil, nil -- kein Font-Preloader in Theme.lua
  local ns = {}
  ns.FONT_SCALE = { small = 0.9, normal = 1, large = 1.15 }
  ns.db = { window = { fontSize = fontSize } }
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  T.loadAddonFile("RestedUI/UI/Widgets.lua", ns)
  _G.CreateFrame, _G.UIParent = oldCF, oldUI
  local parent = { CreateFontString = function() return fontString() end }
  return ns, parent
end

return {
  ["Text nutzt den Schriftfaktor"] = function()
    local ns, parent = load("large")
    local fs = ns.W.Text(parent, 12)
    T.eq(fs.size, 14)
  end,

  -- Spieltest: Deckkraft unter 40 % – dann Textschatten, aber nur im Fenster (Pfeil hat eigenen)
  ["SetTextShadow: nur Texte unterhalb des Rahmens"] = function()
    local ns = load("normal")
    local root = {}
    local child = { GetParent = function() return root end }
    local other = {}
    local function parentOf(p)
      return { CreateFontString = function()
        local fs = fontString()
        function fs:GetParent() return p end
        function fs:SetShadowOffset(x, y) self.sx, self.sy = x, y end
        function fs:SetShadowColor(r, g, b, a) self.sa = a end
        return fs
      end }
    end
    local inside = ns.W.Text(parentOf(child), 12)
    local outside = ns.W.Text(parentOf(other), 12)
    outside:SetShadowOffset(1, -1)
    ns.W.SetTextShadow(true, root)
    T.eq(inside.sx, 1); T.eq(inside.sy, -1); T.truthy(inside.sa > 0)
    ns.W.SetTextShadow(false, root)
    T.eq(inside.sx, 0); T.eq(inside.sa, 0)
    T.eq(outside.sx, 1, "Text außerhalb unberührt")
  end,

  ["ApplyFontScale skaliert alle registrierten Texte neu"] = function()
    local ns, parent = load("normal")
    local a, b = ns.W.Text(parent, 12), ns.W.Text(parent, 10)
    T.eq(a.size, 12)
    ns.W.ApplyFontScale(0.9)
    T.eq(a.size, 11)
    T.eq(b.size, 9)
  end,

  -- Teil 6: Tiefe ohne Mausfänger – Schatten sind Texturen ganz unten im Rahmen
  ["Shadow: 8 Randtexturen unter Rahmen und Füllung, über den Rand hinaus"] = function()
    local ns = load("normal")
    local texs = {}
    local frame = {}
    function frame:CreateTexture(_, layer, _, sub)
      local t = { layer = layer, sub = sub, points = {} }
      function t:SetTexture(p) self.path = p end
      function t:SetTexCoord() end
      function t:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
      function t:SetSize(w, h) self.w, self.h = w, h end
      function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
      texs[#texs + 1] = t
      return t
    end
    local sh = ns.W.Shadow(frame, 12)
    T.eq(#texs, 8, "ohne Mittelstück")
    for _, t in ipairs(texs) do
      T.eq(t.layer, "BACKGROUND"); T.eq(t.sub, -8)
      T.truthy(t.path:find("shadow", 1, true), "Schattentextur")
      T.eq(t.color[1], 0); T.truthy(t.color[4] > 0 and t.color[4] <= 0.6, "dezent")
    end
    T.eq(sh.TL.points[1][4], -12, "ragt links hinaus"); T.eq(sh.TL.points[1][5], 12, "ragt oben hinaus")
  end,
}
