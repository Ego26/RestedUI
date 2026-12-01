local function load()
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/UI/GuideCheck.lua", ns)
  return ns.GuideCheck
end

local LOG = { { id = 1, title = "Im Guide" }, { id = 2, title = "Nirgends" }, { id = 3, title = "Anderer Guide" } }

return {
  ["Zusammenfassung zählt lohnende fehlende Quests"] = function()
    local s = load().Summarize({ { name = "A", worth = true }, { name = "B", worth = false } }, LOG,
      { [1] = true, [3] = true }, true)
    T.eq(s.missingText, "2 Quests fehlen (1 lohnen sich)")
    T.eq(#s.unused, 1)
    T.eq(s.unused[1].id, 2)
    T.eq(s.unusedText, "1 Quests im Log braucht kein Guide")
    T.eq(s.note, nil)
    T.eq(s.empty, false)
  end,

  ["ohne vollständigen Scan keine Abbruch-Vorschläge"] = function()
    local s = load().Summarize({}, LOG, { [1] = true }, false)
    T.eq(#s.unused, 0)
    T.eq(s.note, "Nicht alle Guides lesbar – keine Abbruch-Vorschläge.")
  end,

  ["nichts zu melden"] = function()
    local s = load().Summarize({}, { { id = 1, title = "x" } }, { [1] = true }, true)
    T.eq(s.empty, true)
  end,
}
