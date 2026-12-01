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

-- Quests im Log (ohne Zonen-Überschriften)
function QS:LogQuests()
  local out = {}
  local C = _G.C_QuestLog
  if C and C.GetNumQuestLogEntries and C.GetInfo then
    for i = 1, C.GetNumQuestLogEntries() do
      local info = C.GetInfo(i)
      if info and not info.isHeader and info.questID then
        out[#out + 1] = { id = info.questID, title = info.title }
      end
    end
  elseif _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
    for i = 1, _G.GetNumQuestLogEntries() do
      local title, _, _, isHeader, _, _, _, id = _G.GetQuestLogTitle(i)
      if not isHeader and id then out[#out + 1] = { id = id, title = title } end
    end
  end
  return out
end

-- Abbrechen – nur auf ausdrücklichen Klick des Spielers aufrufen
function QS:Abandon(id)
  if not self:IsInLog(id) then return false end -- veraltete Zeile, schon abgebrochen
  local C = _G.C_QuestLog
  if C and C.SetSelectedQuest and C.SetAbandonQuest and C.AbandonQuest then
    C.SetSelectedQuest(id)
    C.SetAbandonQuest()
    C.AbandonQuest()
    return true
  end
  local i = logIndex(id)
  if i and i > 0 and _G.SelectQuestLogEntry and _G.SetAbandonQuest and _G.AbandonQuest then
    _G.SelectQuestLogEntry(i)
    _G.SetAbandonQuest()
    _G.AbandonQuest()
    return true
  end
  return false
end

-- Für reine Logik: Funktionen statt API
function QS:Snapshot()
  return {
    inLog = function(id) return QS:IsInLog(id) end,
    completed = function(id) return QS:IsCompleted(id) end,
  }
end
