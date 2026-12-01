local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/QuestState.lua", ns)
  return ns.QuestState
end

local function clear()
  _G.C_QuestLog, _G.GetQuestLogIndexByID, _G.IsQuestFlaggedCompleted = nil, nil, nil
  _G.GetNumQuestLogEntries, _G.GetQuestLogTitle = nil, nil
end

return {
  ["im Log über C_QuestLog"] = function()
    _G.C_QuestLog = { GetLogIndexForQuestID = function(id) return id == 1301 and 4 or nil end }
    local QS = load()
    T.eq(QS:IsInLog(1301), true)
    T.eq(QS:IsInLog(1302), false)
    clear()
  end,

  ["Rückfall auf alte API"] = function()
    _G.GetQuestLogIndexByID = function(id) return id == 7 and 2 or 0 end
    local QS = load()
    T.eq(QS:IsInLog(7), true)
    T.eq(QS:IsInLog(8), false)
    clear()
  end,

  ["abgeschlossen"] = function()
    _G.C_QuestLog = { IsQuestFlaggedCompleted = function(id) return id == 1248 end }
    local QS = load()
    T.eq(QS:IsCompleted(1248), true)
    T.eq(QS:IsCompleted(1249), false)
    clear()
  end,

  ["LogQuests ohne Überschriften"] = function()
    _G.GetNumQuestLogEntries = function() return 3 end
    _G.GetQuestLogTitle = function(i)
      if i == 1 then return "Sumpfland", nil, nil, true, nil, nil, nil, nil end
      if i == 2 then return "James Hyal", 30, nil, false, nil, nil, nil, 1301 end
      return "The Missing Diplomat", 31, nil, false, nil, nil, nil, 1248
    end
    local QS = load()
    local list = QS:LogQuests()
    T.eq(#list, 2)
    T.eq(list[1].id, 1301); T.eq(list[1].title, "James Hyal")
    T.eq(list[2].id, 1248)
    clear()
  end,

  ["ohne APIs nichts im Log, nicht abgeschlossen, kein Fehler"] = function()
    clear()
    local QS = load()
    T.eq(QS:IsInLog(1), false)
    T.eq(QS:IsCompleted(1), false)
    T.eq(#QS:LogQuests(), 0)
  end,

  ["Snapshot für reine Logik"] = function()
    _G.C_QuestLog = {
      GetLogIndexForQuestID = function(id) return id == 5 and 1 or nil end,
      IsQuestFlaggedCompleted = function(id) return id == 6 end,
    }
    local s = load():Snapshot()
    T.eq(s.inLog(5), true)
    T.eq(s.completed(6), true)
    T.eq(s.completed(5), false)
    clear()
  end,

  ["Abbrechen nur, wenn die Quest im Log ist"] = function()
    local calls = 0
    _G.C_QuestLog = {
      GetLogIndexForQuestID = function(id) return id == 5 and 1 or nil end,
      SetSelectedQuest = function() calls = calls + 1 end,
      SetAbandonQuest = function() end, AbandonQuest = function() end,
    }
    local QS = load()
    T.eq(QS:Abandon(6), false)
    T.eq(calls, 0)
    T.eq(QS:Abandon(5), true)
    T.eq(calls, 1)
    clear()
  end,
}
