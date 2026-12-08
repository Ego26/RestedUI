local ADDON, ns = ...

-- Quest-Check-Dienst: fehlende Quests des aktiven Schritts → Vorschritte mit Ort,
-- Bewertung und Navigation; dauerhaftes Überspringen ganzer Ketten.
-- deps: adapter, questie, state, playerPos, worldOf, travelSec, xpPerMin, cdb, settings
local QSvc = { presteps = {}, guided = {}, deferred = {} }
ns.QuestService = QSvc

function QSvc:SetDeps(deps)
  self.deps = deps
  self.presteps, self.guided, self.guideKey, self.sig, self.skipCache = {}, {}, nil, nil, nil
  self.deferred = {}
end

-- Questdaten mit Zwischenspeicher je Durchlauf (QuestieDB liefert bei jedem Abruf Kopien)
function QSvc:BeginPass()
  local d = self.deps
  self.upcoming = nil -- Quests der nächsten Guides, einmal je Durchgang
  local full, pre = {}, {}
  self.getQuest = function(id)
    if full[id] == nil then full[id] = d.questie:GetQuest(id) or false end
    return full[id] or nil
  end
  -- leichte Abfrage nur der Vorquests/XP (für Ketten und Abhängige)
  self.getPre = function(id)
    if pre[id] == nil then
      if d.questie.GetPrereqs then pre[id] = d.questie:GetPrereqs(id) or false
      else pre[id] = self.getQuest(id) or false end
    end
    return pre[id] or nil
  end
end

local function skippedSet(d)
  local cdb = d.cdb()
  cdb.skippedQuests = cdb.skippedQuests or {}
  return cdb.skippedQuests
end

-- Übersprungene Quests + Abhängige im geladenen Guide (gecacht je Guide und Skip-Menge)
function QSvc:SkipSet()
  local d = self.deps
  local skipped = skippedSet(d)
  local ids = {}
  for id in pairs(skipped) do ids[#ids + 1] = id end
  table.sort(ids)
  local key = tostring(d.adapter:GetGuideKey()) .. "|" .. table.concat(ids, ",")
  if self.skipCache and self.skipCache.key == key then return self.skipCache.set end
  local set = {}
  for id in pairs(skipped) do set[id] = true end
  if next(skipped) then
    local dep = ns.QuestCheck.Dependents(skipped, d.adapter:GetGuideQuestIds(), self.getPre, d.state)
    for id in pairs(dep) do set[id] = true end
  end
  self.skipCache = { key = key, set = set }
  return set
end

-- RestedXP setzt skip-Flags beim Schrittwechsel zurück (GuideWindow.lua:657/833) → jedes Mal anwenden
function QSvc:ApplySkips()
  local set = self:SkipSet()
  if next(set) then self.deps.adapter:ApplyQuestSkips(set) end
end

local function sumXP(ids, getPre)
  local total, any = 0, false
  for id in pairs(ids) do
    local q = getPre(id)
    if q and q.xp then total, any = total + q.xp, true end
  end
  return any and total or nil
end

local function countKeys(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

-- Ort je Questgeber (Weltkoordinaten aus den Guides direkt, sonst Zonenkoordinaten umrechnen);
-- mehrere mit Ort → der nächstgelegene auf dem Kontinent des Spielers → starter, location
local function nearestStarter(starters, me, worldOf)
  local starter, location, bestD
  for _, s in ipairs(starters or {}) do
    local loc = s.world
    if not loc and s.uiMap and s.x and s.y then loc = worldOf(s.uiMap, s.x, s.y) end
    if loc then
      local dist = (me and me.wx and loc.instance == me.instance)
        and ns.Geo.Distance(me.wx, me.wy, loc.wx, loc.wy) or math.huge
      -- gleich weit (z. B. derselbe Ort doppelt): Questgeber mit Namen bevorzugen
      if not location or dist < bestD or (dist == bestD and s.name and not starter.name) then
        starter, location, bestD = s, loc, dist
      end
    end
  end
  return starter or (starters or {})[1], location
end

-- Folgequests der Kette: im Guide (follow) und in den nächsten Guides (#next, later – XP zählen mit, eigene
-- Anzahl, Spieltest)
function QSvc:FollowQuests(chainSet, guideIds)
  local d = self.deps
  local follow = ns.QuestCheck.Dependents(chainSet, guideIds, self.getPre, d.state)
  if self.upcoming == nil then
    local ok, ids = pcall(function()
      return d.adapter.GetUpcomingGuideQuestIds and d.adapter:GetUpcomingGuideQuestIds(3) or {}
    end)
    self.upcoming = ok and ids or {}
  end
  local later = {}
  if next(self.upcoming) then
    local all = {}
    for id in pairs(guideIds) do all[id] = true end
    for id in pairs(self.upcoming) do all[id] = true end
    for id in pairs(ns.QuestCheck.Dependents(chainSet, all, self.getPre, d.state)) do
      if not follow[id] then later[id] = true end
    end
  end
  return follow, later
end

-- Lohnt der Umweg? Umweg über den Questgeber zum Pfeilziel, Zeit für die Kettenquests, XP der Kette und der
-- Folgequests → Felder worth, minutes, xp … in p
function QSvc:RateDetour(p, m, player, chainSet, follow, later)
  local d = self.deps
  local target = d.adapter:GetArrowTarget()
  local detour
  if target and target.instance == p.location.instance then
    detour = d.travelSec(player, p.location) + d.travelSec(p.location, target) - d.travelSec(player, target)
  else
    detour = d.travelSec(player, p.location)
  end
  -- Zeit für die Kettenquests nach ihren Zielen (Überbringen ≈ 30 s, je Ziel ~3 min)
  local questSec = 0
  for _, id in ipairs(m.chain) do questSec = questSec + ns.QuestCheck.QuestSeconds(self.getQuest(id)) end
  local r = ns.QuestCheck.Evaluate({
    detourSec = math.max(0, detour), chainXP = sumXP(chainSet, self.getPre),
    followXP = (sumXP(follow, self.getPre) or 0) + (sumXP(later, self.getPre) or 0),
    questCount = #m.chain, questSec = questSec,
    xpPerMin = d.xpPerMin(), maxTimeOnlySec = d.settings().maxTimeOnlySec,
  })
  p.worth, p.minutes, p.xp, p.timeOnly = r.worth, r.minutes, r.xp, r.timeOnly
  p.travelMin, p.questMin, p.questCount, p.rate = r.travelMin, r.questMin, r.questCount, r.rate
end

-- Noch nicht verfügbar: Vorquests im Log erst abgeben (je Abnehmer mit Ort, fertig oder nicht), danach
-- beim Questgeber annehmen. Kein Umweg-Urteil (zu holen gibt es noch nichts); Ziel zum Hinführen =
-- Abnehmer der ersten fertigen Vorquest auf dem eigenen Kontinent, nur auf Wunsch.
function QSvc:BuildWait(m, p, player)
  local d = self.deps
  p.task, p.waitFor = m.task, {}
  for _, id in ipairs(m.waitFor) do
    local q = self.getQuest(id)
    local finisher, location = nearestStarter(q and q.finishers, player, d.worldOf)
    local w = { id = id, name = q and q.name or tostring(id), finisher = finisher, location = location,
                ready = (d.state.ready and d.state.ready(id)) and true or false }
    p.waitFor[#p.waitFor + 1] = w
    local reachable = location and player and location.instance == player.instance
    if w.ready and reachable and not p.goal then p.goal = w end
  end
  p.guided = p.goal ~= nil and self.guided[p.questId] == true
  return p
end

function QSvc:BuildPrestep(m, guideIds)
  local d = self.deps
  local getQuest = self.getQuest
  local quest = getQuest(m.chain[1] or m.questId)
  if not quest then return nil end
  local p = { questId = m.questId, forQuest = m.forQuest, kind = m.kind, chain = m.chain, quest = quest }
  -- ohne Questie: Karte zeigt dezent, was Questie genauer machen würde
  p.noQuestie = (d.questie.HasQuestie ~= nil) and not d.questie:HasQuestie() or false
  local missing = getQuest(m.questId)
  p.missingName = missing and missing.name or quest.name
  -- optionale Hinweis-Quest (Wowhead 1301): die Folgequest gibt es auch ohne sie
  if missing and missing.breadcrumbFor then
    p.breadcrumb = missing.breadcrumbFor
    local target = getQuest(missing.breadcrumbFor)
    p.breadcrumbName = target and target.name or nil
  end
  p.chainNames = {}
  for i, id in ipairs(m.chain) do
    local q = getQuest(id)
    p.chainNames[i] = q and q.name or tostring(id)
  end
  local player = d.playerPos()
  p.starter, p.location = nearestStarter(quest.starters, player, d.worldOf)
  if m.kind == "wait" then return self:BuildWait(m, p, player) end

  local chainSet = {}
  for _, id in ipairs(m.chain) do chainSet[id] = true end
  local follow, later = self:FollowQuests(chainSet, guideIds)
  p.followCount, p.followLater = countKeys(follow), countKeys(later)

  if p.location and player and player.instance ~= p.location.instance then
    -- Weltkoordinaten verschiedener Kontinente sind nicht vergleichbar → nicht bewerten
    p.otherContinent = true
  elseif p.location and player then
    self:RateDetour(p, m, player, chainSet, follow, later)
  end
  -- einmal automatisch gelenkt bleibt gelenkt (sonst springt der Pfeil hin und her);
  -- false = Spieler hat „Nicht mehr hinführen“ gewählt
  if p.worth and not p.breadcrumb and p.location and not p.otherContinent and self.guided[p.questId] == nil then
    self.guided[p.questId] = true
  end
  p.guided = (p.location ~= nil) and not p.otherContinent and self.guided[p.questId] and true or false
  return p
end

function QSvc:Refresh()
  local d = self.deps
  if not d then return end
  self:BeginPass()
  local presteps = {}
  if d.settings().enabled and d.questie:IsAvailable() then
    local key = d.adapter:GetGuideKey()
    if key ~= self.guideKey then self.guideKey, self.guided, self.deferred = key, {}, {} end
    self:ApplySkips()
    local skipped = skippedSet(d)
    local guideIds = d.adapter:GetGuideQuestIds()
    local steps = d.adapter:GetActiveSteps()
    local acceptedActive, turninActive = {}, {}
    for _, step in ipairs(steps) do
      for _, t in ipairs(step.tasks or {}) do
        if t.kind == "accept" and t.questId then acceptedActive[t.questId] = true end
        if t.kind == "turnin" and t.questId and not (t.completed or t.skipped) then turninActive[t.questId] = true end
      end
    end
    local impossible = {}
    local masks
    if d.playerMasks then
      local okM, m = pcall(d.playerMasks)
      masks = okM and m or nil
    end
    for _, step in ipairs(steps) do
      for _, m in ipairs(ns.QuestCheck.FindMissing(step, d.state, self.getPre, acceptedActive, turninActive)) do
        local isSkipped = skipped[m.forQuest] or skipped[m.questId]
        for _, id in ipairs(m.chain) do if skipped[id] then isSkipped = true end end
        -- Hinweis-Quest, deren Folgequest man schon hat oder erledigt hat: nicht mehr zu bekommen →
        -- keine Karte, Abgabe still überspringen (nur für diese Sitzung, nicht dauerhaft gemerkt)
        local q = self.getQuest(m.questId)
        -- Weder Questie noch deine Guides kennen einen Weg zu der Quest (z. B. Quest der anderen
        -- Fraktion in einem gemeinsamen Schritt): keine Karte. Unsicher → nichts überspringen.
        if not q then isSkipped = true end
        -- Questie weiß sicher: nicht für dein Volk/deine Klasse → keine Karte, still überspringen
        if q and not isSkipped and not ns.QuestCheck.ForPlayer(q, masks) then
          impossible[m.questId], isSkipped = true, true
        end
        local target = q and q.breadcrumbFor
        if not isSkipped and target and (d.state.inLog(target) or d.state.completed(target)) then
          impossible[m.questId], isSkipped = true, true
        end
        -- „Später annehmen“ gewählt: bis die Quest verfügbar ist keine Wartekarte mehr
        if m.kind == "wait" and self.deferred[m.questId] then isSkipped = true end
        if not isSkipped then
          local p = self:BuildPrestep(m, guideIds)
          if p then presteps[#presteps + 1] = p end
        end
      end
    end
    if next(impossible) then d.adapter:ApplyQuestSkips(impossible) end
  end
  -- Zusatzkarte vor allen echten (nur in der Entwickler-Fassung, RestedUI/Dev)
  local extra = self.ExtraPrestep and self:ExtraPrestep()
  if extra then table.insert(presteps, 1, extra) end
  self.presteps = presteps
  local parts = {}
  for _, p in ipairs(presteps) do
    local ready = {}
    for i, w in ipairs(p.waitFor or {}) do ready[i] = w.ready and "1" or "0" end
    parts[#parts + 1] = table.concat({ p.questId, tostring(p.kind), tostring(p.guided), tostring(p.worth),
      string.format("%.0f", (p.minutes or 0) * 10), table.concat(ready) }, ":")
  end
  local sig = table.concat(parts, "|")
  if sig ~= self.sig then
    self.sig = sig
    ns.Fire(ns.E.PRESTEP_CHANGED)
  end
end

function QSvc:Skip(questId)
  local d = self.deps
  self:BeginPass()
  local skipped = skippedSet(d)
  local set = { [questId] = true }
  for _, p in ipairs(self.presteps) do
    if p.questId == questId then
      for _, id in ipairs(p.chain) do set[id] = true end
      if p.forQuest then set[p.forQuest] = true end
    end
  end
  local dep = ns.QuestCheck.Dependents(set, d.adapter:GetGuideQuestIds(), self.getPre, d.state)
  for id in pairs(dep) do set[id] = true end
  for id in pairs(set) do skipped[id] = true end
  self.skipCache = nil
  d.adapter:ApplyQuestSkips(set)
  self:Refresh()
end

-- „Später annehmen“ (Wartekarte): Karte ausblenden, bis die Quest verfügbar ist; eine Annahme im aktiven
-- Schritt wie RestedXPs Häkchen überspringen, damit der Guide weitergeht. Braucht ein späterer Schritt die
-- Quest, zeigt die gewohnte Karte dann, wo man sie bekommt.
function QSvc:Defer(questId)
  self.deferred[questId] = true
  for _, p in ipairs(self.presteps) do
    if p.questId == questId and p.task and p.task.kind == "accept" then
      self.deps.adapter:SetTaskSkipped(p.task, true)
    end
  end
  self:Refresh()
end

function QSvc:Guide(questId)
  self.guided[questId] = true
  self:Refresh()
end

-- „Nicht mehr hinführen“: Pfeil wieder auf RestedXPs Ziel; auch automatisch nicht erneut
function QSvc:Unguide(questId)
  self.guided[questId] = false
  self:Refresh()
end

-- Questgeber-Name wie im Spiel (Forever weicht von Questie ab), nur bei NPCs
local function starterText(s)
  if not s then return nil end
  local CC = ns.CreatureCache
  if s.kind == "npc" and s.id and CC then return CC.NameOr(s.id, s.name) end
  return s.name
end

function QSvc:GetNavTarget()
  for _, p in ipairs(self.presteps) do
    -- Wartekarte: zum Abnehmer der fertigen Vorquest, sonst zum Questgeber
    local loc, who = p.location, p.starter
    if p.kind == "wait" then loc, who = p.goal and p.goal.location, p.goal and p.goal.finisher end
    if p.guided and loc then
      return { wx = loc.wx, wy = loc.wy, instance = loc.instance, text = starterText(who), radius = 5 }
    end
  end
  return nil
end

-- skip-Flags an RestedXPs Elementen zurücknehmen (ein Neuladen des Guides tut das nicht,
-- ProcessGuideTable nutzt dieselben Element-Tabellen weiter)
function QSvc:ReleaseFlags(set)
  local a = self.deps.adapter
  if next(set) and a.ClearQuestSkips then a:ClearQuestSkips(set) end
end

-- Eine übersprungene Quest freigeben (Optionsfenster): nur was danach nicht mehr
-- übersprungen ist (die Quest und ihre nur dadurch blockierten Folgequests)
function QSvc:UnskipOne(id)
  local d = self.deps
  local skipped = skippedSet(d)
  if not skipped[id] then return end
  self:BeginPass()
  local before = self:SkipSet()
  skipped[id] = nil
  self.skipCache = nil
  local after = self:SkipSet()
  local release = {}
  for q in pairs(before) do if not after[q] then release[q] = true end end
  self:ReleaseFlags(release)
  self:Refresh()
end

-- Bewusster Sprung zu einem Schritt ist stärker als ein früheres „Überspringen“: alle selbst
-- übersprungenen Quests freigeben, die Quests dieses Schritts (direkt oder als Folge) blockieren.
-- Sonst setzt RestedXP den Schritt als erledigt und springt sofort weiter (Spieltest).
function QSvc:ReleaseForStep(index)
  local d = self.deps
  if not (d and d.adapter.GetStepAt) then return false end
  local step = d.adapter:GetStepAt(index)
  if not step then return false end
  self:BeginPass()
  local set = self:SkipSet()
  local stepQuests = {}
  for _, t in ipairs(step.tasks or {}) do
    if t.questId and set[t.questId] then stepQuests[t.questId] = true end
  end
  if not next(stepQuests) then return false end
  local guideIds = d.adapter:GetGuideQuestIds()
  local roots = {}
  for id in pairs(skippedSet(d)) do
    local blocks = stepQuests[id]
    if not blocks then
      local dep = ns.QuestCheck.Dependents({ [id] = true }, guideIds, self.getPre, d.state)
      for q in pairs(stepQuests) do if dep[q] then blocks = true break end end
    end
    if blocks then roots[#roots + 1] = id end
  end
  for _, id in ipairs(roots) do self:UnskipOne(id) end
  return #roots > 0
end

-- Alle Freigaben zurücknehmen
function QSvc:Unskip()
  local d = self.deps
  self:BeginPass()
  local set = self:SkipSet()
  local n = 0
  for _ in pairs(skippedSet(d)) do n = n + 1 end
  d.cdb().skippedQuests = {}
  self.skipCache = nil
  self:ReleaseFlags(set)
  self:Refresh()
  return n
end
