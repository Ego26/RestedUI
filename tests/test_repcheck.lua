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
    local text = R:ForTask({ kind = "turnin", questId = 1382 })
    T.truthy(text and text:find("Freundlich", 1, true) and text:find("1200/3000", 1, true), tostring(text))
    -- mit Questie: Fraktion über die ID
    ns.QuestData = { GetQuest = function(_, id) return id == 1382 and { repObjective = { 92, 3000 } } or nil end }
    text = R:ForTask({ kind = "turnin", questId = 1382 })
    T.truthy(text and text:find("1800", 1, true), tostring(text))
    -- Diagnose für /rui debug nennt jede Station
    local diag = R:Diagnose({ kind = "turnin", questId = 1382 })
    T.truthy(diag:find("1382", 1, true) and diag:find("Gelkisklan", 1, true), diag)
    for k, v in pairs(saved) do _G[k] = v end
  end,

  ["Text: Abgabe und Annahme, mit eigenem Stand"] = function()
    local R = load()
    local t = R.Text("turnin", "Gelkis Clan", { met = false, need = 5, have = 4, left = 1800, into = 1200, span = 3000 }, DE)
    T.eq(t, "Needs Freundlich with Gelkis Clan to turn in\nYour standing: Neutral 1200/3000 · 1800 to go")
    T.eq(R.Text("turnin", "X", { met = false, need = 5, have = 4, left = 1800 }, DE),
      "Needs Freundlich with X to turn in\nYour standing: Neutral · 1800 to go", "ohne Balkenwerte")
    T.eq(R.Text("accept", "Cenarion Circle", { met = false, need = 6 }, DE), "Needs Wohlwollend with Cenarion Circle to accept")
    T.eq(R.Text("turnin", "X", { met = true }, DE), nil)
  end,
}
