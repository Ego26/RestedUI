local ADDON, ns = ...

-- Quest-Check (rein): fehlende Quests eines Schritts, Vorquest-Ketten, abhängige
-- Folgequests und die Bewertung „lohnt sich der Umweg?“.
-- state = { inLog(id), completed(id) }, getQuest(id) = { preSingle, preGroup, xp, ... }
local QC = {}
ns.QuestCheck = QC

QC.MAX_TIME_ONLY_SEC = 180
-- Pauschale je Kettenquest (Ziele erledigen, abgeben) – grobe Schätzung, ohne Daten je Quest
QC.PER_QUEST_SEC = 180

-- Zeit für eine Quest nach ihren Zielen: nur abgeben/sprechen ≈ 30 s, je Ziel (Töten, Sammeln …)
-- ~3 min, höchstens 10 min; Ziele unbekannt → Pauschale
function QC.QuestSeconds(q)
  local n = q and q.objectives
  if n == nil then return QC.PER_QUEST_SEC end
  if n <= 0 then return 30 end
  return math.min(600, n * 180)
end

-- Bit `bit` (2er-Potenz) in `mask` gesetzt? Ohne bit-Bibliothek: Forever-Völker liegen über Bit 32
local function hasBit(mask, bit)
  return math.floor(mask / bit) % 2 == 1
end

-- Gilt die Quest für dich? q.races/q.classes = Questies Masken (0/nil = alle); masks = { race, class }.
-- Unbekanntes zählt als „ja“ – lieber eine Karte zu viel als eine fehlende Quest verschweigen.
function QC.ForPlayer(q, masks)
  if not (q and masks) then return true end
  local r, c = tonumber(q.races), tonumber(q.classes)
  if r and r > 0 and masks.race and not hasBit(r, masks.race) then return false end
  if c and c > 0 and masks.class and not hasBit(c, masks.class) then return false end
  return true
end

local function satisfied(state, id)
  return state.completed(id) or state.inLog(id)
end

-- Fehlende Quests bis einschließlich `questId`, tiefste Vorquest zuerst.
-- preQuestGroup: alle nötig; preQuestSingle: eine reicht (sonst die erste). Zyklen geschützt.
function QC.BuildChain(questId, state, getQuest, visited, out)
  visited, out = visited or {}, out or {}
  local function visit(id)
    if visited[id] then return end
    visited[id] = true
    if satisfied(state, id) then return end
    local q = getQuest(id)
    if q then
      for _, p in ipairs(q.preGroup or {}) do visit(p) end
      local single = q.preSingle or {}
      if #single > 0 then
        local any = false
        for _, p in ipairs(single) do if satisfied(state, p) then any = true break end end
        if not any then visit(single[1]) end
      end
    end
    out[#out + 1] = id
  end
  visit(questId)
  return out
end

-- Direkt fehlende Vorquests einer Quest (ohne die Quest selbst)
local function missingPrereqs(q, state)
  local out = {}
  for _, p in ipairs(q.preGroup or {}) do
    if not satisfied(state, p) then out[#out + 1] = p end
  end
  local single = q.preSingle or {}
  if #single > 0 then
    local any = false
    for _, p in ipairs(single) do if satisfied(state, p) then any = true break end end
    if not any then out[#out + 1] = single[1] end
  end
  return out
end

-- Vorquests, die im Questlog stehen, aber noch nicht abgegeben sind: die Quest gibt es erst nach deren Abgabe
-- (CurseForge, Riverglades II: der Guide nimmt „Step One: Rock“ direkt nach den Vorquests an).
-- preQuestSingle: nur, wenn keine Alternative abgegeben ist; dann die erste im Log.
-- pending: Quests, die ein aktiver Schritt gerade abgibt – „abgeben, dann annehmen“ ist die normale
-- Reihenfolge (Spieltest Schlingendorntal, Troll-Hexerei), also nicht warten.
local function waitingOn(q, state, pending)
  local out = {}
  for _, p in ipairs(q.preGroup or {}) do
    if not state.completed(p) and not pending[p] and state.inLog(p) then out[#out + 1] = p end
  end
  local single = q.preSingle or {}
  local any = false
  for _, p in ipairs(single) do if state.completed(p) or pending[p] then any = true break end end
  if not any then
    for _, p in ipairs(single) do
      if state.inLog(p) then out[#out + 1] = p break end
    end
  end
  return out
end

local CHECKED = { turnin = true, complete = true }

-- acceptedElsewhere: Quests, die ein anderer aktiver Schritt annimmt (Menge, optional)
-- turninElsewhere: Quests, die ein anderer aktiver Schritt abgibt (Menge, optional)
function QC.FindMissing(step, state, getQuest, acceptedElsewhere, turninElsewhere)
  local out, seen = {}, {}
  local pending = {}
  for id in pairs(turninElsewhere or {}) do pending[id] = true end
  for _, t in ipairs(step and step.tasks or {}) do
    if t.kind == "turnin" and t.questId and not (t.completed or t.skipped) then pending[t.questId] = true end
  end
  -- „.accept X“ und „.turnin X“ im selben Schritt (61× in den Forever-Guides): nicht fehlend
  local acceptedHere = {}
  for _, t in ipairs(step and step.tasks or {}) do
    if t.kind == "accept" and t.questId then acceptedHere[t.questId] = true end
  end
  acceptedElsewhere = acceptedElsewhere or {}
  for _, t in ipairs(step and step.tasks or {}) do
    local id = t.questId
    if id and not (t.optional or t.completed or t.skipped) and not seen[id] then
      if CHECKED[t.kind] and (acceptedHere[id] or acceptedElsewhere[id]) then
        seen[id] = true
      elseif CHECKED[t.kind] then
        if not satisfied(state, id) then
          local chain = QC.BuildChain(id, state, getQuest)
          for _, c in ipairs(chain) do seen[c] = true end
          -- nichts zu holen, aber Vorquests noch im Log: gibt es erst nach deren Abgabe
          local q = #chain == 1 and getQuest(id)
          local wait = q and waitingOn(q, state, pending) or {}
          if #wait > 0 then
            out[#out + 1] = { questId = id, kind = "wait", forQuest = id, waitFor = wait, chain = {} }
          else
            out[#out + 1] = { questId = id, kind = t.kind, forQuest = id, chain = chain }
          end
        end
      elseif t.kind == "accept" and not satisfied(state, id) then
        local q = getQuest(id)
        local pre = q and missingPrereqs(q, state) or {}
        local wait = (q and #pre == 0) and waitingOn(q, state, pending) or {}
        if #wait > 0 then
          seen[id] = true
          out[#out + 1] = { questId = id, kind = "wait", forQuest = id, waitFor = wait, chain = {}, task = t }
        elseif #pre > 0 then
          local visited, chain = {}, {}
          for _, p in ipairs(pre) do QC.BuildChain(p, state, getQuest, visited, chain) end
          if not seen[pre[1]] then
            for _, c in ipairs(chain) do seen[c] = true end
            out[#out + 1] = { questId = pre[1], kind = "prereq", forQuest = id, chain = chain }
          end
        end
      end
    end
  end
  return out
end

-- Guide-Quests, die transitiv eine der Quests in `ids` (Menge) brauchen und dadurch
-- unerreichbar werden. preQuestGroup: ein blockiertes Mitglied reicht; preQuestSingle:
-- nur wenn keine Alternative erfüllt und alle Alternativen blockiert sind.
-- Bereits erfüllte Quests (state) sind nie abhängig.
function QC.Dependents(ids, guideQuestIds, getQuest, state)
  local memo, out = {}, {}
  local function sat(id) return state and satisfied(state, id) or false end
  local depends
  local function blocked(p, stack)
    if ids[p] then return true end
    if sat(p) then return false end
    return depends(p, stack)
  end
  depends = function(id, stack)
    if memo[id] ~= nil then return memo[id] end
    if stack[id] then return false end
    stack[id] = true
    local q = getQuest(id)
    local result = false
    if q then
      for _, p in ipairs(q.preGroup or {}) do
        if blocked(p, stack) then result = true break end
      end
      local single = q.preSingle or {}
      if not result and #single > 0 then
        local anySat, all = false, true
        for _, p in ipairs(single) do if sat(p) then anySat = true break end end
        if not anySat then
          for _, p in ipairs(single) do
            if not blocked(p, stack) then all = false break end
          end
          result = all
        end
      end
    end
    stack[id] = nil
    memo[id] = result
    return result
  end
  for g in pairs(guideQuestIds) do
    if not ids[g] and not sat(g) and depends(g, {}) then out[g] = true end
  end
  return out
end

-- Zeit gegen Ertrag. chainXP == nil → keine XP-Daten → nur nach Zeit.
function QC.Evaluate(o)
  local travel = (o.detourSec or 0) / 60
  local quests = (o.questSec or (o.questCount or 0) * (o.perQuestSec or QC.PER_QUEST_SEC)) / 60
  local minutes = travel + quests
  local r = { minutes = minutes, travelMin = travel, questMin = quests, questCount = o.questCount or 0,
              rate = o.xpPerMin }
  -- ohne XP-Daten oder ohne XP-Rate (Höchststufe) nur nach Zeit bewerten
  if o.chainXP == nil or not (o.xpPerMin and o.xpPerMin > 0) then
    -- nur der Weg zählt gegen die Grenze (Einstellung „Ohne XP-Daten: max. Umweg“)
    r.timeOnly = true
    r.xp = nil
    r.minutes, r.questMin = travel, 0
    r.worth = (o.detourSec or 0) <= (o.maxTimeOnlySec or QC.MAX_TIME_ONLY_SEC)
    return r
  end
  r.xp = o.chainXP + (o.followXP or 0)
  r.worth = r.xp >= minutes * (o.xpPerMin or 0)
  return r
end
