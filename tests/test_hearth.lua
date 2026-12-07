-- Ruhestein: Heimatort lernen (Spiel nennt nur den Namen) und erkennen, ob der Guide ihn gerade vorsieht
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Hearth.lua", ns)
  return ns.Hearth
end

return {
  ["Learn/Point: Heimatort je Name merken"] = function()
    local H = load()
    local store = {}
    T.eq(H.Learn(store, "Theramore", { wx = 1, wy = 2, instance = 1 }), true)
    local p = H.Point(store, "Theramore")
    T.eq(p.wx, 1); T.eq(p.wy, 2); T.eq(p.instance, 1)
    T.eq(H.Point(store, "Eisenschmiede"), nil)
    T.eq(H.Learn(store, "", { wx = 1, wy = 2 }), false, "ohne Namen nichts")
    T.eq(H.Learn(store, "X", nil), false, "ohne Position nichts")
    T.eq(H.Learn(store, "X", { wx = 1, wy = 2, stale = true }), false, "alte Position (Kampf) nicht lernen")
  end,

  -- Spieltest: „Ruhestein nach Die Nijelspitze“, obwohl der Heimatort Beutebucht ist
  ["WrongBind: Guide nennt einen anderen Ort als den Heimatort"] = function()
    local H = load()
    T.eq(H.WrongBind("Ruhestein nach Die Nijelspitze", "Beutebucht"), "Die Nijelspitze")
    T.eq(H.WrongBind(">>|cFFFCDC00Ruhestein nach|r |cFFDB2EEFDie Nijelspitze|r.", "Beutebucht"), "Die Nijelspitze",
      "Farbcodes und Satzzeichen")
    T.eq(H.WrongBind("Hearth to Booty Bay", "Ratchet"), "Booty Bay")
    T.eq(H.WrongBind("Hearth back to Theramore Isle", "Booty Bay"), "Theramore Isle")
    -- passt: kein Hinweis
    T.eq(H.WrongBind("Ruhestein nach Die Nijelspitze", "Nijelspitze"), nil, "Artikel egal")
    T.eq(H.WrongBind("Hearth to Theramore", "Theramore Isle"), nil, "Teil des Namens reicht")
    T.eq(H.WrongBind("Ruhestein nach Beutebucht", "beutebucht"), nil, "Groß-/Kleinschreibung egal")
    -- kein Ort im Text oder kein Heimatort: nichts behaupten
    T.eq(H.WrongBind("Benutzt euren Ruhestein", "Beutebucht"), nil)
    T.eq(H.WrongBind("Ruhestein nach Die Nijelspitze", nil), nil)
    T.eq(H.WrongBind(nil, "Beutebucht"), nil)
  end,

  ["TaskWarning: Warnzeile nur für offene .hs-Aufgabe mit falschem Heimatort"] = function()
    local H = load()
    local fmt = "Dein Ruhestein führt nach %s."
    local hs = { kind = "hearth", ref = { tag = "hs" }, text = "Ruhestein nach Die Nijelspitze" }
    T.eq(H.TaskWarning(hs, "Beutebucht", fmt), "Dein Ruhestein führt nach Beutebucht.")
    T.eq(H.TaskWarning(hs, "Nijelspitze", fmt), nil)
    T.eq(H.TaskWarning({ kind = "hearth", ref = { tag = "hs" }, text = hs.text, completed = true }, "Beutebucht", fmt), nil)
    T.eq(H.TaskWarning({ kind = "talk", text = "Ruhestein nach Die Nijelspitze" }, "Beutebucht", fmt), nil)
  end,

  ["GuideWants: Ruhestein-Schritt zu einem anderen Ort zählt nicht (sonst führt der Pfeil falsch)"] = function()
    local H = load()
    local hs = { kind = "hearth", ref = { tag = "hs" }, text = "Ruhestein nach Die Nijelspitze" }
    T.eq(H.GuideWants({ { tasks = { hs } } }, "Beutebucht"), false)
    T.eq(H.GuideWants({ { tasks = { hs } } }, "Nijelspitze"), true)
    T.eq(H.GuideWants({ { tasks = { hs } } }, nil), true, "Heimatort unbekannt: wie bisher")
  end,

  ["GuideWants: offene Ruhestein-Aufgabe (RestedXP .hs) in einem aktiven Schritt"] = function()
    local H = load()
    local hs = { kind = "hearth", ref = { tag = "hs" } }
    T.eq(H.GuideWants({ { tasks = { { kind = "talk" } } }, { tasks = { hs } } }), true)
    T.eq(H.GuideWants({ { tasks = { { kind = "hearth", ref = { tag = "hs" }, completed = true } } } }), false)
    T.eq(H.GuideWants({ { tasks = { { kind = "hearth", info = true, ref = {} } } } }), false,
      "Textzeile mit Gastwirt-Symbol ist kein Ruhestein-Schritt")
    T.eq(H.GuideWants({ { tasks = { { kind = "home", ref = { tag = "home" } } } } }), false, "Ruhestein setzen ≠ benutzen")
    T.eq(H.GuideWants(nil), false)
  end,
}
