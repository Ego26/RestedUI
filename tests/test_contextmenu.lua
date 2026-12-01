local function load()
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/UI/ContextMenu.lua", ns)
  return ns.ContextMenu
end

local ALL = { reload = true, options = true, feedback = true }

local function keys(items)
  local t = {}
  for i, it in ipairs(items) do t[i] = it.key end
  return table.concat(t, ",")
end

return {
  ["aktueller Schritt: Überspringen statt Springen"] = function()
    local items = load().Items({ stepIndex = 14, isCurrent = true, can = ALL })
    -- Spieltest: „Als erledigt markieren“ auch für den ganzen (aktuellen) Schritt
    T.eq(keys(items), "skipStep,completeStep,reload,otherGuide,options,feedback")
    T.eq(items[2].text, "Schritt als erledigt markieren")
    T.eq(items[1].text, "Schritt überspringen")
    T.eq(items[6].text, "Feedback zu Schritt 14")
  end,

  ["anderer Schritt: Springen mit Nummer"] = function()
    local items = load().Items({ stepIndex = 9, isCurrent = false, can = ALL })
    T.eq(items[1].key, "goto")
    T.eq(items[1].text, "Zu Schritt 9 springen")
  end,

  ["Aufgabe: überspringen bzw. zurücknehmen, Info-Zeile ohne"] = function()
    local CM = load()
    -- „Als erledigt markieren“ wie bei Zygor (Spieltest), nur für offene Aufgaben
    T.eq(keys(CM.Items({ stepIndex = 14, isCurrent = true, task = { skipped = false }, can = {} })),
      "skipStep,completeStep,completeTask,skipTask,otherGuide")
    T.eq(keys(CM.Items({ stepIndex = 14, isCurrent = true, task = { completed = true }, can = {} })),
      "skipStep,completeStep,skipTask,otherGuide")
    local items = CM.Items({ stepIndex = 14, isCurrent = true, task = {}, can = {} })
    T.eq(items[3].text, "Als erledigt markieren")
    T.eq(keys(CM.Items({ stepIndex = 14, isCurrent = true, task = { skipped = true }, can = {} })),
      "skipStep,completeStep,unskipTask,otherGuide")
    T.eq(keys(CM.Items({ stepIndex = 14, isCurrent = true, task = { info = true }, can = {} })),
      "skipStep,completeStep,otherGuide")
  end,

  ["fehlende Fähigkeit blendet Eintrag aus"] = function()
    local items = load().Items({ stepIndex = 3, isCurrent = false, can = { options = true } })
    T.eq(keys(items), "goto,otherGuide,options")
  end,
}
