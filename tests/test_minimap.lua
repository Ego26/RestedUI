local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/UI/MinimapButton.lua", ns)
  return ns.MinimapButton
end

-- Duldsame Rahmen-Attrappe: jede unbekannte Methode ist eine leere Funktion;
-- Texturen und Skript-Handler werden aufgezeichnet.
local function stubFrame()
  local f = { textures = {}, scripts = {} }
  local function permissive(t)
    return setmetatable(t, { __index = function() return function() end end })
  end
  function f:CreateTexture(_, layer)
    local tex = permissive({ layer = layer })
    function tex:SetTexture(p) self.path = p end
    function tex:SetSize(w, h) self.w, self.h = w, h end
    self.textures[#self.textures + 1] = tex
    return tex
  end
  function f:SetScript(name, fn) self.scripts[name] = fn end
  function f:GetFrameLevel() return 1 end
  function f:GetWidth() return 140 end
  function f:GetHeight() return 140 end
  return permissive(f)
end

local function createButton()
  local oldCF, oldUI, oldMM = _G.CreateFrame, _G.UIParent, _G.Minimap
  _G.CreateFrame, _G.UIParent = nil, nil -- kein Font-Preloader in Theme.lua
  local ns = { db = { minimap = { angle = 200 } }, L = { OPT_MINIMAP_TIP = "tip" } }
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  T.loadAddonFile("RestedUI/UI/Widgets.lua", ns) -- wie in der toc vor dem Knopf (glatte Texturen)
  T.loadAddonFile("RestedUI/UI/MinimapButton.lua", ns)
  local created
  _G.CreateFrame = function() created = stubFrame(); return created end
  _G.Minimap = stubFrame()
  local ok, err = pcall(ns.MinimapButton.Create, ns.MinimapButton)
  _G.CreateFrame, _G.UIParent, _G.Minimap = oldCF, oldUI, oldMM
  T.truthy(ok, tostring(err))
  return created, ns
end

return {
  ["Knopf zeigt das Logo S1 (22 px) im Goldring statt des R-Texts"] = function()
    local b, ns = createButton()
    local logo
    for _, tex in ipairs(b.textures) do
      if tex.path == ns.Theme.TEX.logoSmall then logo = tex end
    end
    T.truthy(logo, "Logo-Textur")
    T.eq(logo.w, 22); T.eq(logo.h, 22)
    T.eq(rawget(b, "text"), nil, "kein R-Text mehr")
    T.truthy(b.ring, "Goldring bleibt")
  end,

  ["Klick, Ziehen und Tooltip bleiben verdrahtet"] = function()
    local b = createButton()
    T.truthy(b.scripts.OnClick, "OnClick")
    T.truthy(b.scripts.OnDragStart, "OnDragStart")
    T.truthy(b.scripts.OnEnter, "OnEnter")
  end,

  -- wie RestedXPs Minimap-Knopf: Linksklick Guide-Fenster, Rechtsklick Einstellungen (Spieltest)
  ["Linksklick: Guide-Fenster, Rechtsklick: Einstellungen"] = function()
    local b, ns = createButton()
    local calls = {}
    ns.GuideWindow = { Toggle = function() calls[#calls + 1] = "guide" end }
    ns.OptionsWindow = { Toggle = function() calls[#calls + 1] = "options" end }
    b.scripts.OnClick(b, "LeftButton")
    b.scripts.OnClick(b, "RightButton")
    T.eq(table.concat(calls, ","), "guide,options")
  end,

  ["Position auf dem Kreis: 0° rechts, 90° oben, 180° links"] = function()
    local MB = load()
    local x, y = MB.Position(0, 80)
    T.near(x, 80); T.near(y, 0)
    x, y = MB.Position(90, 80)
    T.near(x, 0); T.near(y, 80)
    x, y = MB.Position(180, 80)
    T.near(x, -80); T.near(y, 0)
  end,

  ["Winkel aus Mausposition relativ zur Minimap-Mitte"] = function()
    local MB = load()
    T.near(MB.Angle(0, 10), 90)
    T.near(MB.Angle(-10, 0), 180)
  end,
}
