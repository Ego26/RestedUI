-- Rauchtest für Optionsseiten: baut Seiten mit nachsichtigen Rahmen-Attrappen auf, damit fehlende
-- Variablen (z. B. ein nicht definiertes W) headless auffallen statt erst im Spiel.
local function anyObject()
  local o = {}
  return setmetatable(o, { __index = function(_, k)
    if k:find("^Get") then
      return function() return 0 end
    elseif k:find("^Create") then
      return function() return anyObject() end
    end
    return function() end
  end })
end

local function load()
  local old = { CreateFrame = _G.CreateFrame, UIParent = _G.UIParent, GetLocale = _G.GetLocale,
                C_AddOns = _G.C_AddOns }
  _G.CreateFrame = function() return anyObject() end
  _G.UIParent = anyObject()
  _G.GetLocale = function() return "deDE" end
  _G.C_AddOns = { GetAddOnMetadata = function(_, k) return k == "Version" and "1.0.0" or nil end }
  local ns = {}
  for _, f in ipairs({ "RestedUI/Locale.lua", "RestedUI/Core.lua", "RestedUI/Theme.lua", "RestedUI/UI/Widgets.lua",
                       "RestedUI/Options/AceModel.lua", "RestedUI/Options/OwnOptions.lua",
                       "RestedUI/UI/Options/Controls.lua", "RestedUI/UI/Options/Renderer.lua" }) do
    T.loadAddonFile(f, ns)
  end
  return ns, function() for k, v in pairs(old) do _G[k] = v end end
end

return {
  ["Info-Seite baut sich auf (Version, Created by ego26)"] = function()
    local ns, restore = load()
    local ok, err = pcall(ns.OptionRenderer.RenderInfo, ns.OptionRenderer, anyObject(), 400)
    restore()
    T.truthy(ok, tostring(err))
    T.eq(ns.Version(), "1.0.0")
  end,
}
