local ADDON, ns = ...

-- Quest-Daten für den Quest-Check (Teil 7): Questie hat immer Vorrang (alles wie bisher).
-- Ohne Questie: Questgeber und Ort aus RestedXPs geparsten Guide-Schritten (ns.GuideQuests),
-- ohne XP und ohne Vorquest-Ketten – die Bewertung läuft dann nur nach Zeit.
local QD = {}
ns.QuestData = QD

function QD:HasQuestie()
  local q = ns.QuestieData
  return (q and q.IsAvailable and q:IsAvailable()) and true or false
end

-- Index aus allen geparsten Guides. RestedXP parst im Hintergrund nach dem Login weiter: neu
-- aufbauen, sobald mehr Guides fertig sind; ein leerer Index wird nie dauerhaft gemerkt.
function QD:Index()
  local A = ns.Adapter
  local guides = {}
  if A and A.GetParsedGuides then
    local ok, list = pcall(A.GetParsedGuides, A)
    guides = ok and list or {}
  end
  if self.index and self.indexCount == #guides and #guides > 0 then return self.index end
  local ok, idx = pcall(ns.GuideQuests.FromGuides, guides)
  self.index, self.indexCount = ok and idx or {}, #guides
  return self.index
end

function QD:IsAvailable()
  return self:HasQuestie() or (ns.Adapter ~= nil and ns.Adapter.GetParsedGuides ~= nil)
end

-- lokalisierter Titel vom Spiel (falls bekannt), sonst Guide-Text
local function title(id, fallback)
  local api = C_QuestLog and C_QuestLog.GetTitleForQuestID
  if api then
    local ok, t = pcall(api, id)
    if ok and type(t) == "string" and t ~= "" then return t end
  end
  return fallback
end

local function fromGuides(self, id)
  local q = self:Index()[id]
  -- Nur als Ziel eingetragen (`.complete` ohne Annahme in deinen Guides): RestedXP lädt nur die Schritte
  -- deiner Fraktion – nirgends anzunehmen heißt, für dich gibt es keinen Weg zu der Quest (Spieltest
  -- Hyjal: Horde-Quest im gemeinsamen Schritt → „Quest fehlt – Ort unbekannt“ bei Allianz)
  if not (q and q.starters and q.starters[1]) then return nil end
  return { id = id, name = title(id, q.name), xp = nil, preSingle = {}, preGroup = {}, starters = q.starters,
           objectives = q.objectives }
end

-- Questie maßgeblich für alles, was es kennt; Forever-eigene Quests, die Questie nicht kennt,
-- kommen aus den Guides
function QD:GetQuest(id)
  if self:HasQuestie() then
    local q = ns.QuestieData:GetQuest(id)
    if q then return q end
  end
  return fromGuides(self, id)
end

function QD:GetPrereqs(id)
  if self:HasQuestie() then
    local q = ns.QuestieData
    local r
    if q.GetPrereqs then r = q:GetPrereqs(id) else r = q:GetQuest(id) end
    if r then return r end
  end
  return fromGuides(self, id)
end
