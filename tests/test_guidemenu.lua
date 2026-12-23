local function load()
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/UI/GuideMenu.lua", ns)
  return ns.GuideMenu, ns
end

local function g(name, group, subgroup, displayName)
  return { name = name, group = group, subgroup = subgroup, displayName = displayName or name }
end

-- nur die Gruppen-Knoten (ohne Überschriften, Trenner, Aktionen)
local function groups(tree)
  local out = {}
  for _, n in ipairs(tree) do if n.children then out[#out + 1] = n end end
  return out
end

return {
  ["Gruppen nach Gewicht sortiert, dann nach Name; Überschrift davor wie bei RestedXP"] = function()
    local M = load()
    local tree = M.BuildTree({
      { display = "B", weight = 2, guides = { g("x", "B") } },
      { display = "A", weight = 1, guides = { g("y", "A") } },
      { display = "C", weight = 1, guides = { g("z", "C") } },
    })
    T.eq(tree[1].header, true); T.eq(tree[1].label, "Verfügbare Guides")
    local gr = groups(tree)
    T.eq(gr[1].label, "A"); T.eq(gr[2].label, "C"); T.eq(gr[3].label, "B")
  end,

  -- Spieltest: „Weitere Guides“ zeigte dieselben Namen doppelt. RestedXP zeigt *-Gruppen nur mit
  -- seiner Option „Ungenutzte Guides anzeigen“, unter eigener Überschrift.
  ["*-Gruppen nur mit showUnused, unter eigener Überschrift"] = function()
    local M = load()
    local list = {
      { display = "*Alt", weight = 0, guides = { g("x", "*Alt") } },
      { display = "Main", weight = 5, guides = { g("y", "Main") } },
    }
    local tree = M.BuildTree(list)
    T.eq(#groups(tree), 1); T.eq(groups(tree)[1].label, "Main")
    tree = M.BuildTree(list, { showUnused = true })
    local gr = groups(tree)
    T.eq(#gr, 2); T.eq(gr[2].label, "Alt")
    T.eq(tree[3].header, true); T.eq(tree[3].label, "Ungenutzte Guides")
  end,

  ["Aktionen unten nach einem Trenner (Guide importieren, Einstellungen)"] = function()
    local M = load()
    local run = function() end
    local tree = M.BuildTree({ { display = "Main", weight = 1, guides = { g("y", "Main") } } },
      { actions = { { label = "Guide importieren", icon = "import", run = run } } })
    T.eq(tree[#tree - 1].separator, true)
    T.eq(tree[#tree].label, "Guide importieren"); T.eq(tree[#tree].run, run); T.eq(tree[#tree].icon, "import")
    -- ohne Guides: nur die Aktion, kein Trenner davor
    tree = M.BuildTree({}, { actions = { { label = "Guide importieren", run = run } } })
    T.eq(#tree, 1); T.eq(tree[1].run, run)
  end,

  ["„RestedXP “ vor Gruppennamen weglassen (stand abgeschnitten im Menü)"] = function()
    local M = load()
    local tree = M.BuildTree({ { display = "RestedXP Forever Route (A)", weight = 1, guides = { g("y", "x") } } })
    T.eq(groups(tree)[1].label, "Forever Route (A)")
  end,

  ["mehrere subgroups bekommen Zwischenknoten, eine nicht"] = function()
    local M = load()
    local gr = groups(M.BuildTree({
      { display = "G1", weight = 1, guides = { g("b", "G1", "30-40"), g("a", "G1", "20-30") } },
      { display = "G2", weight = 2, guides = { g("c", "G2", "40-50"), g("d", "G2", "40-50") } },
    }))
    T.eq(#gr[1].children, 2)
    T.eq(gr[1].children[1].label, "20-30")
    T.eq(gr[1].children[1].children[1].name, "a")
    T.eq(#gr[2].children, 2)
    T.eq(gr[2].children[1].name, "c") -- direkt Blätter
  end,

  ["Blatt-Daten und alphabetische Sortierung nach displayName"] = function()
    local M = load()
    local gr = groups(M.BuildTree({
      { display = "RestedXP Alliance 30-40", weight = 1, guides = {
        g("33-34 Thousand Needles", "RestedXP Alliance 30-40"),
        g("32-33 Hillsbrad/Arathi", "RestedXP Alliance 30-40"),
      } },
    }))
    local leaf = gr[1].children[1]
    T.eq(leaf.label, "32-33 Hillsbrad/Arathi")
    T.eq(leaf.group, "RestedXP Alliance 30-40")
    T.eq(leaf.name, "32-33 Hillsbrad/Arathi")
    T.eq(leaf.children, nil)
  end,

  ["Farbcodes im displayName stören die Sortierung nicht"] = function()
    local M = load()
    local gr = groups(M.BuildTree({
      { display = "G", weight = 1, guides = { g("b", "G", nil, "|cffff0000B|r"), g("a", "G", nil, "A") } },
    }))
    T.eq(gr[1].children[1].name, "a")
  end,

  ["leere Liste ergibt leeren Baum"] = function()
    local M = load()
    T.eq(#M.BuildTree({}), 0)
  end,

  -- Spieltest 45-46 Tanaris („bin ich wirklich fertig?“): Fortschritt neben dem Guide, offene Quests im Tooltip
  ["Fortschritt: ✓ bei fertig, sonst „N offen“ – auch bei noch nicht angefangenen Guides"] = function()
    local M = load()
    T.eq(M.ProgressLabel({ state = "done", open = {} }).check, true)
    local open = M.ProgressLabel({ state = "open", open = { {}, {}, {} } })
    T.eq(open.text, "3 offen"); T.eq(open.check, nil)
    T.eq(M.ProgressLabel({ state = "none", open = { {}, {} } }).text, "2 offen", "noch nicht angefangen")
    T.eq(M.ProgressLabel(nil), nil)
  end,

  ["Fortschritt-Tooltip: offene Quests mit Namen, lange Listen gekürzt"] = function()
    local M = load()
    local name = function(q) return "Q" .. q.id end
    local lines = M.ProgressTooltip({ state = "open", open = { { id = 1 }, { id = 2 } } }, "|cffffffff45-46 Tanaris|r", name)
    T.eq(lines[1], "Noch offen in 45-46 Tanaris:"); T.eq(lines[2], "• Q1"); T.eq(lines[3], "• Q2"); T.eq(#lines, 3)
    local many = {}
    for i = 1, 15 do many[i] = { id = i } end
    lines = M.ProgressTooltip({ state = "open", open = many }, "G", name)
    T.eq(#lines, 1 + M.TIP_MAX + 1); T.eq(lines[#lines], "… und " .. (15 - M.TIP_MAX) .. " weitere")
    T.eq(M.ProgressTooltip({ state = "done", open = {} }, "G", name)[1], "Alle Quests dieses Guides abgegeben")
    T.eq(M.ProgressTooltip(nil, "G", name), nil)
    T.eq(M.ProgressTooltip({ state = "none", open = { { id = 7 } } }, "G", name)[2], "• Q7", "nicht angefangen: alle offen")
  end,

  ["Fortschritt-Tooltip: gleichnamige Teile einer Questreihe stehen in einer Zeile"] = function()
    local M = load()
    local names = { "Der vermisste Diplomat", "Hunger!", "Der vermisste Diplomat", "Der vermisste Diplomat" }
    local lines = M.ProgressTooltip({ state = "open", open = { { id = 1 }, { id = 2 }, { id = 3 }, { id = 4 } } }, "G",
      function(q) return names[q.id] end)
    T.eq(#lines, 3)
    T.eq(lines[2], "• Der vermisste Diplomat (3 Teile)"); T.eq(lines[3], "• Hunger!")
  end,
}
