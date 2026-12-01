local function load(locale)
  _G.GetLocale = locale and function() return locale end or nil
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  return ns
end

return {
  ["deDE und enUS haben dieselben Schlüssel"] = function()
    local ns = load()
    local en, de = ns.LOCALES.enUS, ns.LOCALES.deDE
    for k in pairs(en) do T.truthy(de[k], "deDE fehlt " .. k) end
    for k in pairs(de) do T.truthy(en[k], "enUS fehlt " .. k) end
  end,

  ["unbekannter Schlüssel liefert den Schlüssel"] = function()
    local ns = load()
    T.eq(ns.L["__x"], "__x")
  end,

  ["deDE-Client bekommt deutsche Texte"] = function()
    local ns = load("deDE")
    T.eq(ns.L.NO_GUIDE, "Kein Guide geladen")
  end,

  ["ohne GetLocale gilt enUS"] = function()
    local ns = load()
    T.eq(ns.L.NO_GUIDE, ns.LOCALES.enUS.NO_GUIDE)
  end,

  ["unbekannte Sprache fällt auf enUS zurück"] = function()
    local ns = load("frFR")
    T.eq(ns.L.NO_GUIDE, ns.LOCALES.enUS.NO_GUIDE)
  end,
}
