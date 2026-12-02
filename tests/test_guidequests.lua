-- Teil 7: Questgeber und Ort aus RestedXPs geparsten Guide-Schritten (ohne Questie).
-- Elemente in der Form, die RestedXP selbst erzeugt (functions.lua: accept/target/goto).
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/GuideQuests.lua", ns)
  return ns.GuideQuests
end

local function accept(id, text) return { tag = "accept", questId = id, text = text } end
local function target(...) return { tag = "target", targets = { ... }, textOnly = true } end
local function gotoEl(zone, x, y, wx, wy, inst)
  return { tag = "goto", zone = zone, x = x, y = y, wx = wx, wy = wy, instance = inst, arrow = true }
end

local GUIDE = { steps = {
  -- ein Questgeber
  { elements = { gotoEl(1453, 49.2, 30.4, 834.75, -9102.3, 0), { text = "Sprecht mit Connor" },
                 accept(1301, "Annehmen: James Hyal"), target("Connor Rivers") } },
  -- zwei Questgeber in einem Schritt: je accept das folgende target/goto
  { elements = { accept(279, "Accept Krazek's Cookery"), target("Karl Boran"), gotoEl(1434, 20, 30, 1, 2, 0),
                 accept(280, "Accept Something"), target("James Halloran"), gotoEl(1434, 40, 50, 3, 4, 0) } },
  -- deutscher Client: „Name::733“ wird bei RestedXP zur Nummer
  { elements = { accept(600, "Annehmt Ein alter Groll"), target("733"), gotoEl(1437, 10, 60, 5, 6, 0) } },
  -- ohne Ort
  { elements = { accept(500, "Accept Ohne Ort") } },
} }

return {
  ["ein Questgeber: Name, Zone, Prozent und Weltkoordinaten"] = function()
    local idx = load().FromGuides({ GUIDE })
    local s = idx[1301].starters[1]
    T.eq(idx[1301].name, "James Hyal")
    T.eq(s.name, "Connor Rivers"); T.eq(s.uiMap, 1453)
    T.near(s.x, 0.492); T.near(s.y, 0.304)
    T.near(s.world.wx, 834.75); T.eq(s.world.instance, 0)
  end,

  ["mehrere accepts im Schritt: jeder bekommt sein eigenes target und goto"] = function()
    local idx = load().FromGuides({ GUIDE })
    T.eq(idx[279].starters[1].name, "Karl Boran"); T.near(idx[279].starters[1].world.wx, 1)
    T.eq(idx[280].starters[1].name, "James Halloran"); T.near(idx[280].starters[1].world.wx, 3)
  end,

  ["NPC-Nummer statt Name (deutscher Client): als id übernommen"] = function()
    local s = load().FromGuides({ GUIDE })[600].starters[1]
    T.eq(s.npcId, 733); T.eq(s.name, nil)
    T.eq(load().FromGuides({ GUIDE })[600].name, "Ein alter Groll")
  end,

  ["Questziele aus .complete gezählt (ohne Questie), reines Überbringen = 0"] = function()
    local g = { steps = {
      { elements = { accept(1301, "Accept A"), target("X") } },
      { elements = { accept(700, "Accept B"), target("Y") } },
      { elements = { { tag = "complete", questId = 700, obj = 1 }, { tag = "complete", questId = 700, obj = 2 } } },
      { elements = { { tag = "complete", questId = 700, obj = 1 } } },
    } }
    local idx = load().FromGuides({ g })
    T.eq(idx[700].objectives, 2, "zwei verschiedene Ziele")
    T.eq(idx[1301].objectives, 0, "nur abgeben")
  end,

  ["ohne Ort und doppelte Guides"] = function()
    local idx = load().FromGuides({ GUIDE, GUIDE })
    T.eq(idx[500].starters[1].uiMap, nil)
    T.eq(#idx[1301].starters, 1, "gleicher Questgeber nur einmal")
    T.eq(load().FromGuides({ { steps = "kaputt" }, {} })[1], nil)
  end,
}
