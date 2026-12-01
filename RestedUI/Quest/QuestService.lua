local ADDON, ns = ...

-- Quest-Check-Dienst: fehlende Quests des aktiven Schritts → Vorschritte mit Ort,
-- Bewertung und Navigation; dauerhaftes Überspringen ganzer Ketten.
-- deps: adapter, questie, state, playerPos, worldOf, travelSec, xpPerMin, cdb, settings
local QSvc = { presteps = {}, guided = {} }
ns.QuestService = QSvc

function QSvc:SetDeps(deps)
  self.deps = deps
  self.presteps, self.guided, self.guideKey, self.sig = {}, {}, nil, nil
end

local function getQuestFn(d)
  return function(id) return d.questie:GetQuest(id) end
end

local function skippedSet(d)
  local cdb = d.cdb()
  cdb.skippedQuests = cdb.skippedQuests or {}
  return cdb.skippedQuests
end

-- Übersprungene Quests + deren Abhängige im geladenen Guide auf RestedXP anwenden
function QSvc:ApplySkips()
  local d = self.deps
  local skipped = skippedSet(d)
  if not next(skipped) then return end
  local set = {}
  for id in pairs(skipped) do set[id] = true end
  local dep = ns.QuestCheck.Dependents(skipped, d.adapter:GetGuideQuestIds(), getQuestFn(d))
  for id in pairs(dep) do set[id] = true end
  d.adapter:ApplyQuestSkips(set)
end

local function sumXP(ids, getQuest)
  local total, any = 0, false
  for id in pairs(ids) do
    local q = getQuest(id)
    if q and q.xp then total, any = total + q.xp, true end
  end
  return any and total or nil
end

function QSvc:BuildPrestep(m, guideIds)
  local d = self.deps
  local getQuest = getQuestFn(d)
  local firstId = m.chain[1] or m.questId
  local quest = getQuest(firstId)
  if not quest then return nil end
  local p = { questId = m.questId, forQuest = m.forQuest, kind = m.kind, chain = m.chain, quest = quest }
  local missing = getQuest(m.questId)
  p.missingName = missing and missing.name or quest.name
  p.chainNames = {}
  for i, id in ipairs(m.chain) do
    local q = getQuest(id)
    p.chainNames[i] = q and q.name or tostring(id)
  end
  for _, s in ipairs(quest.starters or {}) do
    if s.uiMap then p.starter = s break end
  end
  p.starter = p.starter or (quest.starters or {})[1]
  if p.starter and p.starter.uiMap then
    p.location = d.worldOf(p.starter.uiMap, p.starter.x, p.starter.y)
  end

  local chainSet = {}
  for _, id in ipairs(m.chain) do chainSet[id] = true end
  local follow = ns.QuestCheck.Dependents(chainSet, guideIds, getQuest)
  local followCount = 0
  for _ in pairs(follow) do followCount = followCount + 1 end
  p.followCount = followCount

  if p.location then
    local player = d.playerPos()
    local target = d.adapter:GetArrowTarget()
    local detour
    if player and target and target.instance == p.location.instance then
      detour = d.travelSec(player, p.location) + d.travelSec(p.location, target) - d.travelSec(player, target)
    elseif player then
      detour = d.travelSec(player, p.location)
    end
    if detour then
      local chainXP = sumXP(chainSet, getQuest)
      local r = ns.QuestCheck.Evaluate({
        detourSec = math.max(0, detour), chainXP = chainXP, followXP = sumXP(follow, getQuest) or 0,
        xpPerMin = d.xpPerMin(), maxTimeOnlySec = d.settings().maxTimeOnlySec,
      })
      p.worth, p.minutes, p.xp, p.timeOnly = r.worth, r.minutes, r.xp, r.timeOnly
    end
  end
  p.guided = (p.location ~= nil) and (p.worth or self.guided[p.questId]) and true or false
  return p
end

function QSvc:Refresh()
  local d = self.deps
  if not d then return end
  local presteps = {}
  if d.settings().enabled and d.questie:IsAvailable() then
    local key = d.adapter:GetGuideKey()
    if key ~= self.guideKey then
      self.guideKey, self.guided = key, {}
      self:ApplySkips()
    end
    local skipped = skippedSet(d)
    local guideIds = d.adapter:GetGuideQuestIds()
    for _, step in ipairs(d.adapter:GetActiveSteps()) do
      for _, m in ipairs(ns.QuestCheck.FindMissing(step, d.state, getQuestFn(d))) do
        local isSkipped = skipped[m.forQuest] or skipped[m.questId]
        for _, id in ipairs(m.chain) do if skipped[id] then isSkipped = true end end
        if not isSkipped then
          local p = self:BuildPrestep(m, guideIds)
          if p then presteps[#presteps + 1] = p end
        end
      end
    end
  end
  self.presteps = presteps
  local parts = {}
  for _, p in ipairs(presteps) do
    parts[#parts + 1] = table.concat({ p.questId, tostring(p.guided), tostring(p.worth),
      string.format("%.0f", (p.minutes or 0) * 10) }, ":")
  end
  local sig = table.concat(parts, "|")
  if sig ~= self.sig then
    self.sig = sig
    ns.Fire(ns.E.PRESTEP_CHANGED)
  end
end

-- Guide-Check: fehlende Quests im ganzen Guide (Abgabe/Erledigen ohne eigene Annahme im Guide)
function QSvc:GuideMissing()
  local d = self.deps
  local out = {}
  if not (d and d.questie:IsAvailable() and d.adapter.GetAllSteps) then return out end
  local steps = d.adapter:GetAllSteps()
  local accepted, seen = {}, {}
  for _, s in ipairs(steps) do
    for _, t in ipairs(s.tasks) do
      if t.kind == "accept" and t.questId then accepted[t.questId] = true end
    end
  end
  local skipped = skippedSet(d)
  local guideIds = d.adapter:GetGuideQuestIds()
  local getQuest = getQuestFn(d)
  for _, s in ipairs(steps) do
    for _, t in ipairs(s.tasks) do
      local id = t.questId
      if (t.kind == "turnin" or t.kind == "complete") and id and not t.optional and not accepted[id]
        and not seen[id] and not skipped[id] and not (d.state.inLog(id) or d.state.completed(id)) then
        seen[id] = true
        local chain = ns.QuestCheck.BuildChain(id, d.state, getQuest)
        local p = self:BuildPrestep({ questId = id, kind = t.kind, forQuest = id, chain = chain }, guideIds)
        if p then out[#out + 1] = p end
      end
    end
  end
  return out
end

function QSvc:Skip(questId)
  local d = self.deps
  local skipped = skippedSet(d)
  local set = { [questId] = true }
  for _, p in ipairs(self.presteps) do
    if p.questId == questId then
      for _, id in ipairs(p.chain) do set[id] = true end
      if p.forQuest then set[p.forQuest] = true end
    end
  end
  local dep = ns.QuestCheck.Dependents(set, d.adapter:GetGuideQuestIds(), getQuestFn(d))
  for id in pairs(dep) do set[id] = true end
  for id in pairs(set) do skipped[id] = true end
  d.adapter:ApplyQuestSkips(set)
  self:Refresh()
end

function QSvc:Guide(questId)
  self.guided[questId] = true
  self:Refresh()
end

function QSvc:GetNavTarget()
  for _, p in ipairs(self.presteps) do
    if p.guided and p.location then
      return {
        wx = p.location.wx, wy = p.location.wy, instance = p.location.instance,
        text = p.starter and p.starter.name, radius = 5,
      }
    end
  end
  return nil
end

-- Eine übersprungene Quest freigeben (Optionsfenster); Guide neu laden setzt skip-Flags zurück
function QSvc:UnskipOne(id)
  local d = self.deps
  local skipped = skippedSet(d)
  if skipped[id] then
    skipped[id] = nil
    d.adapter:ReloadGuide()
  end
end

-- Alle Freigaben zurücknehmen; RestedXP muss den Guide neu laden, um skip-Flags zu verlieren
function QSvc:Unskip()
  local d = self.deps
  local cdb = d.cdb()
  local n = 0
  for _ in pairs(cdb.skippedQuests or {}) do n = n + 1 end
  cdb.skippedQuests = {}
  if n > 0 then d.adapter:ReloadGuide() end
  return n
end
