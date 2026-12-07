-- „Bevor du gehst“: verlässt man einen Ort mit Gasthaus und das nächste Ziel liegt weit weg, zeigt
-- RestedUI, was vorher noch fehlt (Reparatur, Taschenplatz, Essen, Munition, Ausbilder).
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Patrol.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Departure.lua", ns)
  return ns.Departure, ns
end

-- Ausgangslage: alles in Ordnung
local function fine(o)
  local s = { durability = 0.95, freeSlots = 12, junkCount = 0, junkValue = 0, food = 30, level = 36,
              class = "WARRIOR", trainedAt = 36, hub = "Nijel's Point", hearth = "Nijel's Point", near = {} }
  for k, v in pairs(o or {}) do s[k] = v end
  return s
end

local function kinds(items)
  local out = {}
  for _, it in ipairs(items) do out[#out + 1] = it.kind .. (it.warn and "!" or "") end
  return table.concat(out, ",")
end

return {
  -- Performance: im Ort lief alle 2 s ein voller Taschen-Scan; jetzt nur nach einer Änderung an den Taschen.
  -- Fehlt ein Verkaufspreis noch (Gegenstand nicht im Cache), wird nicht gemerkt
  ["Taschen: einmal gelesen bis zur nächsten Änderung, unvollständige Preise nicht gemerkt"] = function()
    local D = load()
    local saved = { C_Container = _G.C_Container, GetItemInfo = _G.GetItemInfo, C_Item = _G.C_Item }
    local scans, price = 0, nil
    _G.C_Item = nil
    _G.C_Container = {
      GetContainerNumSlots = function(bag) if bag == 0 then scans = scans + 1; return 1 end return 0 end,
      GetContainerNumFreeSlots = function() return 0, 0 end,
      GetContainerItemInfo = function() return { itemID = 7, stackCount = 2, quality = 0 } end,
    }
    _G.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, price end
    local ok, err = pcall(function()
      D.Bags(); D.Bags()
      T.eq(scans, 2, "Preis fehlt: nicht gemerkt")
      price = 5
      T.eq(D.Bags().value, 10); D.Bags()
      T.eq(scans, 3, "vollständig: gemerkt")
      D.BagsChanged()
      D.Bags()
      T.eq(scans, 4, "nach Änderung neu")
    end)
    for k, v in pairs(saved) do _G[k] = v end
    T.truthy(ok, tostring(err))
  end,

  ["Alles in Ordnung: nichts zu melden"] = function()
    local D = load()
    local r = D.Evaluate(fine())
    T.eq(#r.items, 0)
    T.eq(D.WarnCount(r.items), 0)
  end,

  ["Rüstung unter 60 %: reparieren, mit Prozent"] = function()
    local D = load()
    local r = D.Evaluate(fine({ durability = 0.31 }))
    T.eq(kinds(r.items), "repair!")
    T.truthy(r.items[1].text:find("31", 1, true), r.items[1].text)
    T.eq(#D.Evaluate(fine({ durability = 0.6 })).items, 0, "60 % reicht noch")
  end,

  ["Taschen: höchstens 2 frei → melden, graue Sachen mit Wert als Hilfe"] = function()
    local D = load()
    local r = D.Evaluate(fine({ freeSlots = 1, junkCount = 9, junkValue = 11200 }))
    T.eq(kinds(r.items), "bags!")
    T.truthy(r.items[1].text:find("1", 1, true))
    T.truthy(r.items[1].sub:find("9", 1, true), r.items[1].sub)
    T.truthy(r.items[1].sub:find("1g 12s", 1, true), r.items[1].sub)
    T.eq(#D.Evaluate(fine({ freeSlots = 3 })).items, 0)
  end,

  ["Essen und Trinken: unter 10 melden, ab Stufe 6"] = function()
    local D = load()
    T.eq(kinds(D.Evaluate(fine({ food = 4 })).items), "food!")
    T.eq(#D.Evaluate(fine({ food = 4, level = 5 })).items, 0, "Anfänger regenerieren ohne Essen")
  end,

  ["Munition nur für Jäger"] = function()
    local D = load()
    T.eq(kinds(D.Evaluate(fine({ class = "HUNTER", ammo = 350 })).items), "ammo!")
    T.eq(#D.Evaluate(fine({ class = "HUNTER", ammo = 1400 })).items, 0)
    T.eq(#D.Evaluate(fine({ class = "WARRIOR", ammo = 0 })).items, 0)
  end,

  ["Ausbilder: neue Zauber auf jeder geraden Stufe seit dem letzten Besuch"] = function()
    local D = load()
    T.eq(D.TrainerDue(36, 34), 36)
    T.eq(D.TrainerDue(37, 34), 36)
    T.eq(D.TrainerDue(37, 36), nil, "nach dem Besuch auf 36 nichts Neues bis 38")
    T.eq(D.TrainerDue(36, nil), nil, "unbekannt: nichts behaupten")
    -- Ausbilder hier: zu erledigen (orange), sonst nur ein Hinweis (grau, zählt nicht)
    local here = D.Evaluate(fine({ trainedAt = 34, near = { trainer = { name = "Bael", dist = 40 } } }))
    T.eq(kinds(here.items), "trainer!")
    local away = D.Evaluate(fine({ trainedAt = 34 }))
    T.eq(kinds(away.items), "trainer")
    T.eq(D.WarnCount(away.items), 0)
  end,

  ["Reihenfolge und „Hin“: der passende NPC hängt an der Zeile"] = function()
    local D = load()
    local smith = { name = "Christi Galvanis", dist = 40 }
    local r = D.Evaluate(fine({ durability = 0.2, freeSlots = 0, food = 2,
      near = { repair = smith, vendor = { name = "Kreldig", dist = 25 }, inn = { name = "Innkeeper Lyshaerya", dist = 30 } } }))
    T.eq(kinds(r.items), "repair!,bags!,food!")
    T.eq(r.items[1].npc, smith)
    T.truthy(r.items[1].sub:find("Christi Galvanis", 1, true))
    T.eq(r.items[3].npc.name, "Innkeeper Lyshaerya", "Essen beim Gastwirt")
  end,

  ["Grüne Zeile: was schon passt (Ruhestein hier, Munition genug)"] = function()
    local D = load()
    local r = D.Evaluate(fine({ durability = 0.2, class = "HUNTER", ammo = 1400 }))
    T.truthy(r.ok:find("Nijel's Point", 1, true), r.ok)
    T.truthy(r.ok:find("1400", 1, true) or r.ok:find("1.400", 1, true) or r.ok:find("1,400", 1, true), r.ok)
    T.eq(D.Evaluate(fine({ durability = 0.2, hearth = "Theramore" })).ok, nil, "Ruhestein woanders: nicht erwähnen")
  end,

  ["Sichtbar nur: eingeschaltet, im Ort mit Gasthaus, Ziel weit weg, etwas zu tun, nicht weggeklickt"] = function()
    local D = load()
    local base = { enabled = true, resting = true, targetDist = 410, warnCount = 2, dismissed = false }
    local function with(o) local t = {}; for k, v in pairs(base) do t[k] = v end; for k, v in pairs(o) do t[k] = v end; return t end
    T.eq(D.Visible(base), true)
    T.eq(D.Visible(with({ enabled = false })), false)
    T.eq(D.Visible(with({ resting = false })), false)
    T.eq(D.Visible(with({ targetDist = 120 })), false, "Ziel noch im Ort")
    T.eq(D.Visible(with({ targetDist = math.huge })), true, "anderer Kontinent")
    T.eq(D.Visible({ enabled = true, resting = true, warnCount = 2, dismissed = false }), false, "kein Ziel")
    T.eq(D.Visible(with({ warnCount = 0 })), false)
    T.eq(D.Visible(with({ dismissed = true })), false)
  end,

  ["Pfeil-Hinweis: Anzahl und Stichworte"] = function()
    local D = load()
    local r = D.Evaluate(fine({ durability = 0.2, freeSlots = 0, food = 2, trainedAt = 34 }))
    local text = D.Summary(r.items, "Nijel's Point")
    T.truthy(text:find("3", 1, true), text)
    T.truthy(text:find("Nijel's Point", 1, true), text)
    T.truthy(text:find("Repair", 1, true) and text:find("Bags", 1, true) and text:find("Food", 1, true), text)
    T.eq(text:find("Trainer", 1, true), nil, "grauer Hinweis zählt nicht")
    T.truthy(D.Summary({ { kind = "food", warn = true } }, "X"):find("1 thing", 1, true))
  end,

  ["NPC für „Hin“: nächster passender im Ort, eigene Fraktion, Klassenlehrer nach Klasse"] = function()
    local D = load()
    local F = D.FLAGS
    local npcs = {
      { name = "Schmied weit", flags = F.REPAIR + F.VENDOR, faction = "AH", wx = 0, wy = 500 },
      { name = "Schmied", flags = F.REPAIR + F.VENDOR, faction = "A", wx = 0, wy = 40 },
      { name = "Horde-Schmied", flags = F.REPAIR, faction = "H", wx = 0, wy = 10 },
      { name = "Wirtin", flags = F.INNKEEPER + F.VENDOR, faction = "AH", wx = 30, wy = 0 },
      { name = "Magierlehrer", flags = F.TRAINER, faction = "A", sub = "Mage Trainer", wx = 5, wy = 0 },
      { name = "Kriegerlehrer", flags = F.TRAINER, faction = "A", sub = "Warrior Trainer", wx = 50, wy = 0 },
    }
    local me = { wx = 0, wy = 0 }
    local near = D.NearNpcs(npcs, me, "Alliance", "WARRIOR")
    T.eq(near.repair.name, "Schmied")
    T.eq(math.floor(near.repair.dist), 40)
    T.eq(near.inn.name, "Wirtin")
    T.eq(near.vendor.name, "Wirtin", "nächster Händler")
    T.eq(near.trainer.name, "Kriegerlehrer")
    T.eq(D.NearNpcs(npcs, { wx = 0, wy = 2000 }, "Alliance", "WARRIOR").repair, nil, "zu weit: kein Hin")
  end,

  ["„Hin“: Pfeil führt zum NPC, Zielzeile nennt ihn, danach zurück zum Guide"] = function()
    local D, ns = load()
    local invalidated = 0
    ns.Navigator = { Invalidate = function() invalidated = invalidated + 1 end }
    D.Update = function() end -- Spielzustand hier nicht nötig
    D:Go({ kind = "repair", npc = { name = "Christi Galvanis", wx = 10, wy = 20, instance = 1 } })
    local p = D:GetNavTarget()
    T.eq(p.wx, 10); T.eq(p.instance, 1)
    T.eq(D:ErrandGoal(), "Repair: Christi Galvanis")
    T.eq(invalidated, 1)
    D:EndErrand()
    T.eq(D:GetNavTarget(), nil)
    T.eq(D:ErrandGoal(), nil)
    T.eq(invalidated, 2, "Pfeil plant sofort wieder zum Guide-Ziel")
    D:EndErrand()
    T.eq(invalidated, 2, "ohne Besorgung nichts tun")
    D:Go({ kind = "trainer" }) -- ohne NPC (kein Questie): kein Ziel
    T.eq(D:GetNavTarget(), nil)
  end,

  -- Spieltest Nijelspitze: das Spiel nennt den Ort „Die Nijelspitze“ → mitten im Satz „Bevor du Die Nijelspitze
  -- verlässt“ und „Noch 1 Sache in Die Nijelspitze“. Artikel passend zum Satz beugen.
  ["Ortsname mit Artikel passt in den Satz"] = function()
    local saved = _G.GetLocale
    _G.GetLocale = function() return "deDE" end
    local D = load()
    _G.GetLocale = saved
    T.eq(D.Place("Die Nijelspitze", "acc"), "die Nijelspitze")
    T.eq(D.Place("Die Nijelspitze", "dat"), "der Nijelspitze")
    T.eq(D.Place("Der Hafen von Menethil", "acc"), "den Hafen von Menethil")
    T.eq(D.Place("Der Hafen von Menethil", "dat"), "dem Hafen von Menethil")
    T.eq(D.Place("Das Wegekreuz", "dat"), "dem Wegekreuz")
    T.eq(D.Place("Beutebucht", "dat"), "Beutebucht")
    T.eq(D.Place("Dieser Ort", "acc"), "Dieser Ort", "nur ganze Artikel")
    T.eq(D.Place(nil, "acc"), nil)
    local items = { { kind = "repair", warn = true } }
    T.eq(D.Summary(items, "Die Nijelspitze"):find("in der Nijelspitze", 1, true) ~= nil, true,
      D.Summary(items, "Die Nijelspitze"))
  end,

  ["Englisch: „The“ mitten im Satz klein"] = function()
    local D = load()
    T.eq(D.Place("The Crossroads", "acc"), "the Crossroads")
    T.eq(D.Place("The Crossroads", "dat"), "the Crossroads")
    T.eq(D.Place("Nijel's Point", "dat"), "Nijel's Point")
  end,

  -- Spieltest Nijelspitze: der Ausruhbereich ist in Classic oft nur das Gasthaus. Ein paar Schritte vor die
  -- Tür (Richtung Schmied, 94 m) und die Karte war weg. Im Ort bleibt man, solange man in derselben Unterzone
  -- oder nah an der Stelle ist, an der man zuletzt ausgeruht war.
  ["Im Ort: auch vor dem Gasthaus, bis man die Unterzone verlässt und weit weg ist"] = function()
    local D = load()
    local inn = { wx = 1000, wy = 1000, instance = 1 }
    local function at(dx) return { wx = 1000 + dx, wy = 1000, instance = 1 } end
    T.eq(D:TrackTown(false, "Die Nijelspitze", inn), false, "nie ausgeruht: nicht im Ort")
    T.eq(D:TrackTown(true, "Die Nijelspitze", inn), true)
    T.eq(D:TrackTown(false, "Die Nijelspitze", at(150)), true, "vor der Tür, gleiche Unterzone")
    T.eq(D:TrackTown(false, "", at(150)), true, "ohne Unterzone, aber nah")
    T.eq(D:TrackTown(false, "Die Nijelspitze", at(400)), true, "gleiche Unterzone, Ortsrand")
    T.eq(D:TrackTown(false, "Sargeron", at(400)), false, "andere Unterzone und weit weg: Ort verlassen")
    T.eq(D:TrackTown(false, "Die Nijelspitze", at(10)), false, "einmal verlassen bleibt verlassen")
    T.eq(D:TrackTown(true, "Die Nijelspitze", at(10)), true, "wieder ausgeruht")
    T.eq(D:TrackTown(false, "", { wx = 1000, wy = 1000, instance = 2 }), false, "andere Welt")
  end,

  -- Forever macht Werte im Kampf geheim: „ausgeruht“ als geheimer Wert zählt nicht als im Ort (statt eines
  -- Lua-Fehlers beim Vergleichen)
  ["Ausgeruht als geheimer Wert: nicht im Ort"] = function()
    local D, ns = load()
    ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
    local secret = {}
    local saved = { IsResting = _G.IsResting, issecretvalue = _G.issecretvalue, GetSubZoneText = _G.GetSubZoneText }
    _G.IsResting = function() return secret end
    _G.issecretvalue = function(v) return v == secret end
    _G.GetSubZoneText = function() return "Die Nijelspitze" end
    local ok, err = pcall(function() D:Update() end)
    for k in pairs(saved) do _G[k] = saved[k] end
    T.truthy(ok, tostring(err))
    T.eq(D.town, nil)
  end,

  -- Nutzerwunsch: die Karte verschwindet nicht von selbst. Weg ist sie erst, wenn alles erledigt ist oder
  -- man „Passt so“ klickt (ganz aus: Schalter „Bevor du gehst“).
  ["Einmal gezeigt, bleibt die Karte: auch außerhalb des Orts und mit nahem Ziel"] = function()
    local D = load()
    local held = { enabled = true, resting = false, warnCount = 1, dismissed = false, held = true }
    local function with(o) local t = {}; for k, v in pairs(held) do t[k] = v end; for k, v in pairs(o) do t[k] = v end; return t end
    T.eq(D.Visible(held), true, "Ort verlassen")
    T.eq(D.Visible(with({ targetDist = 50 })), true, "Ziel ganz nah")
    T.eq(D.Visible(with({ warnCount = 0 })), false, "alles erledigt")
    T.eq(D.Visible(with({ dismissed = true })), false, "Passt so")
    T.eq(D.Visible(with({ enabled = false })), false, "Schalter aus")
  end,

  ["Ort verlassen: Karte bleibt mit dem Ort von vorher, bis erledigt oder weggeklickt"] = function()
    local D, ns = load()
    local saved = { IsResting = _G.IsResting, GetSubZoneText = _G.GetSubZoneText }
    local resting, pos, slots = true, { wx = 0, wy = 0, instance = 1 }, 1
    _G.IsResting = function() return resting end
    _G.GetSubZoneText = function() return resting and "Dorf" or "" end
    ns.Geo.PlayerPoint = function() return pos end
    ns.Adapter = { GetArrowTarget = function() return { wx = 0, wy = 800, instance = 1 } end }
    local heldSeen
    D.Snapshot = function(_, _, held)
      heldSeen = held
      return fine({ freeSlots = slots, hub = held and held.hub or (resting and "Dorf" or "Desolace") })
    end
    local ok, err = pcall(function()
      D:Update()
      T.eq(D.state.visible, true); T.truthy(not D.state.away)
      resting, pos = false, { wx = 0, wy = 2000, instance = 1 }
      D:Update()
      T.eq(D.state.visible, true, "Ort verlassen: bleibt")
      T.eq(D.state.away, true)
      T.eq(D.state.hub, "Dorf", "Ort von vorher, nicht die Zone")
      T.eq(heldSeen and heldSeen.hub, "Dorf", "Händler des Orts weiter suchen")
      T.eq(D.state.reason, nil, "keine Entfernung zum Ziel mehr")
      slots = 12
      D:Update()
      T.eq(D.state.visible, false, "erledigt")
      slots = 1
      D:Update()
      T.eq(D.state.visible, false, "unterwegs nicht neu aufmachen")
      resting, pos = true, { wx = 0, wy = 0, instance = 1 }
      D:Update()
      T.eq(D.state.visible, true)
      D:Dismiss()
      T.eq(D.state.visible, false, "Passt so")
      resting, pos = false, { wx = 0, wy = 2000, instance = 1 }
      D:Update()
      T.eq(D.state.visible, false, "weggeklickt bleibt weg")
    end)
    _G.IsResting, _G.GetSubZoneText = saved.IsResting, saved.GetSubZoneText
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest: nach „Hin“ zeigte der Pfeil irgendwann wieder zum Guide, ohne dass man beim Händler war
  ["„Hin“ endet nur beim NPC: angekommen oder mit ihm gesprochen"] = function()
    local D = load()
    local e = { point = { wx = 0, wy = 0, instance = 1 } }
    local function at(d, inst) return { wx = d, wy = 0, instance = inst or 1 } end
    T.eq(D.ErrandEnds(e, at(150)), false, "unterwegs")
    T.eq(D.ErrandEnds(e, at(4)), true, "angekommen")
    T.eq(D.ErrandEnds(e, at(15), true), true, "Händlerfenster in Reichweite")
    T.eq(D.ErrandEnds(e, at(100), true), false, "Gespräch mit jemand anderem")
    T.eq(D.ErrandEnds(e, at(2, 2)), false, "andere Welt")
    T.eq(D.ErrandEnds(e, nil), false)
  end,

  ["„Hin“ nochmal klicken: Pfeil wieder zum Guide"] = function()
    local D, ns = load()
    ns.Navigator = { Invalidate = function() end }
    D.Update = function() end
    local item = { kind = "bags", npc = { name = "Händler", wx = 10, wy = 20, instance = 1 } }
    D:Go(item)
    T.truthy(D:GetNavTarget())
    D:Go(item)
    T.eq(D:GetNavTarget(), nil)
  end,

  ["„Hin“ endet, wenn die Sache sich anders erledigt hat"] = function()
    local D, ns = load()
    local saved = { IsResting = _G.IsResting, GetSubZoneText = _G.GetSubZoneText }
    local slots = 1
    _G.IsResting = function() return true end
    _G.GetSubZoneText = function() return "Dorf" end
    ns.Geo.PlayerPoint = function() return { wx = 0, wy = 0, instance = 1 } end
    ns.Adapter = { GetArrowTarget = function() return { wx = 0, wy = 800, instance = 1 } end }
    ns.Navigator = { Invalidate = function() end }
    D.Snapshot = function() return fine({ freeSlots = slots, hub = "Dorf" }) end
    local ok, err = pcall(function()
      D:Update()
      D:Go({ kind = "bags", npc = { name = "Händler", wx = 100, wy = 0, instance = 1 } })
      T.truthy(D:GetNavTarget())
      slots = 10
      D:Update()
      T.eq(D:GetNavTarget(), nil)
    end)
    _G.IsResting, _G.GetSubZoneText = saved.IsResting, saved.GetSubZoneText
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest: das Fenster „zitterte“ – jede neue Entfernung („159 m“) baute es komplett neu auf
  ["Nur Entfernungen anders: kein Neuaufbau nötig"] = function()
    local D = load()
    local function state(dist, text)
      local near = { vendor = { name = "Händler", dist = dist, wx = 1, wy = 1 } }
      local r = D.Evaluate(fine({ freeSlots = 1, near = near }))
      if text then r.items[1].text = text end
      return { visible = true, items = r.items, ok = r.ok, hub = "Dorf", reason = "Ziel " .. dist .. " m" }
    end
    T.eq(D.Signature(state(159)), D.Signature(state(120)))
    T.truthy(D.Signature(state(159)) ~= D.Signature(state(159, "anders")))
    T.eq(D.Signature({ visible = false }), "-")
  end,

  ["NPCs des Orts auch von unterwegs: Umkreis um den Ort, Entfernung vom Spieler"] = function()
    local D = load()
    local F = D.FLAGS
    local npcs = { { name = "Händler", flags = F.VENDOR, faction = "A", wx = 0, wy = 40 } }
    local near = D.NearNpcs(npcs, { wx = 0, wy = 0 }, "Alliance", "WARRIOR", { wx = 0, wy = 1040 })
    T.eq(near.vendor.name, "Händler")
    T.eq(math.floor(near.vendor.dist), 1000)
  end,

  -- Nutzerwunsch: herumlaufende Händler mit Laufweg statt gar nicht
  ["Herumläufer: zählt zum Ort, wenn sein Weg durch den Ort führt; Entfernung zum Weg"] = function()
    local D = load()
    local route = { id = 9, instance = 1, closed = false, points = { { wx = 0, wy = 300 }, { wx = 0, wy = 100 } } }
    local npcs = { { id = 9, name = "Wanderer", flags = D.FLAGS.VENDOR, faction = "A", wx = 0, wy = 300, instance = 1,
                     route = route } }
    local near = D.NearNpcs(npcs, { wx = 0, wy = 0, instance = 1 }, "Alliance", "WARRIOR")
    T.eq(near.vendor.name, "Wanderer")
    T.near(near.vendor.dist, 100)
    T.eq(near.vendor.route, route)
    local r = D.Evaluate(fine({ freeSlots = 1, near = near }))
    T.truthy(r.items[1].sub:find("walks around", 1, true), r.items[1].sub)
  end,

  ["„Hin“ zum Herumläufer: Pfeil folgt seinem Weg, endet erst beim NPC selbst"] = function()
    local D, ns = load()
    ns.Navigator = { Invalidate = function() end }
    D.Update = function() end
    local route = { id = 9, instance = 1, closed = false,
                    points = { { wx = 0, wy = 0 }, { wx = 100, wy = 0 }, { wx = 200, wy = 0 } } }
    local me = { wx = 90, wy = 20, instance = 1 }
    ns.Geo.PlayerPoint = function() return me end
    D:Go({ kind = "bags", npc = { id = 9, name = "Wanderer", wx = 0, wy = 0, instance = 1, route = route } })
    local p = D:GetNavTarget()
    T.eq(p.wx, 100, "nächster Punkt des Wegs"); T.eq(p.instance, 1)
    me = { wx = 98, wy = 2, instance = 1 }
    D:FollowRoute(me)
    T.truthy(D:GetNavTarget().wx ~= 100, "angekommen: weiter am Weg")
    T.eq(D.ErrandEnds(D.errand, me), false, "am Weg angekommen ist nicht beim NPC")
    T.eq(D.ErrandEnds(D.errand, me, true, 9), true, "sein Fenster")
    T.eq(D.ErrandEnds(D.errand, me, true, 77), false, "jemand anderes")
    local saved = _G.UnitGUID
    _G.UnitGUID = function() return nil end
    T.eq(D:ErrandGoal(), "Bags: Wanderer · walks around")
    _G.UnitGUID = function(u) return u == "nameplate2" and "Creature-0-1-1-1-9-1" or nil end
    T.eq(D:ErrandGoal(), "Bags: Wanderer · in sight")
    _G.UnitGUID = saved
  end,
}
