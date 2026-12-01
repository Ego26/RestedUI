local ADDON, ns = ...

-- Quest-Daten für den Quest-Check (Teil 7): Questie hat immer Vorrang (alles wie bisher).
-- Ohne Questie: Questgeber und Ort aus allen RestedXP-Guides (ns.GuideQuests), ohne XP und ohne
-- Vorquest-Ketten – die Bewertung läuft dann nur nach Zeit.
local QD = {}
ns.QuestData = QD

function QD:HasQuestie()
  local q = ns.QuestieData
  return (q and q.IsAvailable and q:IsAvailable()) and true or false
end

-- Index aller Guides: einmal aufbauen (Entpacken kostet etwas Zeit), Fehler nie nach außen
function QD:Index()
  if self.index then return self.index end
  local A = ns.Adapter
  local idx = {}
  if A and A.GetGuideTexts then
    local function resolve(zone, x, y) return A:ResolveGuideLocation(zone, x, y) end
    local ok, texts = pcall(A.GetGuideTexts, A)
    for _, text in ipairs(ok and texts or {}) do
      local okP, part = pcall(ns.GuideQuests.Parse, text, resolve)
      if okP then ns.GuideQuests.Merge(idx, part) end
    end
  end
  self.index = idx
  return idx
end

function QD:IsAvailable()
  return self:HasQuestie() or (ns.Adapter ~= nil and ns.Adapter.GetGuideTexts ~= nil)
end

local function fromGuides(self, id)
  local q = self:Index()[id]
  if not q then return nil end
  return { id = id, name = q.name, xp = nil, preSingle = {}, preGroup = {}, starters = q.starters }
end

function QD:GetQuest(id)
  if self:HasQuestie() then return ns.QuestieData:GetQuest(id) end
  return fromGuides(self, id)
end

function QD:GetPrereqs(id)
  if self:HasQuestie() then
    local q = ns.QuestieData
    if q.GetPrereqs then return q:GetPrereqs(id) end
    return q:GetQuest(id)
  end
  return fromGuides(self, id)
end
