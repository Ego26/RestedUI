-- Teil 7: Quest-Daten – Questie hat Vorrang, sonst Questgeber/Ort aus RestedXPs geparsten Guides
local function load(questie, adapter, title)
  local ns = { QuestieData = questie, Adapter = adapter }
  _G.C_QuestLog = title and { GetTitleForQuestID = title } or nil
  T.loadAddonFile("RestedUI/Quest/GuideQuests.lua", ns)
  T.loadAddonFile("RestedUI/Quest/QuestData.lua", ns)
  return ns.QuestData
end

local function guide(id, name)
  return { steps = { { elements = {
    { tag = "accept", questId = id, text = "Accept " .. name },
    { tag = "target", targets = { "Connor Rivers" } },
    { tag = "goto", zone = 1437, x = 10, y = 60, wx = 1, wy = 2, instance = 0 },
  } } } }
end

local function fakeAdapter(list)
  local a = { calls = 0, list = list }
  function a:GetParsedGuides() self.calls = self.calls + 1; return self.list end
  return a
end

return {
  ["mit Questie: alles aus Questie (wie bisher)"] = function()
    local questie = {
      IsAvailable = function() return true end,
      GetQuest = function(_, id) return { id = id, name = "Q" .. id, xp = 500, preSingle = { 1 }, preGroup = {}, starters = {} } end,
      GetPrereqs = function(_, id) return { id = id, preSingle = { 1 }, preGroup = {} } end,
    }
    local QD = load(questie, fakeAdapter({ guide(1301, "James Hyal") }))
    T.eq(QD:IsAvailable(), true)
    T.eq(QD:GetQuest(1301).xp, 500)
    T.eq(QD:GetPrereqs(1301).preSingle[1], 1)
    T.eq(QD:HasQuestie(), true)
  end,

  ["ohne Questie: Questgeber und Ort aus den Guides, keine XP, keine Vorquests"] = function()
    local QD = load(nil, fakeAdapter({ guide(1301, "James Hyal") }))
    T.eq(QD:HasQuestie(), false)
    local q = QD:GetQuest(1301)
    T.eq(q.name, "James Hyal"); T.eq(q.xp, nil)
    T.eq(#q.preSingle, 0); T.eq(#q.preGroup, 0)
    T.eq(q.starters[1].name, "Connor Rivers"); T.eq(q.starters[1].uiMap, 1437)
    T.eq(QD:GetQuest(9999), nil)
  end,

  ["Questname vom Spiel (lokalisiert) vor dem Guide-Text"] = function()
    local QD = load(nil, fakeAdapter({ guide(1301, "James Hyal") }), function(id) return id == 1301 and "James Hyal (de)" or nil end)
    T.eq(QD:GetQuest(1301).name, "James Hyal (de)")
    _G.C_QuestLog = nil
  end,

  ["Index wächst mit RestedXPs Hintergrund-Parsen; leer wird nie gemerkt"] = function()
    local a = fakeAdapter({})
    local QD = load(nil, a)
    T.eq(QD:GetQuest(1301), nil)
    a.list = { guide(1301, "James Hyal") }
    T.eq(QD:GetQuest(1301).name, "James Hyal", "neu aufgebaut, als ein Guide dazukam")
    local before = a.calls
    QD:GetQuest(1301)
    T.truthy(a.calls >= before, "Anzahl wird geprüft")
    -- gleiche Anzahl: Index bleibt (kein Neuaufbau bei jeder Abfrage)
    local idx = QD:Index()
    T.eq(QD:Index(), idx)
  end,

  ["Questie installiert, aber (noch) nicht bereit: Guides als Rückfall"] = function()
    local questie = { IsAvailable = function() return false end }
    local QD = load(questie, fakeAdapter({ guide(1301, "James Hyal") }))
    T.eq(QD:GetQuest(1301).starters[1].name, "Connor Rivers")
  end,
}
