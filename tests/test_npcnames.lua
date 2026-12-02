-- Spieltest: deutscher Guide (Gemini-Übersetzung) schreibt „Klobige Berglöwe“ / „Hulking Mountain Lions“,
-- das Spiel „Titanischer Berglöwe“. RestedUI lernt den Spielnamen und setzt ihn in die farbigen
-- NPC-Namen ein. Englisches Spiel: Name gleich → nichts ändern (auch keine Mehrzahl → Einzahl).
local ENEMY, FRIENDLY = "FFFF5722", "FF00FF25"

local function load()
  local ns = {}
  ns.NpcNameVariants = { ["Klobige Berglöwe"] = "Hulking Mountain Lion",
                         ["Hulking Mountain Lions"] = "Hulking Mountain Lion",
                         ["Mountain Lions"] = "Mountain Lion" }
  T.loadAddonFile("RestedUI/Quest/NpcNames.lua", ns)
  return ns.NpcNames
end

return {
  -- Im Spiel: aus den Töten-Zielen der aktiven Schritte und aus gesehenen NPCs lernen; meldet Änderungen
  ["Refresh: lernt aus aktiven Schritten und gesehenen NPCs, meldet Neues"] = function()
    local ns = {}
    ns.NpcNameVariants = {}
    ns.Adapter = { GetActiveSteps = function() return { { tasks = {
      { kind = "complete", questId = 564 }, { kind = "turnin", questId = 9 } } } } end }
    ns.QuestieData = {
      IsAvailable = function() return true end,
      GetKillNpcIds = function(_, id) return id == 564 and { 1197 } or {} end,
      GetNpcName = function(_, id) return ({ [1197] = "Hulking Mountain Lion", [2352] = "Innkeeper Anderson" })[id] end,
    }
    ns.gdb = { npcs = { ["Gastwirt Anderson"] = { id = 2352 } } }
    _G.C_QuestLog = { GetQuestObjectives = function(id)
      return id == 564 and { { type = "monster", text = "Titanischer Berglöwe getötet: 2/10" } } or {} end }
    _G.QUEST_MONSTERS_KILLED = "%s getötet: %d/%d"
    T.loadAddonFile("RestedUI/Quest/NpcNames.lua", ns)
    local N = ns.NpcNames
    T.eq(N.Refresh(), true, "Neues gelernt")
    T.eq(N.Known("Hulking Mountain Lion"), "Titanischer Berglöwe")
    T.eq(N.Known("Innkeeper Anderson"), "Gastwirt Anderson")
    T.eq(N.Refresh(), false, "nichts Neues")
    _G.C_QuestLog, _G.QUEST_MONSTERS_KILLED = nil, nil
  end,

  -- Gelerntes überdauert /reload (Questziel ist nach der Abgabe weg); getrennt je Spielsprache
  ["UseStore: gelernte Namen im gespeicherten Speicher, je Spielsprache"] = function()
    local N = load()
    local saved = { deDE = { ["Mountain Lion"] = "Berglöwe" } }
    N.UseStore(saved, "deDE")
    T.eq(N.Known("Mountain Lion"), "Berglöwe", "aus dem Speicher")
    N.Learn("Hulking Mountain Lion", "Titanischer Berglöwe")
    T.eq(saved.deDE["Hulking Mountain Lion"], "Titanischer Berglöwe", "gespeichert")
    N.UseStore(saved, "enUS")
    T.eq(N.Known("Mountain Lion"), nil, "englisches Spiel: deutsche Namen nicht verwenden")
    T.eq(type(saved.enUS), "table")
  end,

  ["ObjectiveName: Name aus dem Questziel des Spiels"] = function()
    local N = load()
    T.eq(N.ObjectiveName("Titanischer Berglöwe getötet: 2/10", "%s getötet: %d/%d"), "Titanischer Berglöwe")
    T.eq(N.ObjectiveName("Hulking Mountain Lion slain: 2/10", "%s slain: %d/%d"), "Hulking Mountain Lion")
    T.eq(N.ObjectiveName("Löwenfleisch: 2/8", "%s getötet: %d/%d"), nil, "kein Töten-Ziel")
    -- Spieltest: deutscher Client nutzt nummerierte Platzhalter („invalid capture index“)
    T.eq(N.ObjectiveName("Titanischer Berglöwe getötet: 2/10", "%1$s getötet: %2$d/%3$d"), "Titanischer Berglöwe")
  end,

  ["LearnQuest: Töten-Ziele des Spiels in Reihenfolge den Questie-NPCs zuordnen"] = function()
    local N = load()
    N.LearnQuest(564, {
      objectives = function() return {
        { type = "monster", text = "Berglöwe getötet: 7/8" },
        { type = "item", text = "Löwenfleisch: 2/8" },
        { type = "monster", text = "Titanischer Berglöwe getötet: 2/10" } } end,
      killIds = function() return { 1, 2 } end,
      enName = function(id) return ({ "Mountain Lion", "Hulking Mountain Lion" })[id] end,
      format = "%s getötet: %d/%d",
    })
    T.eq(N.Known("Hulking Mountain Lion"), "Titanischer Berglöwe")
    T.eq(N.Known("Mountain Lion"), "Berglöwe")
  end,

  ["LearnBook: gesehene NPCs (Spielname → Nummer → englischer Name)"] = function()
    local N = load()
    N.LearnBook({ ["Gastwirt Anderson"] = { id = 2352 }, ["Innkeeper Anderson"] = { id = 2352 } },
      function(id) return id == 2352 and "Innkeeper Anderson" or nil end)
    T.eq(N.Known("Innkeeper Anderson"), "Gastwirt Anderson")
  end,

  ["Fix: farbige NPC-Namen durch den Spielnamen ersetzen"] = function()
    local N = load()
    N.Learn("Hulking Mountain Lion", "Titanischer Berglöwe")
    N.Learn("Mountain Lion", "Berglöwe")
    local colors = { ENEMY, FRIENDLY }
    T.eq(N.Fix("tötet jeden |c" .. ENEMY .. "Klobige Berglöwe|r, den ihr seht", colors),
      "tötet jeden |c" .. ENEMY .. "Titanischer Berglöwe|r, den ihr seht")
    T.eq(N.Fix("Tötet |c" .. ENEMY .. "Mountain Lions|r und |c" .. ENEMY .. "Hulking Mountain Lions|r", colors),
      "Tötet |c" .. ENEMY .. "Berglöwe|r und |c" .. ENEMY .. "Titanischer Berglöwe|r")
    T.eq(N.Fix("|cRXP_ENEMY_Klobige Berglöwe|r", colors), "|cRXP_ENEMY_Titanischer Berglöwe|r", "Rohform")
    T.eq(N.Fix("Klickt auf die |cFFDB2EEFDokumente|r", colors), "Klickt auf die |cFFDB2EEFDokumente|r",
      "andere Farben (Objekte) unberührt")
    T.eq(N.Fix("|c" .. ENEMY .. "Unbekannter Mob|r", colors), "|c" .. ENEMY .. "Unbekannter Mob|r")
  end,

  ["Fix: englisches Spiel – gleicher Name, nichts ändern (keine Einzahl aus Mehrzahl)"] = function()
    local N = load()
    N.Learn("Mountain Lion", "Mountain Lion")
    T.eq(N.Known("Mountain Lion"), nil, "gleicher Name wird nicht gemerkt")
    T.eq(N.Fix("Kill |c" .. ENEMY .. "Mountain Lions|r", { ENEMY }), "Kill |c" .. ENEMY .. "Mountain Lions|r")
  end,

  ["Fix: englischer Guide im deutschen Spiel – Mehrzahl auf bekannten Grundnamen"] = function()
    local N = load()
    N.Learn("Shadowy Assassin", "Schattenhafter Assassine")
    T.eq(N.Fix("Kill |c" .. ENEMY .. "Shadowy Assassins|r", { ENEMY }), "Kill |c" .. ENEMY .. "Schattenhafter Assassine|r")
  end,
}
