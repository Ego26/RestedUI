local ADDON, ns = ...

-- Quest-Check (rein): fehlende Quests eines Schritts, Vorquest-Ketten, abhängige
-- Folgequests und die Bewertung „lohnt sich der Umweg?“.
-- state = { inLog(id), completed(id) }, getQuest(id) = { preSingle, preGroup, xp, ... }
local QC = {}
ns.QuestCheck = QC

QC.MAX_TIME_ONLY_SEC = 180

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

local CHECKED = { turnin = true, complete = true }

function QC.FindMissing(step, state, getQuest)
  local out, seen = {}, {}
  for _, t in ipairs(step and step.tasks or {}) do
    local id = t.questId
    if id and not (t.optional or t.completed or t.skipped) and not seen[id] then
      if CHECKED[t.kind] then
        if not satisfied(state, id) then
          local chain = QC.BuildChain(id, state, getQuest)
          for _, c in ipairs(chain) do seen[c] = true end
          out[#out + 1] = { questId = id, kind = t.kind, forQuest = id, chain = chain }
        end
      elseif t.kind == "accept" and not satisfied(state, id) then
        local q = getQuest(id)
        local pre = q and missingPrereqs(q, state) or {}
        if #pre > 0 then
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

-- Guide-Quests, die transitiv eine der Quests in `ids` (Menge) als Vorquest brauchen
function QC.Dependents(ids, guideQuestIds, getQuest)
  local memo, out = {}, {}
  local function depends(id, stack)
    if memo[id] ~= nil then return memo[id] end
    if stack[id] then return false end
    stack[id] = true
    local q = getQuest(id)
    local result = false
    if q then
      for _, list in ipairs({ q.preGroup or {}, q.preSingle or {} }) do
        for _, p in ipairs(list) do
          if ids[p] or depends(p, stack) then result = true break end
        end
        if result then break end
      end
    end
    stack[id] = nil
    memo[id] = result
    return result
  end
  for g in pairs(guideQuestIds) do
    if not ids[g] and depends(g, {}) then out[g] = true end
  end
  return out
end

-- Zeit gegen Ertrag. chainXP == nil → keine XP-Daten → nur nach Zeit.
function QC.Evaluate(o)
  local minutes = (o.detourSec or 0) / 60
  local r = { minutes = minutes }
  if o.chainXP == nil then
    r.timeOnly = true
    r.xp = nil
    r.worth = (o.detourSec or 0) <= (o.maxTimeOnlySec or QC.MAX_TIME_ONLY_SEC)
    return r
  end
  r.xp = o.chainXP + (o.followXP or 0)
  r.worth = r.xp >= minutes * (o.xpPerMin or 0)
  return r
end
