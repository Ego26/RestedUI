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

-- Im Log und alle Ziele erfüllt, also abgabebereit (fehlgeschlagen = −1 zählt nicht)
function QS:IsReady(id)
  local i = id and logIndex(id)
  if not (i and i > 0) then return false end
  local C = _G.C_QuestLog
  if C and C.IsComplete then return C.IsComplete(id) and true or false end
  if _G.GetQuestLogTitle then return select(6, _G.GetQuestLogTitle(i)) == 1 end
  return false
end

-- Ein Ziel der Quest erfüllt (RestedXPs .complete id,obj,objMax meint ein Ziel, Spieltest Tanaris Quest 1452):
-- abgabebereit, laut Ziel-Liste im Log erledigt, oder mindestens objMax erreicht
function QS:IsObjectiveDone(id, obj, objMax)
  if self:IsReady(id) then return true end
  local i = id and logIndex(id)
  obj = tonumber(obj)
  if not (i and i > 0 and obj and _G.GetQuestLogLeaderBoard) then return false end
  local text, _, finished = _G.GetQuestLogLeaderBoard(obj, i)
  if finished then return true end
  local have = type(text) == "string" and tonumber(text:match("(%d+)%s*/%s*%d+"))
  objMax = tonumber(objMax)
  return (have and objMax and have >= objMax) and true or false
end

-- Name der Quest, wie er im Log steht (nil = nicht im Log)
function QS:Title(id)
  local i = id and logIndex(id)
  if not (i and i > 0 and _G.GetQuestLogTitle) then return nil end
  return (_G.GetQuestLogTitle(i))
end

-- Quest aufgeben (Aufräumen am Guide-Ende, nach Rückfrage). Nicht im Kampf; die Auswahl im Questlog bleibt.
function QS:Abandon(id)
  local i = id and logIndex(id)
  if not (i and i > 0) or (_G.InCombatLockdown and _G.InCombatLockdown()) then return false end
  if not (_G.SelectQuestLogEntry and _G.SetAbandonQuest and _G.AbandonQuest) then return false end
  local sel = _G.GetQuestLogSelection and _G.GetQuestLogSelection()
  _G.SelectQuestLogEntry(i)
  _G.SetAbandonQuest()
  _G.AbandonQuest()
  if sel and sel ~= i then _G.SelectQuestLogEntry(sel) end
  return true
end

-- Quest im Questlog öffnen (Nutzer-Kommentar: Questname unter der Aufgabe anklickbar). Klassisches Questlog:
-- öffnen und die Quest auswählen; moderner Client ohne Questlog-Fenster: Questkarte zur Quest. Nicht im Log: false.
function QS:OpenInLog(id)
  id = tonumber(id)
  if not id then return false end
  id = math.abs(id)
  local ok, i = pcall(logIndex, id)
  if not (ok and i and i > 0) then return false end
  local frame = _G.QuestLogFrame
  if frame then
    if not frame:IsShown() and _G.ShowUIPanel then _G.ShowUIPanel(frame) end
    if _G.QuestLog_SetSelection then _G.QuestLog_SetSelection(i) end
    if _G.QuestLog_Update then _G.QuestLog_Update() end
    return true
  end
  if _G.QuestMapFrame_OpenToQuestDetails then
    _G.QuestMapFrame_OpenToQuestDetails(id)
    return true
  end
  if _G.ToggleQuestLog then _G.ToggleQuestLog(); return true end
  return false
end

-- Für reine Logik: Funktionen statt API
function QS:Snapshot()
  return {
    inLog = function(id) return QS:IsInLog(id) end,
    completed = function(id) return QS:IsCompleted(id) end,
    ready = function(id) return QS:IsReady(id) end,
  }
end
