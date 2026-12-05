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
