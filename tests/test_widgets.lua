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

  -- Spieltest: rechter Goldrand am Porträt fehlte. Der Rand ist der Streifen zwischen Rand- und
  -- Füllfläche; ist er schmaler als ein Bildschirmpixel, trifft er manchmal keinen Pixel.
  ["PixelInset: Rand mindestens ein Bildschirmpixel breit"] = function()
    local ns = load("normal")
    T.eq(ns.W.PixelInset(1, 768), 1, "1 Einheit = 1 Pixel")
    T.eq(ns.W.PixelInset(2, 1440), 1, "Pixel kleiner als eine Einheit: 1 Einheit reicht")
    T.near(ns.W.PixelInset(0.6, 1080), 768 / 1080 / 0.6, 1e-9, "Pixel größer als eine Einheit")
    T.eq(ns.W.PixelInset(nil, 1080), 1, "ohne Angaben: wie bisher")
  end,

  ["Panel mit Rand: Füllung um einen ganzen Pixel eingerückt"] = function()
    local ns = load("normal")
    local frame = { scale = 0.6 }
    function frame:GetEffectiveScale() return self.scale end
    function frame:HookScript() end
    function frame:CreateTexture()
      local t = { points = {} }
      function t:SetTexture() end
      function t:SetTexCoord() end
      function t:SetVertexColor() end
      function t:SetSize() end
      function t:ClearAllPoints() self.points = {} end
      function t:SetPoint(...) self.points[#self.points + 1] = { ... } end
      return t
    end
    local oldCF, oldPS = _G.CreateFrame, _G.GetPhysicalScreenSize
    _G.CreateFrame = function() return frame end
    _G.GetPhysicalScreenSize = function() return 1920, 1080 end
    local ok, err = pcall(function()
      local p = ns.W.Panel({}, 8, "card", "gold")
      local want = 768 / 1080 / 0.6
      T.near(p._fill.TL.points[1][4], want, 1e-9, "links eingerückt")
      T.near(p._fill.BR.points[1][4], -want, 1e-9, "rechts eingerückt")
      T.eq(p._border.TL.points[1][4], 0, "Rand selbst bleibt außen")
      frame.scale = 2
      p:FitBorder()
      T.eq(p._fill.TL.points[1][4], 1, "größere Skalierung: wieder 1 Einheit")
    end)
    _G.CreateFrame, _G.GetPhysicalScreenSize = oldCF, oldPS
    T.truthy(ok, tostring(err))
  end,
}
