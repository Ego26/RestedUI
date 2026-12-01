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

return {
  ["Gruppen nach Gewicht sortiert, dann nach Name"] = function()
    local M = load()
    local tree = M.BuildTree({
      { display = "B", weight = 2, guides = { g("x", "B") } },
      { display = "A", weight = 1, guides = { g("y", "A") } },
      { display = "C", weight = 1, guides = { g("z", "C") } },
    })
    T.eq(tree[1].label, "A"); T.eq(tree[2].label, "C"); T.eq(tree[3].label, "B")
  end,

  ["Gruppen mit * landen unter Weitere am Ende"] = function()
    local M, ns = load()
    local tree = M.BuildTree({
      { display = "*Alt", weight = 0, guides = { g("x", "*Alt") } },
      { display = "Main", weight = 5, guides = { g("y", "Main") } },
    })
    T.eq(#tree, 2)
    T.eq(tree[1].label, "Main")
    T.eq(tree[2].label, "Weitere Guides")
    T.eq(tree[2].children[1].label, "Alt")
  end,

  ["mehrere subgroups bekommen Zwischenknoten, eine nicht"] = function()
    local M = load()
    local tree = M.BuildTree({
      { display = "G1", weight = 1, guides = { g("b", "G1", "30-40"), g("a", "G1", "20-30") } },
      { display = "G2", weight = 2, guides = { g("c", "G2", "40-50"), g("d", "G2", "40-50") } },
    })
    T.eq(#tree[1].children, 2)
    T.eq(tree[1].children[1].label, "20-30")
    T.eq(tree[1].children[1].children[1].name, "a")
    T.eq(#tree[2].children, 2)
    T.eq(tree[2].children[1].name, "c") -- direkt Blätter
  end,

  ["Blatt-Daten und alphabetische Sortierung nach displayName"] = function()
    local M = load()
    local tree = M.BuildTree({
      { display = "RestedXP Alliance 30-40", weight = 1, guides = {
        g("33-34 Thousand Needles", "RestedXP Alliance 30-40"),
        g("32-33 Hillsbrad/Arathi", "RestedXP Alliance 30-40"),
      } },
    })
    local leaf = tree[1].children[1]
    T.eq(leaf.label, "32-33 Hillsbrad/Arathi")
    T.eq(leaf.group, "RestedXP Alliance 30-40")
    T.eq(leaf.name, "32-33 Hillsbrad/Arathi")
    T.eq(leaf.children, nil)
  end,

  ["Farbcodes im displayName stören die Sortierung nicht"] = function()
    local M = load()
    local tree = M.BuildTree({
      { display = "G", weight = 1, guides = { g("b", "G", nil, "|cffff0000B|r"), g("a", "G", nil, "A") } },
    })
    T.eq(tree[1].children[1].name, "a")
  end,

  ["leere Liste ergibt leeren Baum"] = function()
    local M = load()
    T.eq(#M.BuildTree({}), 0)
  end,
}
