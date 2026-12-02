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
  -- Guide-Menü: Überschriften, Trenner und Aktionen bauen sich ohne fehlende Variablen auf
  ["Guide-Menü baut sich mit Überschrift, Trenner und Import auf"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/UI/GuideMenu.lua", ns)
    _G.UISpecialFrames = {}
    _G.tinsert = _G.tinsert or table.insert
    local imported = false
    ns.Adapter = {
      GetGuideList = function() return { { display = "RestedXP Forever Route (A)", weight = 1,
        guides = { { name = "1-10", group = "RestedXP Forever Route (A)", displayName = "1-10" } } } } end,
      ShowUnusedGuides = function() return false end,
      CanImport = function() return true end,
      OpenImport = function() imported = true end,
    }
    -- Klick-Handler und Anker der Zeilen mitschreiben
    _G.CreateFrame = function()
      local o = anyObject()
      local scripts, points = {}, {}
      rawset(o, "scripts", scripts); rawset(o, "points", points)
      rawset(o, "SetScript", function(_, name, fn) scripts[name] = fn end)
      rawset(o, "SetPoint", function(_, p) points[#points + 1] = p end)
      rawset(o, "ClearAllPoints", function() for k in pairs(points) do points[k] = nil end end)
      return o
    end
    local ok, err = pcall(ns.GuideMenu.Open, ns.GuideMenu, anyObject())
    T.truthy(ok, tostring(err))
    local p = _G.RestedUIGuideMenu
    local nodes = p.nodes
    T.eq(nodes[1].header, true)
    T.eq(nodes[#nodes - 1].label, "Guide importieren")
    -- Spieltest: Klick auf „Guide importieren“ tat nichts → über den echten Klick-Handler der Zeile
    local row = p.rows[#nodes - 1]
    T.eq(row.node, nodes[#nodes - 1])
    -- Zeilen nur oben verankert: ein „RIGHT“-Anker legt auch die senkrechte Mitte fest
    T.eq(table.concat(row.points, ","), "TOPLEFT,TOPRIGHT")
    row.scripts.OnClick(row, "LeftButton")
    restore()
    T.eq(imported, true)
  end,

  -- Kartenvorschau: Aufbau samt Maus-Handlern (Zoom, Ziehen, Rechtsklick) ohne fehlende Variablen
  ["Kartenvorschau baut sich auf, Mausrad ohne Ansicht tut nichts"] = function()
    local ns, restore = load()
    T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
    T.loadAddonFile("RestedUI/UI/ViewModel.lua", ns)
    local scripts = {}
    _G.CreateFrame = function()
      local o = anyObject()
      rawset(o, "SetScript", function(_, name, fn) scripts[name] = fn end)
      return o
    end
    T.loadAddonFile("RestedUI/UI/MapPreview.lua", ns)
    local ok, err = pcall(ns.MapPreview.Create, ns.MapPreview, anyObject())
    T.truthy(ok, tostring(err))
    T.truthy(scripts.OnMouseWheel and scripts.OnDragStart and scripts.OnClick, "Maus-Handler gesetzt")
    local okW, errW = pcall(scripts.OnMouseWheel, {}, 1) -- Vorschau noch ohne Ansicht
    restore()
    T.truthy(okW, tostring(errW))
  end,

  ["Info-Seite baut sich auf (Version, Created by ego26)"] = function()
    local ns, restore = load()
    local ok, err = pcall(ns.OptionRenderer.RenderInfo, ns.OptionRenderer, anyObject(), 400)
    restore()
    T.truthy(ok, tostring(err))
    T.eq(ns.Version(), "1.0.0")
  end,
}
