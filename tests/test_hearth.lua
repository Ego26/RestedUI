-- Ruhestein: Heimatort lernen (Spiel nennt nur den Namen) und erkennen, ob der Guide ihn gerade vorsieht
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Hearth.lua", ns)
  return ns.Hearth
end

return {
  -- Fenster („Ruhestein in 6:12 bereit“) und Pfeil nutzen dieselbe Abklingzeit; im Kampf geheime Werte → unbekannt
  ["CooldownLeft: Restzeit, nil wenn bereit oder unlesbar"] = function()
    local H = load()
    local saved = { C_Container = _G.C_Container, GetItemCooldown = _G.GetItemCooldown, GetTime = _G.GetTime }
    local start, duration = 100, 900
    _G.C_Container = { GetItemCooldown = function() return start, duration end }
    _G.GetTime = function() return 400 end
    local ok, err = pcall(function()
      T.eq(H.CooldownLeft(), 600)
      duration = 1 -- globale Abklingzeit
      T.eq(H.CooldownLeft(), nil)
      start, duration = 0, 0
      T.eq(H.CooldownLeft(), nil)
      _G.C_Container = { GetItemCooldown = function() error("geheim") end }
      T.eq(H.CooldownLeft(), nil)
    end)
    for k, v in pairs(saved) do _G[k] = v end
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest: „Nehmt das Boot nach Booty Bay“, obwohl der Ruhestein in Booty Bay steht (wie Zygor: Ruhestein)
  ["TravelPlace: Ziel aus Boot-, Schiff- und Zeppelin-Schritten"] = function()
    local H = load()
    T.eq(H.TravelPlace("Nehmt das Boot nach |cFFFFFFFFBooty Bay|r"), "Booty Bay")
    T.eq(H.TravelPlace("Take the boat to Booty Bay."), "Booty Bay")
    T.eq(H.TravelPlace("Nehmt den Zeppelin nach Orgrimmar"), "Orgrimmar")
    T.eq(H.TravelPlace("Take the zeppelin to Undercity"), "Undercity")
    T.eq(H.TravelPlace("Nehmt das Schiff nach Theramore"), "Theramore")
    T.eq(H.TravelPlace("Sprich mit Kravel"), nil)
    T.eq(H.TravelPlace(nil), nil)
  end,
  ["Travel: Ziel und Art des offenen Boot-/Zeppelin-Schritts"] = function()
    local H = load()
    local p, k = H.Travel({ { tasks = { { text = "Sprich mit X" }, { text = "Nehmt das Boot nach Booty Bay" } } } })
    T.eq(p, "Booty Bay"); T.eq(k, "ship")
    p, k = H.Travel({ { tasks = { { text = "Take the zeppelin to Undercity" } } } })
    T.eq(p, "Undercity"); T.eq(k, "zeppelin")
    T.eq(H.Travel({ { tasks = { { text = "Nehmt das Boot nach Booty Bay", completed = true } } } }), nil)
  end,
  -- Spieltest: per Ruhestein in Booty Bay, Schritt „Nehmt das Boot nach Booty Bay“ blieb stehen → der Pfeil
  -- schickte mit dem Schiff zurück nach Ratschet. Am Ziel der Überfahrt gilt ihr Anleger nicht mehr als Ziel
  ["AtTravelDest: schon am Ziel des Boot-Schritts (auch wenn der Haken schon gesetzt ist)"] = function()
    local H = load()
    local boat = { kind = "goto", text = "Nehmt das Boot nach Booty Bay" }
    T.eq(H.AtTravelDest({ { tasks = { boat } } }, { "Schlingendorntal", "Booty Bay" }), "Booty Bay")
    boat.completed = true
    T.eq(H.AtTravelDest({ { tasks = { boat } } }, { "Schlingendorntal", "Booty Bay" }), "Booty Bay")
    T.eq(H.AtTravelDest({ { tasks = { boat } } }, { "Das Brachland", "Ratschet" }), nil, "noch am Anleger")
    T.eq(H.AtTravelDest({ { tasks = { { text = "Sprich mit X" } } } }, { "Booty Bay" }), nil)
    T.eq(H.AtTravelDest(nil, { "Booty Bay" }), nil)
  end,
  -- Spieltest: in Booty Bay angekommen, der Boot-Schritt ist erledigt und nicht mehr aktiv, übrig ist nur
  -- „Sprich mit Bera Steinhammer · Fliegt nach Ratchet“ in Gadgetzan → der Pfeil schickte zurück
  ["StaleTarget: Ziel auf dem anderen Kontinent, obwohl du am Ziel der Überfahrt bist"] = function()
    local H = load()
    local boatStep = { tasks = { { text = "Nehmt das Boot nach Booty Bay", completed = true } } }
    local bera = { tasks = { { text = "Sprich mit Bera Steinhammer" }, { text = "Fliegt nach Ratchet" } } }
    local zones = { "Schlingendorntal", "Booty Bay" }
    local me, gadget = { instance = 0 }, { instance = 1 }
    T.eq(H.StaleTarget({ bera, boatStep }, zones, gadget, me), "Booty Bay")
    T.eq(H.StaleTarget({ bera, boatStep }, zones, { instance = 0 }, me), nil, "Ziel auf deinem Kontinent bleibt")
    T.eq(H.StaleTarget({ bera, boatStep }, { "Tanaris", "Gadgetzan" }, gadget, me), nil, "nicht am Ziel")
    T.eq(H.StaleTarget({ bera }, zones, gadget, me), nil, "kein Boot-Schritt")
    T.eq(H.StaleTarget({ bera, boatStep }, zones, gadget, nil), nil, "Position unbekannt")
  end,
  ["BoatHome: offene Boot-Aufgabe zum Heimatort"] = function()
    local H = load()
    local boat = { kind = "goto", text = "Nehmt das Boot nach Booty Bay" }
    T.eq(H.BoatHome({ { tasks = { boat } } }, "Booty Bay"), boat)
    T.eq(H.BoatHome({ { tasks = { boat } } }, "Beutebucht"), nil, "anderer Heimatort")
    T.eq(H.BoatHome({ { tasks = { { text = boat.text, completed = true } } } }, "Booty Bay"), nil, "erledigt")
    T.eq(H.BoatHome({ { tasks = { boat } } }, nil), nil, "Heimatort unbekannt")
  end,
  -- Spieltest 08.12. (Die Versunkene Stadt, Schritt 22): „Fliegt nach Booty Bay“, Ruhestein in Booty Bay und bereit
  ["FlyHome: offener Flug-Schritt zum Heimatort"] = function()
    local H = load()
    local fly = { kind = "fly", text = "Fliegt nach Booty Bay im Schlingendorntal" }
    T.eq(H.FlyHome({ { tasks = { fly } } }, "Booty Bay"), fly)
    T.eq(H.FlyHome({ { tasks = { { kind = "fly", text = "Fly to Booty Bay" } } } }, "Booty Bay").text, "Fly to Booty Bay")
    T.eq(H.FlyHome({ { tasks = { { kind = "fly", text = "Fliege nach Süderstade" } } } }, "Booty Bay"), nil, "anderes Ziel")
    T.eq(H.FlyHome({ { tasks = { { kind = "fly", text = fly.text, completed = true } } } }, "Booty Bay"), nil, "erledigt")
    T.eq(H.FlyHome({ { tasks = { fly } } }, nil), nil, "Heimatort unbekannt")
    T.eq(H.BoatHome({ { tasks = { fly } } }, "Booty Bay"), nil, "kein Boot")
  end,

  ["TripKind: Boot, Zeppelin oder Flug"] = function()
    local H = load()
    T.eq(H.TripKind({ text = "Nehmt das Boot nach Booty Bay" }), "ship")
    T.eq(H.TripKind({ text = "Nehmt den Zeppelin nach Orgrimmar" }), "zeppelin")
    T.eq(H.TripKind({ kind = "fly", text = "Fliegt nach Booty Bay" }), "fly")
  end,

  ["TripTask: Flug zum Heimatort nur, wenn der Guide den Ruhestein nicht bald selbst braucht; nie im Flug"] = function()
    local names = { "GetBindLocation", "GetItemCount", "GetItemCooldown", "GetTime", "UnitOnTaxi", "C_Container" }
    local old = {}
    for _, k in ipairs(names) do old[k] = _G[k] end
    _G.GetBindLocation = function() return "Booty Bay" end
    _G.GetItemCount = function() return 1 end
    _G.GetItemCooldown = function() return 0, 0 end
    _G.GetTime = function() return 1000 end
    _G.C_Container = nil
    local onTaxi = false
    _G.UnitOnTaxi = function() return onTaxi end
    local ns = {}
    T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
    T.loadAddonFile("RestedUI/Nav/Hearth.lua", ns)
    local H = ns.Hearth
    local upcoming
    ns.Adapter = { GetCurrentIndex = function() return 22 end, FindUpcomingHearth = function() return upcoming end }
    ns.db = { nav = {} }
    local fly = { kind = "fly", text = "Fliegt nach Booty Bay im Schlingendorntal" }
    local boat = { kind = "goto", text = "Nehmt das Boot nach Booty Bay" }
    T.eq(H.TripTask({ { tasks = { fly } } }), fly)
    upcoming = { index = 25 }
    T.eq(H.TripTask({ { tasks = { fly } } }), nil, "Guide braucht den Ruhestein bald selbst")
    T.eq(H.TripTask({ { tasks = { boat } } }), boat, "Boot wie bisher")
    upcoming = nil
    onTaxi = true
    T.eq(H.TripTask({ { tasks = { fly } } }), nil, "schon im Flug")
    onTaxi = false
    ns.db.nav.hearthDetour = false
    T.eq(H.TripTask({ { tasks = { fly } } }), nil, "Schalter „Ruhestein klug nutzen“ aus")
    for _, k in ipairs(names) do _G[k] = old[k] end
  end,

  ["Arrived: Flug-Aufgabe zum Heimatort gilt bei Ankunft dort als erledigt"] = function()
    local H = load()
    local fly = { kind = "fly", text = "Fliegt nach Booty Bay im Schlingendorntal" }
    T.eq(H.Arrived({ { tasks = { fly } } }, "Booty Bay", { "Schlingendorntal", "Booty Bay" }, false), fly)
    T.eq(H.Arrived({ { tasks = { fly } } }, "Booty Bay", { "Silberwald", "Grabesruh" }, false), nil)
  end,

  ["Pfeiltext Ruhestein statt Flug in beiden Sprachen"] = function()
    for loc, want in pairs({ deDE = "Ruhestein nach %s (statt Flug)", enUS = "Hearth to %s (instead of flying)" }) do
      local oldL = _G.GetLocale
      _G.GetLocale = function() return loc end
      local ns = {}
      T.loadAddonFile("RestedUI/Locale.lua", ns)
      _G.GetLocale = oldL
      T.eq(ns.L.HEARTH_FLY_GOAL, want)
    end
  end,

  ["Arrived: Boot-Aufgabe zum Heimatort gilt bei Ankunft dort als erledigt"] = function()
    local H = load()
    local boat = { kind = "goto", text = "Nehmt das Boot nach Booty Bay" }
    T.eq(H.Arrived({ { tasks = { boat } } }, "Booty Bay", { "Stranglethorn Vale", "Booty Bay" }, false), boat)
    T.eq(H.Arrived({ { tasks = { boat } } }, "Booty Bay", { "Das Brachland", "Ratschet" }, false), nil)
  end,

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

  -- Spieltest: beim Ruhestein-Schritt keine Linie; der Stein führt woanders hin, also zeigen, wo es hingeht:
  -- zum Ort des nächsten Schritts mit Koordinaten (die Nijelspitze, Schritt 80)
  ["Arrived: Ruhestein-Aufgabe gilt am Ziel als erledigt, wenn der Ruhestein woanders hinführt (wie Zygor)"] = function()
    local H = load()
    local hs = { kind = "hearth", ref = { tag = "hs" }, text = "Ruhestein nach Die Nijelspitze" }
    local active = { { index = 79, tasks = { { kind = "note", info = true, text = "Kauf Essen" }, hs } } }
    T.eq(H.Arrived(active, "Beutebucht", { "Desolace", "Nijelspitze" }, false), hs, "Unterzone passt")
    T.eq(H.Arrived(active, "Beutebucht", { "Desolace", "" }, true), hs, "am nächsten Ziel angekommen")
    T.eq(H.Arrived(active, "Beutebucht", { "Desolace", "Sargeron" }, false), nil, "noch unterwegs")
    T.eq(H.Arrived(active, "Nijelspitze", { "Desolace", "Nijelspitze" }, true), nil,
      "Ruhestein passt: RestedXP hakt beim Benutzen selbst ab")
    hs.completed = true
    T.eq(H.Arrived(active, "Beutebucht", { "Nijelspitze" }, true), nil, "schon erledigt")
  end,
  ["Detour: Ziel ist der nächste Schritt mit Ort, wenn der Ruhestein woanders hinführt"] = function()
    local H = load()
    local hs = { kind = "hearth", ref = { tag = "hs" }, text = "Ruhestein nach Die Nijelspitze" }
    local active = { { index = 79, tasks = { hs } } }
    local upcoming = { { index = 80, tasks = {} }, { index = 81, location = { mapID = 1443, x = 66, y = 7 } } }
    local toWorld = function(map, x, y) return x * 1000, y * 1000, 1 end
    local t = H.Detour(active, "Beutebucht", upcoming, toWorld)
    T.eq(t.stepIndex, 81); T.eq(t.detour, "Die Nijelspitze"); T.eq(t.instance, 1)
    T.eq(t.wx, 660); T.eq(t.wy, 70); T.eq(t.zone, 1443); T.eq(t.x, 0.66)
    T.eq(H.Detour(active, "Nijelspitze", upcoming, toWorld), nil, "Ruhestein passt: Guide wie gewohnt")
    T.eq(H.Detour(active, "Beutebucht", { { index = 80, tasks = {} } }, toWorld), nil, "kein Ort bekannt")
    T.eq(H.Detour({ { index = 79, tasks = { { kind = "talk" } } } }, "Beutebucht", upcoming, toWorld), nil)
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
