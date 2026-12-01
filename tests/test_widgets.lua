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
}
