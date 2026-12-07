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
  -- Nutzerwunsch „nur Schriften, die alles gut darstellen“: Texte nur mit Zeichen, die jede ordentliche
  -- Schrift hat (Latin-1 und übliche Satzzeichen), sonst fliegt fast jede Schrift aus der Liste
  ["Texte ohne seltene Symbole"] = function()
    local ns = load()
    for loc, t in pairs(ns.LOCALES) do
      for k, v in pairs(t) do
        if type(v) == "string" then
          for _, sym in ipairs({ "≈", "›", "→", "←", "✓", "✗", "★" }) do
            T.truthy(not v:find(sym, 1, true), loc .. "." .. k .. " enthält " .. sym)
          end
        end
      end
    end
  end,
}
