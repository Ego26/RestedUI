-- Teil 7: Quest-Daten – Questie hat Vorrang, sonst Questgeber/Ort aus allen RestedXP-Guides
local function load(questie, adapter)
  local ns = { QuestieData = questie, Adapter = adapter }
  T.loadAddonFile("RestedUI/Quest/GuideQuests.lua", ns)
  T.loadAddonFile("RestedUI/Quest/QuestData.lua", ns)
  return ns.QuestData
end

local function fakeAdapter(texts)
  local a = { calls = 0 }
  function a:GetGuideTexts() self.calls = self.calls + 1; return texts end
  function a:ResolveGuideLocation(zone, x, y)
    if zone == "Wetlands" then return { uiMap = 1437, x = tonumber(x) / 100, y = tonumber(y) / 100 } end
  end
  return a
end

local GUIDE = "step\n>>Talk to |cRXP_FRIENDLY_Connor Rivers|r\n.accept 1301 >>Accept James Hyal\n.target Connor Rivers\n.goto Wetlands,10,60\n"

return {
  ["mit Questie: alles aus Questie (wie bisher)"] = function()
    local questie = {
      IsAvailable = function() return true end,
      GetQuest = function(_, id) return { id = id, name = "Q" .. id, xp = 500, preSingle = { 1 }, preGroup = {}, starters = {} } end,
      GetPrereqs = function(_, id) return { id = id, preSingle = { 1 }, preGroup = {} } end,
    }
    local QD = load(questie, fakeAdapter({ GUIDE }))
    T.eq(QD:IsAvailable(), true)
    T.eq(QD:GetQuest(1301).xp, 500)
    T.eq(QD:GetPrereqs(1301).preSingle[1], 1)
    T.eq(QD:HasQuestie(), true)
  end,

  ["ohne Questie: Questgeber und Ort aus den Guides, keine XP, keine Vorquests"] = function()
    local adapter = fakeAdapter({ GUIDE })
    local QD = load(nil, adapter)
    T.eq(QD:IsAvailable(), true)
    T.eq(QD:HasQuestie(), false)
    local q = QD:GetQuest(1301)
    T.eq(q.name, "James Hyal"); T.eq(q.xp, nil)
    T.eq(#q.preSingle, 0); T.eq(#q.preGroup, 0)
    T.eq(q.starters[1].name, "Connor Rivers"); T.eq(q.starters[1].uiMap, 1437)
    T.eq(QD:GetQuest(9999), nil)
    QD:GetQuest(1302)
    T.eq(adapter.calls, 1, "Index nur einmal aufgebaut")
  end,

  ["Questie installiert, aber (noch) nicht bereit: Guides als Rückfall"] = function()
    local questie = { IsAvailable = function() return false end }
    local QD = load(questie, fakeAdapter({ GUIDE }))
    T.eq(QD:GetQuest(1301).starters[1].name, "Connor Rivers")
  end,
}
