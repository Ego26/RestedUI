local ADDON, ns = ...

-- Questlog und abgeschlossene Quests über die Client-API (moderne und alte Variante).
local QS = {}
ns.QuestState = QS

local function logIndex(id)
  local C = _G.C_QuestLog
  if C and C.GetLogIndexForQuestID then return C.GetLogIndexForQuestID(id) end
  if _G.GetQuestLogIndexByID then return _G.GetQuestLogIndexByID(id) end
  return nil
end

function QS:IsInLog(id)
  local i = id and logIndex(id)
  return (i ~= nil and i > 0) and true or false
end

function QS:IsCompleted(id)
  if not id then return false end
  local C = _G.C_QuestLog
  if C and C.IsQuestFlaggedCompleted then return C.IsQuestFlaggedCompleted(id) and true or false end
  if _G.IsQuestFlaggedCompleted then return _G.IsQuestFlaggedCompleted(id) and true or false end
  return false
end

-- Für reine Logik: Funktionen statt API
function QS:Snapshot()
  return {
    inLog = function(id) return QS:IsInLog(id) end,
    completed = function(id) return QS:IsCompleted(id) end,
  }
end
