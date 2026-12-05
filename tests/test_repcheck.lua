-- Ruf-Prüfung (Spieltest Uthek die Weise: „Seltsame Allianz“ ließ sich nicht abgeben, weil Gelkisklan
-- „Freundlich“ nötig war – RestedUI sagte nichts). Gilt für jede Quest: Abgabe mit Ruf-Ziel und
-- Annahme mit Ruf-Voraussetzung.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Quest/RepCheck.lua", ns)
  return ns.RepCheck, ns
end

local DE = { "Hasserfüllt", "Feindselig", "Unfreundlich", "Neutral", "Freundlich", "Wohlwollend", "Respektvoll",
             "Ehrfürchtig" }

return {
  ["Rufstufe aus dem Wert: Neutral ab 0, Freundlich ab 3000, Ehrfürchtig ab 42000"] = function()
    local R = load()
    T.eq(R.StandingOf(-3001), 2); T.eq(R.StandingOf(-1), 3); T.eq(R.StandingOf(0), 4)
    T.eq(R.StandingOf(2999), 4); T.eq(R.StandingOf(3000), 5); T.eq(R.StandingOf(42000), 8)
    T.eq(R.ValueOf(5), 3000); T.eq(R.ValueOf(4), 0)
  end,

  ["Questziel lesen: Fraktion und nötige Stufe aus „Gelkisklan: Neutral / Freundlich“"] = function()
    local R = load()
    local faction, need = R.ParseObjective("Gelkisklan: Neutral / Freundlich", DE)
    T.eq(faction, "Gelkisklan"); T.eq(need, 5)
    T.eq(R.ParseObjective("Untoter Verheerer getötet: 9/30", DE), nil)
    T.eq(R.ParseObjective(nil, DE), nil)
  end,

  ["Vergleich: erfüllt, sonst wie viel fehlt"] = function()
    local R = load()
    T.eq(R.Evaluate({ value = 3000 }, { value = 3100 }).met, true)
    local r = R.Evaluate({ value = 3000 }, { value = 1200 })
    T.eq(r.met, false); T.eq(r.left, 1800); T.eq(r.need, 5); T.eq(r.have, 4)
    local b = R.Evaluate({ value = 3000 }, { value = 1200, barMin = 0, barMax = 3000 })
    T.eq(b.into, 1200); T.eq(b.span, 3000)
    T.eq(R.Evaluate({ value = 3000 }, nil).met, false, "eigener Ruf unbekannt: als offen zeigen")
    T.eq(R.Evaluate({ value = 3000 }, nil).left, nil)
  end,

  -- Spieltest: nach Neustart kein Hinweis. Forever ist ein moderner Client: Ruf über C_Reputation
  ["Im Spiel: Uthek-Fall über C_Reputation (moderner Client), alte Funktionen fehlen"] = function()
    local R, ns = load()
    local saved = { C_Reputation = _G.C_Reputation, GetFactionInfoByID = _G.GetFactionInfoByID,
      GetNumFactions = _G.GetNumFactions, GetFactionInfo = _G.GetFactionInfo }
    for i = 1, 8 do _G["FACTION_STANDING_LABEL" .. i] = DE[i] end
    _G.GetFactionInfoByID, _G.GetFactionInfo = nil, nil
    _G.GetNumFactions = function() error("veraltet") end -- Rest einer alten Schnittstelle, darf nichts kaputt machen
    local gelkis = { name = "Gelkisklan", reaction = 4, currentStanding = 1200, currentReactionThreshold = 0,
      nextReactionThreshold = 3000, factionID = 92 }
    _G.C_Reputation = {
      GetFactionDataByID = function(id) return id == 92 and gelkis or nil end,
      GetNumFactions = function() return 1 end,
      GetFactionDataByIndex = function(i) return i == 1 and gelkis or nil end,
    }
    ns.Adapter = { GetQuestObjectives = function(_, id)
      return id == 1382 and { { type = "reputation", text = "Gelkisklan: Neutral / Freundlich", finished = false } } or {}
    end }
    local s = R:ForTask({ kind = "turnin", questId = 1382 })
    T.eq(s.met, false)
    T.truthy(s.title:find("Freundlich", 1, true), s.title)
    T.truthy(s.detail:find("1200/3000", 1, true), tostring(s.detail))
    T.near(s.progress, 0.4, 0.001)
    -- mit Questie: Fraktion über die ID
    ns.QuestData = { GetQuest = function(_, id) return id == 1382 and { repObjective = { 92, 3000 } } or nil end }
    s = R:ForTask({ kind = "turnin", questId = 1382 })
    T.truthy(s.detail:find("1800", 1, true), tostring(s.detail))
    -- Diagnose für /rui debug nennt jede Station
    local diag = R:Diagnose({ kind = "turnin", questId = 1382 })
    T.truthy(diag:find("1382", 1, true) and diag:find("Gelkisklan", 1, true), diag)
    -- Spieltest (/rui debug): 3060 Ruf, Spiel meldet das Ziel erfüllt → grüne Zeile „erreicht“
    gelkis.currentStanding, gelkis.reaction, gelkis.currentReactionThreshold, gelkis.nextReactionThreshold =
      3060, 5, 3000, 9000
    ns.Adapter = { GetQuestObjectives = function()
      return { { type = "reputation", text = "Gelkisklan: Freundlich / Freundlich", finished = true } }
    end }
    s = R:ForTask({ kind = "turnin", questId = 1382 })
    T.eq(s.met, true)
    T.eq(s.title, "Gelkisklan: Freundlich reached")
    T.eq(s.detail, nil); T.eq(s.progress, nil)
    -- erledigte Aufgabe: nichts mehr
    T.eq(R:ForTask({ kind = "turnin", questId = 1382, completed = true }), nil)
    for k, v in pairs(saved) do _G[k] = v end
  end,

  ["Zeilen: fehlt (Hinweis, Stand, Leiste) oder erreicht"] = function()
    local R = load()
    local t = R.Lines("turnin", "Gelkis Clan", { met = false, need = 5, have = 4, left = 1800, into = 1200, span = 3000 }, DE)
    T.eq(t.met, false)
    T.eq(t.title, "Needs Freundlich with Gelkis Clan to turn in")
    T.eq(t.detail, "Your standing: Neutral 1200/3000 · 1800 to go")
    T.near(t.progress, 0.4, 0.001)
    local nb = R.Lines("turnin", "X", { met = false, need = 5, have = 4, left = 1800 }, DE)
    T.eq(nb.detail, "Your standing: Neutral · 1800 to go", "ohne Balkenwerte")
    T.eq(nb.progress, nil)
    T.eq(R.Lines("accept", "Cenarion Circle", { met = false, need = 6 }, DE).title,
      "Needs Wohlwollend with Cenarion Circle to accept")
    T.eq(R.Lines("turnin", "X", { met = true, need = 5 }, DE).title, "X: Freundlich reached")
    T.eq(R.Lines("turnin", "X", nil, DE), nil)
  end,

  -- „Es muss halt bei jeder Rufquest so sein“: Farm-Schritte, Rufziele während der Quest, Höchst-Ruf
  ["Zielwert eines RestedXP-Farmschritts (.reputation Fraktion,Stufe[,Wert])"] = function()
    local R = load()
    T.eq(R.GrindTarget(5, 0), 3000, "Freundlich")
    T.eq(R.GrindTarget(5, 1500), 4500, "1500 in Freundlich")
    T.eq(R.GrindTarget(5, -500), 2500, "500 vor Freundlich")
    T.eq(R.GrindTarget(5, 0.5), 6000, "halb durch Freundlich (3000-9000)")
    T.eq(R.GrindTarget(8, 0.5), 42500, "Ehrfürchtig hat 1000")
    T.eq(R.GrindTarget(nil, 0), nil)
  end,

  ["Jede Rufquest: Farm-Schritt, Rufziel in der Quest, Annahme nur bis zu einer Stufe"] = function()
    local R, ns = load()
    local saved = { C_Reputation = _G.C_Reputation, GetFactionInfoByID = _G.GetFactionInfoByID }
    for i = 1, 8 do _G["FACTION_STANDING_LABEL" .. i] = DE[i] end
    _G.GetFactionInfoByID = nil
    local gelkis = { name = "Gelkisklan", reaction = 4, currentStanding = 1200, currentReactionThreshold = 0,
      nextReactionThreshold = 3000 }
    local booty = { name = "Beutebucht", reaction = 5, currentStanding = 3500, currentReactionThreshold = 3000,
      nextReactionThreshold = 9000 }
    _G.C_Reputation = {
      GetFactionDataByID = function(id) return (id == 92 and gelkis) or (id == 21 and booty) or nil end,
      GetNumFactions = function() return 1 end,
      GetFactionDataByIndex = function(i) return i == 1 and gelkis or nil end,
    }
    ns.Adapter = { GetQuestObjectives = function(_, id)
      return id == 1382 and { { type = "monster", text = "Zentaur getötet: 3/10", finished = false },
        { type = "reputation", text = "Gelkisklan: Neutral / Freundlich", finished = false } } or {}
    end }
    -- RestedXP-Farmschritt „Farme bis Freundlich bei Gelkisklan“: der Text steht schon da, darunter Leiste + Stand
    local s = R:ForTask({ kind = "note", repGoal = { faction = 92, standing = 5, value = 0 } })
    T.eq(s.met, false); T.eq(s.title, nil)
    T.eq(s.detail, "Your standing: Neutral 1200/3000 · 1800 to go")
    T.near(s.progress, 0.4, 0.001)
    T.eq(R:ForTask({ kind = "note", repGoal = { faction = 92, standing = 5, value = 0 }, completed = true }), nil)
    T.eq(R:ForTask({ kind = "note", repGoal = { faction = 92, standing = 5, value = 0, below = true } }), nil,
      "„unter Stufe“ ist eine Bedingung, kein Ziel")
    -- Questziel „Gelkisklan: Neutral / Freundlich“ als eigener .complete-Schritt (Ziel 2)
    s = R:ForTask({ kind = "complete", questId = 1382, ref = { obj = 2 } })
    T.eq(s.title, nil); T.truthy(s.detail and s.detail:find("1800", 1, true), tostring(s.detail))
    T.eq(R:ForTask({ kind = "complete", questId = 1382, ref = { obj = 1 } }), nil, "Töten-Ziel: kein Ruf")
    -- Annahme nur bis zu einer Stufe (Questie requiredMaxRep): zu hoch → Hinweis, sonst nichts
    ns.QuestData = { GetQuest = function(_, id) return id == 600 and { maxRep = { 21, 3000 } } or nil end }
    s = R:ForTask({ kind = "accept", questId = 600 })
    T.eq(s.met, false)
    T.eq(s.title, "Only available below Freundlich with Beutebucht")
    T.eq(s.detail, "Your standing: Freundlich 500/6000")
    booty.currentStanding, booty.reaction, booty.currentReactionThreshold, booty.nextReactionThreshold = 2000, 4, 0, 3000
    T.eq(R:ForTask({ kind = "accept", questId = 600 }), nil, "unter der Grenze: nichts zu sagen")
    for k, v in pairs(saved) do _G[k] = v end
  end,
}
