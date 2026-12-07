-- Nutzerwunsch: Namen im Guide-Text in Spielsprache. RestedXPs deutsche Guides lassen Namen englisch
-- („Tötet |cRXP_ENEMY_Aged Kodos|r“, „Plündert sie für |cRXP_LOOT_Crudely Dried Meats|r“).
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/GuideNames.lua", ns)
  return ns.GuideNames, ns
end

local DE = {
  npc = { ["Smeed Scrabblescrew"] = "Smeed Schraubenbuddel", ["Aged Kodo"] = "Gealterter Kodo" },
  item = { ["Crudely Dried Meat"] = "Primitiv getrocknetes Fleisch" },
  object = { ["Sack of Meat"] = "Fleischsack" },
}
local function lookup(kind, name) return DE[kind][name] end

return {
  ["Namen in Farbmarken übersetzen: NPC, Gegner, Beute, Objekt"] = function()
    local GN = load()
    T.eq(GN.Translate("Sprecht mit |cRXP_FRIENDLY_Smeed Scrabblescrew|r", lookup),
      "Sprecht mit |cRXP_FRIENDLY_Smeed Schraubenbuddel|r")
    T.eq(GN.Translate("Öffnet |cRXP_PICK_Sacks of Meat|r. Plündert sie für |cRXP_LOOT_Crudely Dried Meats|r", lookup),
      "Öffnet |cRXP_PICK_Fleischsack|r. Plündert sie für |cRXP_LOOT_Primitiv getrocknetes Fleisch|r",
      "Mehrzahl im Guide: Einzahl nachschlagen")
    T.eq(GN.Translate("Tötet |cRXP_ENEMY_Aged Kodos|r", lookup), "Tötet |cRXP_ENEMY_Gealterter Kodo|r")
  end,

  ["Unbekannt bleibt, wie RestedXP es liefert – lieber englisch als falsch"] = function()
    local GN = load()
    local t = "Öffnet |cRXP_PICK_Sacks of Fleisch|r und |cRXP_WARN_Vorsicht|r |cRXP_ENEMY_Unbekannt|r"
    T.eq(GN.Translate(t, lookup), t)
    T.eq(GN.Translate("ohne Farbmarken", lookup), "ohne Farbmarken")
    T.eq(GN.Translate(nil, lookup), nil)
  end,

  -- Spieltest: RestedXP hat die Marken im aktiven Schritt schon in Farbcodes umgewandelt
  -- („|cFFFF5722Aged Kodos|r“); die Art kommt aus RestedXPs Farbtabelle (Farben sind einstellbar)
  ["Farbcodes statt Marken: Art über RestedXPs Farbtabelle"] = function()
    local GN = load()
    local colors = GN.ColorKinds({ ["RXP_FRIENDLY_"] = "FF00FF25", ["RXP_ENEMY_"] = "ffff5722",
      ["RXP_LOOT_"] = "FF00BCD4", ["RXP_PICK_"] = "FFDB2EEF", ["RXP_WARN_"] = "FFFCDC00" })
    T.eq(GN.Translate("Tötet |cFFFF5722Aged Kodos|r", lookup, nil, colors), "Tötet |cFFFF5722Gealterter Kodo|r",
      "Groß-/Kleinschreibung der Farbe egal")
    T.eq(GN.Translate("Sprecht mit |cFF00FF25Smeed Scrabblescrew|r", lookup, nil, colors),
      "Sprecht mit |cFF00FF25Smeed Schraubenbuddel|r")
    T.eq(GN.Translate("Öffnet |cffdb2eefSacks of Meat|r für |cFF00BCD4Crudely Dried Meats|r", lookup, nil, colors),
      "Öffnet |cffdb2eefFleischsack|r für |cFF00BCD4Primitiv getrocknetes Fleisch|r")
    -- Warnfarbe und fremde Farben bleiben; Name in einer Warn-Klammer wird trotzdem gefunden
    T.eq(GN.Translate("|cFFFCDC00auf |cFFFF5722Aged Kodos|r achten|r |cFF123456Aged Kodos|r", lookup, nil, colors),
      "|cFFFCDC00auf |cFFFF5722Gealterter Kodo|r achten|r |cFF123456Aged Kodos|r")
    -- einziger Gegenstand des Schritts, Beute über Farbcode gezählt
    local none = function() return nil end
    local ctx = GN.StepContext({ { text = "für |cFF00BCD4Crudely Dried Meats|r" }, { tag = "collect", id = 1 } },
      function() return "Primitiv getrocknetes Fleisch" end, nil, colors)
    T.eq(ctx.loot, 1)
    T.eq(GN.Translate("für |cFF00BCD4Crudely Dried Meats|r", none, ctx, colors),
      "für |cFF00BCD4Primitiv getrocknetes Fleisch|r")
  end,

  ["Zwei Arten mit derselben Farbe: nicht raten"] = function()
    local GN = load()
    local colors = GN.ColorKinds({ ["RXP_ENEMY_"] = "FFFF5722", ["RXP_PICK_"] = "FFFF5722" })
    T.eq(GN.Translate("Tötet |cFFFF5722Aged Kodos|r", lookup, nil, colors), "Tötet |cFFFF5722Aged Kodos|r")
  end,

  ["Marke in einer Warn-Klammer wird gefunden"] = function()
    local GN = load()
    T.eq(GN.Translate("|cRXP_WARN_auf |cRXP_ENEMY_Aged Kodos|r achten|r", lookup),
      "|cRXP_WARN_auf |cRXP_ENEMY_Gealterter Kodo|r achten|r")
  end,

  ["Einzahl-Formen"] = function()
    local GN = load()
    local s = table.concat(GN.Singulars("Sacks of Meat"), "|")
    T.truthy(s:find("Sack of Meat", 1, true), s)
    T.truthy(table.concat(GN.Singulars("Aged Kodos"), "|"):find("Aged Kodo", 1, true))
    T.truthy(table.concat(GN.Singulars("Harpies"), "|"):find("Harpy", 1, true))
    T.eq(#GN.Singulars("Kodo"), 0)
  end,

  ["Name aus dem Quest-Ziel des Spiels"] = function()
    local GN = load()
    T.eq(GN.ObjectiveName("Primitiv getrocknetes Fleisch: 0/6"), "Primitiv getrocknetes Fleisch")
    T.eq(GN.ObjectiveName("Gift: 3 / 10"), "Gift")
    T.eq(GN.ObjectiveName("Sprecht mit Smeed"), nil)
    T.eq(GN.ObjectiveName(nil), nil)
  end,

  -- ohne Questie: ein Beute-Name im Schritt und genau ein Gegenstand im Schritt → eindeutig
  ["Ohne Nachschlagen: einziger Gegenstand des Schritts, nur wenn eindeutig"] = function()
    local GN = load()
    local none = function() return nil end
    local ctx = { items = { "Primitiv getrocknetes Fleisch" }, loot = 1 }
    T.eq(GN.Translate("für |cRXP_LOOT_Crudely Dried Meats|r", none, ctx), "für |cRXP_LOOT_Primitiv getrocknetes Fleisch|r")
    T.eq(GN.Translate("für |cRXP_LOOT_Crudely Dried Meats|r", none, { items = { "A", "B" }, loot = 1 }),
      "für |cRXP_LOOT_Crudely Dried Meats|r", "zwei Gegenstände: nicht raten")
    T.eq(GN.Translate("für |cRXP_LOOT_X|r", none, { items = { "A" }, loot = 2 }), "für |cRXP_LOOT_X|r",
      "zwei Beute-Namen im Schritt")
  end,

  ["Beute-Namen eines Schritts zählen"] = function()
    local GN = load()
    T.eq(GN.LootCount({ "für |cRXP_LOOT_A|r", "auch |cRXP_LOOT_A|r und |cRXP_LOOT_B|r", "nichts" }), 2)
    T.eq(GN.LootCount({}), 0)
  end,

  ["Nur bei nicht englischem Spiel und eingeschaltet"] = function()
    local GN = load()
    T.eq(GN.Active("deDE", nil), true)
    T.eq(GN.Active("deDE", false), false)
    T.eq(GN.Active("enUS", true), false)
    T.eq(GN.Active("enGB", true), false)
    T.eq(GN.Active("frFR", true), true)
  end,

  ["Gegenstände eines Schritts: aus .collect (Spiel) und Quest-Zielen der Art Gegenstand"] = function()
    local GN = load()
    local names = { [5843] = "Primitiv getrocknetes Fleisch" }
    local itemName = function(id) return names[id] end
    local objectives = function(q)
      if q == 7 then return { { type = "item", text = "Primitiv getrocknetes Fleisch: 0/6" }, { type = "monster", text = "Kodo: 0/3" } } end
    end
    local els = {
      { text = "Öffnet |cRXP_PICK_Sacks of Meat|r. Plündert sie für |cRXP_LOOT_Crudely Dried Meats|r" },
      { tag = "complete", questId = 7, obj = 1 }, { tag = "complete", questId = 7, obj = 2 },
      { tag = "collect", id = 5843 },
    }
    local ctx = GN.StepContext(els, itemName, objectives)
    T.eq(#ctx.items, 1, "gleicher Name nur einmal"); T.eq(ctx.items[1], "Primitiv getrocknetes Fleisch")
    T.eq(ctx.loot, 1); T.truthy(not ctx.incomplete)
    -- Gegenstand noch nicht geladen / Quest nicht im Log: nicht raten
    T.eq(GN.StepContext({ { tag = "collect", id = 99 } }, itemName, objectives).incomplete, true)
    T.eq(GN.StepContext({ { tag = "complete", questId = 8, obj = 1 } }, itemName, objectives).incomplete, true)
    local none = function() return nil end
    T.eq(GN.Translate("|cRXP_LOOT_X|r", none, { items = { "A" }, loot = 1, incomplete = true }), "|cRXP_LOOT_X|r")
  end,
}
