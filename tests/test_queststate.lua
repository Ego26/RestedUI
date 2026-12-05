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

  ["ohne APIs nichts im Log, nicht abgeschlossen, kein Fehler"] = function()
    clear()
    local QS = load()
    T.eq(QS:IsInLog(1), false)
    T.eq(QS:IsCompleted(1), false)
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


  -- Nutzer-Kommentar: Questname unter der Aufgabe, Klick öffnet sie im Questlog
  ["Im Questlog öffnen: klassisches Questlog, Karte des modernen Clients, nicht im Log"] = function()
    local shown, selected, updated
    _G.GetQuestLogIndexByID = function(id) return id == 7 and 3 or 0 end
    _G.QuestLogFrame = { IsShown = function() return shown end }
    _G.ShowUIPanel = function(f) shown = true end
    _G.QuestLog_SetSelection = function(i) selected = i end
    _G.QuestLog_Update = function() updated = true end
    local QS = load()
    T.eq(QS:OpenInLog(7), true); T.eq(shown, true); T.eq(selected, 3); T.eq(updated, true)
    T.eq(QS:OpenInLog(8), false, "nicht im Log: nichts öffnen")
    _G.QuestLogFrame, _G.ShowUIPanel, _G.QuestLog_SetSelection, _G.QuestLog_Update = nil, nil, nil, nil
    -- moderner Client: Questkarte zur Quest
    local opened
    _G.QuestMapFrame_OpenToQuestDetails = function(id) opened = id end
    T.eq(QS:OpenInLog(7), true); T.eq(opened, 7)
    _G.QuestMapFrame_OpenToQuestDetails = nil
    T.eq(QS:OpenInLog(nil), false)
    clear()
  end,
}
