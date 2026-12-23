local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/QuestState.lua", ns)
  return ns.QuestState
end

local function clear()
  _G.C_QuestLog, _G.GetQuestLogIndexByID, _G.IsQuestFlaggedCompleted = nil, nil, nil
  _G.GetNumQuestLogEntries, _G.GetQuestLogTitle, _G.GetQuestLogLeaderBoard = nil, nil, nil
  _G.GetQuestLogSelection, _G.SelectQuestLogEntry, _G.SetAbandonQuest, _G.AbandonQuest = nil, nil, nil, nil
  _G.InCombatLockdown = nil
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

  -- Quest im Log und alle Ziele erfüllt (Wartekarte: „fertig – jetzt abgeben“)
  ["fertig zum Abgeben über C_QuestLog.IsComplete"] = function()
    _G.C_QuestLog = {
      GetLogIndexForQuestID = function(id) return (id == 5 or id == 6) and 1 or nil end,
      IsComplete = function(id) return id == 5 end,
    }
    local QS = load()
    T.eq(QS:IsReady(5), true)
    T.eq(QS:IsReady(6), false)
    T.eq(QS:IsReady(7), false, "nicht im Log")
    clear()
  end,

  ["fertig zum Abgeben über GetQuestLogTitle (isComplete = 1)"] = function()
    _G.GetQuestLogIndexByID = function(id) return ({ [7] = 3, [8] = 4 })[id] or 0 end
    _G.GetQuestLogTitle = function(i) return "Q", 10, nil, false, false, (i == 3) and 1 or nil end
    local QS = load()
    T.eq(QS:IsReady(7), true)
    T.eq(QS:IsReady(8), false)
    T.eq(QS:IsReady(9), false)
    clear()
  end,

  ["fertig zum Abgeben: fehlgeschlagen (−1) zählt nicht"] = function()
    _G.GetQuestLogIndexByID = function(id) return id == 7 and 3 or 0 end
    _G.GetQuestLogTitle = function() return "Q", 10, nil, false, false, -1 end
    T.eq(load():IsReady(7), false)
    clear()
  end,

  -- Spieltest Tanaris Schritt 33 „Ziel 1452“: RestedXPs .complete meint ein Ziel der Quest, nicht die ganze Quest
  ["Einzelnes Ziel erfüllt: über die Ziel-Liste im Questlog, auch mit Mindestzahl"] = function()
    _G.GetQuestLogIndexByID = function(id) return id == 1452 and 4 or 0 end
    _G.GetQuestLogTitle = function() return "Q", 45, nil, false, false, nil end
    local board = { { "Kopf: 1/1", "monster", true }, { "Haut: 3/8", "item", false } }
    _G.GetQuestLogLeaderBoard = function(n, i)
      if i ~= 4 or not board[n] then return nil end
      return board[n][1], board[n][2], board[n][3]
    end
    local QS = load()
    T.eq(QS:IsObjectiveDone(1452, 1), true)
    T.eq(QS:IsObjectiveDone(1452, 2), false)
    T.eq(QS:IsObjectiveDone(1452, 2, 3), true, "RestedXP verlangt nur 3")
    T.eq(QS:IsObjectiveDone(1452, 3), false, "gibt es nicht")
    T.eq(QS:IsObjectiveDone(99, 1), false, "nicht im Log")
    clear()
  end,

  -- Aufräumen am Guide-Ende: Name im Log und Aufgeben (Auswahl im Questlog bleibt)
  ["Titel aus dem Log und Quest aufgeben"] = function()
    _G.GetQuestLogIndexByID = function(id) return id == 7 and 3 or 0 end
    _G.GetQuestLogTitle = function(i) return i == 3 and "Versand & Logistik" or "Andere", 45 end
    local sel, abandoned = 5, {}
    _G.GetQuestLogSelection = function() return sel end
    _G.SelectQuestLogEntry = function(i) sel = i end
    _G.SetAbandonQuest = function() abandoned[#abandoned + 1] = "set:" .. sel end
    _G.AbandonQuest = function() abandoned[#abandoned + 1] = "go" end
    local QS = load()
    T.eq(QS:Title(7), "Versand & Logistik")
    T.eq(QS:Title(8), nil, "nicht im Log")
    T.eq(QS:Abandon(7), true)
    T.eq(table.concat(abandoned, ","), "set:3,go")
    T.eq(sel, 5, "Auswahl wie vorher")
    T.eq(QS:Abandon(8), false, "nicht im Log")
    _G.InCombatLockdown = function() return true end
    T.eq(QS:Abandon(7), false, "nicht im Kampf")
    clear()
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
    T.eq(s.ready(5), false)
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
