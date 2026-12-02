-- Spieltest: deutscher Guide (Gemini-Übersetzung) schreibt „Klobige Berglöwe“ / „Hulking Mountain Lions“,
-- das Spiel „Titanischer Berglöwe“. RestedUI lernt den Spielnamen und setzt ihn in die farbigen
-- NPC-Namen ein. Englisches Spiel: Name gleich → nichts ändern (auch keine Mehrzahl → Einzahl).
-- Verbindung englisch ↔ Spiel ohne Questie (Questie liefert im deutschen Spiel schon deutsche Namen):
-- „.mob +Name“ nach „.complete Quest,Ziel“ im Guide und das Questziel des Spiels.
local ENEMY, FRIENDLY = "FFFF5722", "FF00FF25"

local function load()
  local ns = {}
  ns.NpcNameVariants = { ["Klobige Berglöwe"] = "Hulking Mountain Lion",
                         ["Hulking Mountain Lions"] = "Hulking Mountain Lion",
                         ["Mountain Lions"] = "Mountain Lion",
                         ["Gastwirt Anderson"] = "Innkeeper Anderson" }
  T.loadAddonFile("RestedUI/Quest/NpcNames.lua", ns)
  return ns.NpcNames, ns
end

local OBJ = {
  [564] = { { type = "monster", text = "Berglöwe getötet: 7/8" },
            { type = "monster", text = "Titanischer Berglöwe getötet: 2/10" } },
}
local function objectivesOf(id) return OBJ[id] end

return {
  ["ObjectiveName: Name aus dem Questziel des Spiels"] = function()
    local N = load()
    T.eq(N.ObjectiveName("Titanischer Berglöwe getötet: 2/10", "%s getötet: %d/%d"), "Titanischer Berglöwe")
    T.eq(N.ObjectiveName("Hulking Mountain Lion slain: 2/10", "%s slain: %d/%d"), "Hulking Mountain Lion")
    T.eq(N.ObjectiveName("Löwenfleisch: 2/8", "%s getötet: %d/%d"), nil, "kein Töten-Ziel")
    -- Spieltest: deutscher Client nutzt nummerierte Platzhalter („invalid capture index“)
    T.eq(N.ObjectiveName("Titanischer Berglöwe getötet: 2/10", "%1$s getötet: %2$d/%3$d"), "Titanischer Berglöwe")
  end,

  ["LearnMobs: „.mob +Name“ nach „.complete Quest,Ziel“ ↔ Questziel des Spiels"] = function()
    local N = load()
    N.LearnMobs({ { name = "Mountain Lion", questId = 564, obj = 1 },
                  { name = "Hulking Mountain Lion", questId = 564, obj = 2 },
                  { name = "Ghost", questId = 999, obj = 1 } }, objectivesOf, "%1$s getötet: %2$d/%3$d")
    T.eq(N.Known("Hulking Mountain Lion"), "Titanischer Berglöwe")
    T.eq(N.Known("Mountain Lion"), "Berglöwe")
    T.eq(N.Known("Ghost"), nil, "Quest nicht im Log")
  end,

  ["LearnBook: gesehene NPCs – englischer und Spielname mit derselben Nummer"] = function()
    local N = load()
    N.LearnBook({ ["Wirtin Gryshka"] = { id = 1 }, ["Gastwirt Anderson"] = { id = 2352 },
                  ["Innkeeper Anderson"] = { id = 2352 } }, { ["Innkeeper Anderson"] = true })
    T.eq(N.Known("Innkeeper Anderson"), "Gastwirt Anderson")
    T.eq(N.Known("Wirtin Gryshka"), nil)
  end,

  ["Refresh: lernt aus den aktiven Schritten, meldet Neues"] = function()
    local _, ns = load()
    ns.Adapter = { GetMobObjectives = function() return { { name = "Hulking Mountain Lion", questId = 564, obj = 2 } } end }
    ns.gdb = { npcs = {} }
    _G.C_QuestLog = { GetQuestObjectives = objectivesOf }
    _G.QUEST_MONSTERS_KILLED = "%1$s getötet: %2$d/%3$d"
    local N = ns.NpcNames
    T.eq(N.Refresh(), true, "Neues gelernt")
    T.eq(N.Known("Hulking Mountain Lion"), "Titanischer Berglöwe")
    T.eq(N.Refresh(), false, "nichts Neues")
    _G.C_QuestLog, _G.QUEST_MONSTERS_KILLED = nil, nil
  end,

  ["UseStore: gelernte Namen im gespeicherten Speicher, je Spielsprache"] = function()
    local N = load()
    local saved = { deDE = { ["Mountain Lion"] = "Berglöwe" } }
    N.UseStore(saved, "deDE")
    T.eq(N.Known("Mountain Lion"), "Berglöwe", "aus dem Speicher")
    N.Learn("Hulking Mountain Lion", "Titanischer Berglöwe")
    T.eq(saved.deDE["Hulking Mountain Lion"], "Titanischer Berglöwe", "gespeichert")
    N.UseStore(saved, "enUS")
    T.eq(N.Known("Mountain Lion"), nil, "englisches Spiel: deutsche Namen nicht verwenden")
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
