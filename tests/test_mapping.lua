local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Adapter/Mapping.lua", ns)
  return ns.Mapping
end

local function fmt(s) return "F:" .. s end

local function deps(extra)
  local d = { formatText = fmt, L = { LOADING = "Lädt …" } }
  for k, v in pairs(extra or {}) do d[k] = v end
  return d
end

-- Schritt "Mikhail" aus dem 32-33-Guide, in der Form nach RestedXPs Parser
local function mikhailStep()
  return { index = 3, elements = {
    { tag = "goto", zone = 1437, x = 10.5, y = 60.2, textOnly = true },
    { tag = "turnin", questId = 1248, text = "Gebt [The Missing Diplomat] ab" },
    { tag = "accept", questId = 1249, text = " " },
    { tag = "target", targets = { "Mikhail" }, textOnly = true },
    { text = "Wartet das RP ab", textOnly = true },
    { text = "Optional: Honigmet kaufen" },
  } }
end

return {
  -- Gegenstände anklickbar (Spec 2026-12-11): Sammel-Zeile trägt ihren Gegenstand
  ["Sammel-Zeile: Gegenstand mit ID und Menge"] = function()
    local M = load()
    local t = M.MapElement({ tag = "collect", id = 21072, qty = 20, itemName = "Smoked Sagefish", text = "x" }, deps())
    T.eq(t.itemId, 21072); T.eq(t.qty, 20); T.eq(#t.items, 1); T.eq(t.items[1].name, "Smoked Sagefish")
    T.eq(M.MapElement({ textOnly = true, text = "x" }, deps()).items, nil)
  end,

  ["TextItemRefs: Symbol-ID und Name dahinter, Farbmarken entfernt"] = function()
    local M = load()
    local refs = M.TextItemRefs("|T134711:0|t[A] und |T133906:0|t[|cRXP_FRIENDLY_B|r] |T132317:0|t Wand")
    T.eq(#refs, 3)
    T.eq(refs[1].icon, 134711); T.eq(refs[1].name, "A")
    T.eq(refs[2].icon, 133906); T.eq(refs[2].name, "B")
    T.eq(refs[3].icon, 132317); T.eq(refs[3].name, nil)
    T.eq(#M.TextItemRefs("|Tinterface/worldmap/chatbubble_64grey.blp:20|tTalk"), 0)
    T.eq(#M.TextItemRefs(nil), 0)
  end,

  -- Review: Eber- und Wolfsfleisch haben im Guide dasselbe Symbol (133970) – der Name hinter dem Symbol entscheidet
  ["Gleiches Symbol: Name entscheidet, sonst beide zur Auswahl"] = function()
    local M = load()
    local out = M.MapStep({ index = 9, ah = "", elements = {
      { textOnly = true, text = "|T133970:0|t[Stringy Wolf Meat]" },
      { textOnly = true, text = "Buy |T133970:0|t[Meat] for cooking" },
      { tag = "collect", id = 769, qty = 10, itemName = "Chunk of Boar Meat", text = "a" },
      { tag = "collect", id = 2672, qty = 10, itemName = "Stringy Wolf Meat", text = "b" },
    } }, deps({ itemIcon = function() return 133970 end }))
    T.eq(#out.tasks[1].items, 1); T.eq(out.tasks[1].items[1].id, 2672)
    T.eq(#out.tasks[2].items, 2, "Name passt zu keinem → beide")
  end,

  -- Spieltest 45-46 Tanaris (Bankier Gimblethorn): „.bankdeposit“ trägt die Gegenstände, die Zeilen darunter sind nur
  -- Text mit Symbol – ohne Zuordnung kein Tooltip. Bank-Gegenstände gehören nicht in die Einkaufsliste (out.items).
  ["Bank-Schritt: Textzeilen mit Symbol bekommen die Gegenstände der Bank-Zeile"] = function()
    local M = load()
    local icons = { [8684] = 133471, [5051] = 134344 }
    local out = M.MapStep({ index = 49, elements = {
      { tag = "bankdeposit", items = { 8684, 5051 }, text = "Pack folgende Items in deine Bank:" },
      { textOnly = true, text = "|T133471:0|t[Fool's Stout Bericht]" },
      { textOnly = true, text = "|T134344:0|t[Roc Gizzard] (Falls ihr welche habt)" },
    } }, deps({ itemIcon = function(id) return icons[id] end }))
    T.eq(out.tasks[2].items[1].id, 8684); T.eq(out.tasks[3].items[1].id, 5051)
    T.eq(#out.items, 0, "nicht in der Einkaufsliste")
  end,

  -- Nutzerwunsch: keine Deutsch-Englisch-Mischung. „[Roc Gizzard]“ im deutschen Guide → Name aus dem Spiel, nur wenn
  -- der Gegenstand eindeutig ist; ohne Namen vom Spiel bleibt RestedXPs Text
  ["Gegenstandsnamen in Klammern aus dem Spiel, nur eindeutig"] = function()
    local M = load()
    local icons = { [8684] = 133471, [5051] = 134344, [769] = 133970, [2672] = 133970 }
    local names = { [8684] = "Bericht über Narrenbräu", [5051] = "Muskelmagen eines Rocs", [769] = "Eberfleisch",
      [2672] = "Zähes Wolfsfleisch" }
    local d = deps({ itemIcon = function(id) return icons[id] end, gameItemName = function(id) return names[id] end })
    local out = M.MapStep({ index = 49, elements = {
      { tag = "bankdeposit", items = { 8684, 5051 }, text = "Pack folgende Items in deine Bank:" },
      { textOnly = true, text = "|T133471:0|t[Fool's Stout Bericht]" },
      { textOnly = true, text = "|T134344:0|t[Roc Gizzard] (Falls ihr welche habt)" },
    } }, d)
    T.eq(out.tasks[2].text, "F:|T133471:0|t[Bericht über Narrenbräu]")
    T.eq(out.tasks[3].text, "F:|T134344:0|t[Muskelmagen eines Rocs] (Falls ihr welche habt)")
    out = M.MapStep({ index = 9, ah = "", elements = {
      { textOnly = true, text = "Buy |T133970:0|t[Meat] for cooking" },
      { tag = "collect", id = 769, qty = 10, text = "a" }, { tag = "collect", id = 2672, qty = 10, text = "b" },
    } }, d)
    T.eq(out.tasks[1].text, "F:Buy |T133970:0|t[Meat] for cooking", "zwei Gegenstände mit dem Symbol: bleibt")
    d.gameItemName = function() return nil end
    out = M.MapStep({ index = 49, elements = {
      { tag = "bankdeposit", items = { 8684 }, text = "x" }, { textOnly = true, text = "|T133471:0|t[Fool's Stout Bericht]" },
    } }, d)
    T.eq(out.tasks[2].text, "F:|T133471:0|t[Fool's Stout Bericht]", "Spiel kennt den Namen noch nicht: bleibt")
  end,

  -- Spieltest Tanaris: „Akzeptiert die Quest Dunemaul Dues“ (englischer Name im deutschen Guide); RestedXPs eigenes
  -- Fenster zeigt „Annehmen [Was die Dünenbrecher stahlen]“ (Einstellung activeStepsV2RenderQuestName)
  ["Annahme/Abgabe mit Questname aus dem Spiel, wenn RestedXP es so zeigt"] = function()
    local M = load()
    local d = deps({ questActionText = function(el)
      if el.tag == "accept" and el.title == "Was die Dünenbrecher stahlen" then return "Annehmen [" .. el.title .. "]" end
    end })
    local t = M.MapElement({ tag = "accept", questId = 7, title = "Was die Dünenbrecher stahlen",
      text = "Akzeptiert die Quest Dunemaul Dues" }, d)
    T.eq(t.text, "Annehmen [Was die Dünenbrecher stahlen]")
    t = M.MapElement({ tag = "turnin", questId = 8, title = "", text = "Gebt die Quest Stoleys Schuld ab" }, d)
    T.eq(t.text, "F:Gebt die Quest Stoleys Schuld ab", "ohne Spielnamen: Guide-Text")
  end,

  -- Nutzerwunsch Gimblethorn: zeigen, ob ich das überhaupt dabeihabe – nicht dabei = abgehakt (grau)
  ["Bank-Schritt: Gegenstand nicht in den Taschen → Zeile abgehakt"] = function()
    local M = load()
    local icons = { [8684] = 133471, [5051] = 134344 }
    local out = M.MapStep({ index = 49, elements = {
      { tag = "bankdeposit", items = { 8684, 5051 }, text = "Pack folgende Items in deine Bank:" },
      { textOnly = true, text = "|T133471:0|t[Fool's Stout Bericht]" },
      { textOnly = true, text = "|T134344:0|t[Roc Gizzard] (Falls ihr welche habt)" },
    } }, deps({ itemIcon = function(id) return icons[id] end, bagCount = function(id) return id == 5051 and 2 or 0 end }))
    T.eq(out.tasks[2].completed, true); T.eq(out.tasks[2].info, false)
    T.eq(out.tasks[3].completed, false, "Roc Gizzard dabei: offen")
  end,

  -- Schritt bei Auktionatorin Jaxon (Human 1-13): zwei .collect, Textzeile mit beiden Symbolen, [Wand] ist eine Gruppe
  ["AH-Schritt: Gegenstände am Schritt, Textzeile über das Symbol, [Zauberstab] bleibt Text"] = function()
    local M = load()
    local icons = { [20744] = 134711, [21072] = 133906 }
    local out = M.MapStep({ index = 5, ah = "", elements = {
      { textOnly = true, text = "|T134711:0|t[Minor Wizard Oil] and |T133906:0|t[Smoked Sagefish]" },
      { textOnly = true, text = "check for |T132317:0|t[Wand] upgrades" },
      { tag = "collect", id = 20744, qty = 1, itemName = "Minor Wizard Oil", text = "a" },
      { tag = "collect", id = 21072, qty = 20, itemName = "Smoked Sagefish", text = "b" },
    } }, deps({ itemIcon = function(id) return icons[id] end }))
    T.eq(out.ah, true); T.eq(#out.items, 2); T.eq(out.items[2].qty, 20)
    T.eq(#out.tasks[1].items, 2); T.eq(out.tasks[1].items[1].id, 20744); T.eq(out.tasks[1].items[2].id, 21072)
    T.eq(out.tasks[2].items, nil)
    T.eq(out.tasks[3].items[1].id, 20744)
  end,

  -- Spieltest 42-44 Schlingendorntal (Bankier Newton Burnside): die Seiten stehen nur als Text im Schritt, ohne
  -- `.collect` und ohne `#ah`. Seite N ist Gegenstand 2724 + N (wie Zygor: Page 1##2725).
  ["Schlingendorntal-Seiten aus dem Text: Gegenstände für die Einkaufsliste und die Kapitelzeilen"] = function()
    local M = load()
    local icons = { [2725] = 134332 }
    local out = M.MapStep({ index = 9, elements = {
      { textOnly = true, text = "Überprüft Eure Bank auf fehlende |T134332:0|t[Grün Hills of Stranglethorn - Pages]" },
      { textOnly = true, text = "|cRXP_WARN_Kapitel.1 erfordert: Seiten 1,4,6,8|r" },
      { textOnly = true, text = "Kapitel.2 erfordert: Seiten 10, 11, 14, 16" },
      { textOnly = true, text = "Kapitel.4 erfordert: Seiten 25,26,27,99" },
      { textOnly = true, text = "Platziert neu gekaufte Seiten in eurer Bank." },
    } }, deps({ itemIcon = function(id) return icons[id] end }))
    local ids = {}
    for _, p in ipairs(out.pages or {}) do ids[#ids + 1] = p.id; T.eq(p.bank, true); T.eq(p.qty, 1) end
    T.eq(table.concat(ids, ","), "2725,2728,2730,2732,2734,2735,2738,2740,2749,2750,2751", "99 gibt es nicht")
    T.eq(#out.items, 0, "keine .collect-Gegenstände dazuerfunden")
    -- Spieltest: in der Liste hieß jede Zeile „Die Grünen Hügel de…“ – Kapitel und Seite mitgeben
    T.eq(out.pages[1].page, 1); T.eq(out.pages[1].chapter, 1)
    T.eq(out.pages[5].page, 10); T.eq(out.pages[5].chapter, 2)
    T.eq(out.pages[11].page, 27); T.eq(out.pages[11].chapter, 4)
    T.eq(#out.tasks[2].items, 4); T.eq(out.tasks[2].items[1].id, 2725)
    T.eq(out.tasks[5].items, nil)
    -- dieselben Zahlen ohne die Seiten im Schritt: nichts
    local other = M.MapStep({ index = 3, elements = { { textOnly = true, text = "Kapitel.1 erfordert: Seiten 1,4" } } },
      deps({ itemIcon = function(id) return icons[id] end }))
    T.eq(other.pages, nil)
  end,

  ["Schritt ohne #ah: ah false; ohne itemIcon keine Textzuordnung"] = function()
    local M = load()
    local out = M.MapStep({ index = 1, elements = {
      { textOnly = true, text = "|T134711:0|t[Oil]" }, { tag = "collect", id = 20744, qty = 1, text = "a" } } }, deps())
    T.eq(out.ah, false); T.eq(out.tasks[1].items, nil); T.eq(out.tasks[2].items[1].id, 20744)
  end,

  -- Spieltest 36-38 Schlingendorntal II Schritt 54: `#loop` mit `.waypoint`, ohne `.goto` → im Fenster fehlten
  -- Zone und Kartenausschnitt. Erster Wegpunkt als Gebiet; location bleibt leer (Pfeil, Danach-Punkte unverändert)
  ["MapStep: Rundweg ohne .goto → erster Wegpunkt als Gebiet"] = function()
    local s = load().MapStep({ index = 54, elements = {
      { tag = "waypoint", zone = 1434, x = 30.1, y = 20.2 },
      { tag = "waypoint", zone = 1434, x = 31, y = 25 },
      { tag = "complete", questId = 97329, text = "Tötet die Trolls" },
    } }, deps())
    T.eq(s.location, nil, "kein .goto → kein Ort für Pfeil und Karte")
    T.eq(s.area and s.area.mapID, 1434); T.eq(s.area and s.area.x, 30.1); T.eq(s.area and s.area.y, 20.2)
  end,

  -- Spieltest Vorschau Schritt 54: RestedXP füllt den Zieltext nur für aktive Schritte → „Lädt …“ blieb für
  -- immer stehen. Stand aus dem Questlog (über RestedXP), erledigt laut Log
  ["MapElement: Ziel ohne Text → Stand aus dem Questlog"] = function()
    local t = load().MapElement({ tag = "complete", questId = 97329, obj = 1, text = " " },
      deps({ questObjective = function(q, o)
        if q == 97329 and o == 1 then return "Primitiver Schlüssel: 1/1", true end
      end }))
    T.eq(t.text, "Primitiver Schlüssel: 1/1"); T.eq(t.loading, nil); T.eq(t.completed, true)
  end,

  ["MapElement: Ziel ohne Text und ohne Questlog-Eintrag → Lädt …"] = function()
    local t = load().MapElement({ tag = "complete", questId = 5, obj = 2, text = " " },
      deps({ questObjective = function() return nil end }))
    T.eq(t.text, "Lädt …"); T.eq(t.loading, true); T.eq(t.completed, false)
  end,

  -- Reddit: „Click here“-Zeilen (RestedXPs .link) liefen mit RestedUI ins Leere – die Adresse kommt mit
  ["MapElement: Link-Zeile behält die Adresse, andere Zeilen nicht"] = function()
    local M = load()
    local t = M.MapElement({ tag = "link", textOnly = true, text = "Click here for a video guide",
      url = "https://www.youtube.com/watch?v=abc" }, deps())
    T.eq(t.url, "https://www.youtube.com/watch?v=abc")
    T.eq(t.info, true)
    T.eq(M.MapElement({ tag = "link", textOnly = true, text = "x", url = "" }, deps()).url, nil)
    T.eq(M.MapElement({ textOnly = true, text = "x", url = "https://x" }, deps()).url, nil, "nur .link")
  end,

  ["MapElement: Ziel mit Text bleibt bei RestedXPs Text"] = function()
    local t = load().MapElement({ tag = "complete", questId = 5, obj = 1, text = "Wölfe 2/8" },
      deps({ questObjective = function() return "anders: 9/9", true end }))
    T.eq(t.text, "F:Wölfe 2/8"); T.eq(t.completed, false)
  end,

  ["MapStep: mit .goto kein Gebiet aus Wegpunkten"] = function()
    local s = load().MapStep({ index = 1, elements = {
      { tag = "waypoint", zone = 1434, x = 30, y = 20 },
      { tag = "goto", zone = 1434, x = 50, y = 60 },
    } }, deps())
    T.eq(s.location.x, 50); T.eq(s.area, nil)
  end,

  -- Spieltest: RestedXPs deutsche Übersetzung schreibt „.zone Duskwood >> Lauf zum Teufelswald“ (Teufelswald =
  -- Felwood) → bei .zone-Schritten den Namen einer falschen Zone durch den der Zielkarte ersetzen
  ["FixZoneName: falsche Zone im Text → Zone des Schritts"] = function()
    local M = load()
    local zones = { "Teufelswald", "Dämmerwald", "Westfall", "Sumpfland" }
    T.eq(M.FixZoneName("Lauf zum Teufelswald", "Dämmerwald", zones), "Lauf zum Dämmerwald")
    T.eq(M.FixZoneName("Lauf zum Dämmerwald", "Dämmerwald", zones), "Lauf zum Dämmerwald", "richtig bleibt")
    T.eq(M.FixZoneName("Lauf nach Norden", "Dämmerwald", zones), "Lauf nach Norden", "ohne Zonennamen bleibt")
    T.eq(M.FixZoneName("Lauf zum Teufelswald", nil, zones), "Lauf zum Teufelswald", "ohne Zielname bleibt")
  end,

  -- Namen im Guide-Text in Spielsprache: Text wird mit dem Schritt-Kontext (Gegenstände) aufbereitet
  ["MapStep: Text bekommt den Kontext des Schritts"] = function()
    local got = {}
    local s = load().MapStep({ index = 1, elements = { { text = "a" }, { text = "b" } } },
      deps({ stepContext = function(step) return { loot = #step.elements } end,
             formatText = function(t, ctx) got[#got + 1] = ctx and ctx.loot; return t end }))
    T.eq(#s.tasks, 2)
    T.eq(got[1], 2); T.eq(got[2], 2)
  end,

  ["MapStep: .zone-Schritt mit falscher Zone im Text"] = function()
    local s = load().MapStep({ index = 1, elements = { { tag = "zone", map = 1431, text = "Lauf zum Teufelswald" } } },
      deps({ formatText = function(t) return t end, mapName = function(id) return id == 1431 and "Dämmerwald" or nil end,
             zoneNames = function() return { "Teufelswald", "Dämmerwald" } end }))
    T.eq(s.tasks[1].text, "Lauf zum Dämmerwald")
  end,

  ["MapStep: Guide-Name bleibt als zweiter Name erhalten (Forever übersetzt nicht jeden NPC)"] = function()
    local de = { ["Captain Garran Mumm"] = "Hauptmann Garran Mumm" }
    local s = load().MapStep({ index = 1, elements = { { tag = "target", targets = { "Captain Garran Mumm", "Mikhail" } } } },
      deps({ creatureName = function(n) return de[n] or n end }))
    T.eq(s.units[1].name, "Hauptmann Garran Mumm"); T.eq(s.units[1].alt, "Captain Garran Mumm")
    T.eq(s.units[2].alt, nil, "gleicher Name: kein zweiter")
  end,

  -- Spieltest (deutsches Spiel): Stern zielte auf „Trackmaster Zherin“ statt „Rennstreckenleiter Zherin“
  -- → „Das könnt Ihr im Moment nicht tun“. Namen wie RestedXPs Zielmakro in Spielsprache.
  ["MapStep: Ziel-Namen und NPC in Spielsprache (RestedXPs Übersetzung)"] = function()
    local de = { ["Trackmaster Zherin"] = "Rennstreckenleiter Zherin", ["Salt Flats Vulture"] = "Salzwüstengeier" }
    local s = load().MapStep({ index = 1, elements = {
      { tag = "target", targets = { "Trackmaster Zherin" } },
      { tag = "mob", mobs = { "Salt Flats Vulture" }, text = "Kill" },
    } }, deps({ creatureName = function(n) return de[n] or n end }))
    T.eq(s.units[1].name, "Rennstreckenleiter Zherin")
    T.eq(s.units[2].name, "Salzwüstengeier")
    T.eq(s.npc.name, "Rennstreckenleiter Zherin")
  end,

  ["MapStep: Übersetzung fehlt oder bricht ab → Name aus dem Guide"] = function()
    local s = load().MapStep({ index = 1, elements = { { tag = "target", targets = { "Mikhail" } } } },
      deps({ creatureName = function() error("kaputt") end }))
    T.eq(s.units[1].name, "Mikhail"); T.eq(s.npc.name, "Mikhail")
    s = load().MapStep({ index = 1, elements = { { tag = "target", targets = { "Mikhail" } } } },
      deps({ creatureName = function() return nil end }))
    T.eq(s.units[1].name, "Mikhail")
  end,

  -- Stern auf dem NPC: alle Namen aus RestedXPs Ziel-Listen (auch Zeilen ohne Text), Freund oder Gegner
  ["MapStep sammelt Ziel-Namen: targets/unitscan freundlich, mobs Gegner"] = function()
    local s = load().MapStep({ index = 5, elements = {
      { tag = "accept", text = "Accept X", questId = 1 },
      { tag = "target", targets = { "Captain Nials", "Captain Nials" } },
      { tag = "mob", mobs = { "Kurier der Verlassenen" }, text = "Kill" },
      { tag = "unitscan", unitscan = { 1234 } },
    } }, deps({ npcName = function(id) return id == 1234 and "Scout" or nil end }))
    T.eq(#s.units, 3, "doppelte Namen nur einmal")
    T.eq(s.units[1].name, "Captain Nials"); T.eq(s.units[1].enemy, false)
    T.eq(s.units[2].name, "Kurier der Verlassenen"); T.eq(s.units[2].enemy, true)
    T.eq(s.units[3].name, "Scout"); T.eq(s.units[3].enemy, false)
  end,

  ["MapStep liefert nur sichtbare Aufgaben in Reihenfolge"] = function()
    local s = load().MapStep(mikhailStep(), deps())
    T.eq(#s.tasks, 4)
    T.eq(s.tasks[1].kind, "turnin")
    T.eq(s.tasks[2].kind, "accept")
    T.eq(s.tasks[3].kind, "note")
    T.eq(s.tasks[4].kind, "note")
    T.eq(s.index, 3)
  end,

  -- Spieltest (32-33 Hillsbrad, Schritt „Head to the Alterac Mountains hill …“): ein Schritt nur aus
  -- „.goto … >> Text“ war leer. Wegpunkte mit Text zeigt RestedXP an – wir auch; ohne Text bleiben sie Marker
  ["goto mit Text ist eine Aufgabe, ohne Text nur Marker"] = function()
    local s = load().MapStep({ index = 32, elements = {
      { tag = "goto", zone = 1416, x = 30, y = 40, radius = 50,
        text = "Head to the Alterac Mountains hill located furthest west" },
    } }, deps())
    T.eq(#s.tasks, 1)
    T.eq(s.tasks[1].kind, "goto")
    T.eq(s.tasks[1].text, "F:Head to the Alterac Mountains hill located furthest west")
    T.eq(s.location.mapID, 1416)
    local m = load().MapStep({ index = 1, elements = { { tag = "goto", zone = 1437, x = 1, y = 2, textOnly = true } } },
      deps())
    T.eq(#m.tasks, 0, "Wegpunkt ohne Text bleibt unsichtbar")
  end,

  -- Spieltest: Schwert fürs Töten, Tasche fürs Plündern, Hand fürs Anklicken. „.complete“ nennt die
  -- Zielart nicht selbst – RestedXPs Questziele (type monster/item/object) entscheiden; kind bleibt
  -- „complete“ (Quest-Check und Fundgebiete hängen daran), nur das Anzeige-Symbol ändert sich
  ["complete: Anzeige-Symbol nach Zielart, kind bleibt"] = function()
    local types = { [1] = "monster", [2] = "item", [3] = "object", [4] = "event" }
    local d = deps({ objectiveType = function(questId, obj) return questId == 505 and types[obj] or nil end })
    local function icon(obj)
      local t = load().MapElement({ tag = "complete", questId = 505, obj = obj, text = "x" }, d)
      return t.kind, t.icon
    end
    local k1, i1 = icon(1); T.eq(k1, "complete"); T.eq(i1, "kill")
    T.eq(select(2, icon(2)), "collect")
    T.eq(select(2, icon(3)), "interact")
    T.eq(select(2, icon(4)), nil, "andere Arten: Symbol der Art")
    T.eq(load().MapElement({ tag = "turnin", questId = 505, text = "x" }, d).icon, nil)
  end,

  ["Aufgabentext wird über formatText aufbereitet, questId übernommen"] = function()
    local s = load().MapStep(mikhailStep(), deps())
    T.eq(s.tasks[1].text, "F:Gebt [The Missing Diplomat] ab")
    T.eq(s.tasks[1].questId, 1248)
  end,

  ["noch nicht geladener Text zeigt LOADING"] = function()
    local s = load().MapStep(mikhailStep(), deps())
    T.eq(s.tasks[2].text, "Lädt …")
    local t = load().MapElement({ tag = "accept", questId = 5 }, deps())
    T.eq(t.text, "Lädt …")
    T.eq(t.loading, true, "markiert: Kartentipps lassen den Platzhalter weg")
    T.eq(s.tasks[1].loading, nil)
  end,

  ["nur manuelle Ziele sind umschaltbar"] = function()
    local s = load().MapStep(mikhailStep(), deps())
    T.eq(s.tasks[4].canToggle, true)
    T.eq(s.tasks[3].canToggle, false)
    T.eq(s.tasks[1].canToggle, false)
  end,

  ["ref zeigt auf das Original-Element"] = function()
    local step = mikhailStep()
    local s = load().MapStep(step, deps())
    T.eq(s.tasks[1].ref, step.elements[2])
  end,

  ["NPC aus targets als Name"] = function()
    local s = load().MapStep(mikhailStep(), deps())
    T.eq(s.npc.name, "Mikhail")
    T.eq(s.npc.id, nil)
  end,

  -- Teil 7: ohne Questie – NPC-Nummer zum Namen aus dem selbst Gelernten
  ["NPC aus target-Namen bekommt gelernte Nummer"] = function()
    local step = { index = 1, elements = { { tag = "target", targets = { "Vincent Hyal" }, text = "Talk", textOnly = true },
                                         { text = "Sprecht mit Vincent" } } }
    local s = load().MapStep(step, deps({ npcIdByName = function(n) return n == "Vincent Hyal" and 5082 or nil end }))
    T.eq(s.npc.name, "Vincent Hyal"); T.eq(s.npc.id, 5082)
  end,

  ["NPC aus numerischem target als id, Name über npcName"] = function()
    local step = { index = 1, elements = { { tag = "target", targets = { "1234" }, textOnly = true } } }
    local s = load().MapStep(step, deps())
    T.eq(s.npc.id, 1234)
    T.eq(s.npc.name, nil)
    local s2 = load().MapStep(step, deps({ npcName = function(id) return id == 1234 and "Bob" or nil end }))
    T.eq(s2.npc.name, "Bob")
  end,

  ["NPC auch aus mobs und unitscan"] = function()
    local s = load().MapStep({ index = 1, elements = { { tag = "mob", mobs = { "Slim" }, textOnly = true } } }, deps())
    T.eq(s.npc.name, "Slim")
    local s2 = load().MapStep({ index = 1, elements = { { tag = "unitscan", unitscan = { "Rare" }, textOnly = true } } }, deps())
    T.eq(s2.npc.name, "Rare")
  end,

  ["location aus erstem goto mit zone"] = function()
    local s = load().MapStep(mikhailStep(), deps())
    T.eq(s.location.mapID, 1437)
    T.eq(s.location.x, 10.5)
    T.eq(s.location.y, 60.2)
  end,

  ["skip und completed werden übernommen"] = function()
    local m = load()
    T.eq(m.MapElement({ tag = "turnin", text = "a", skip = true }, deps()).skipped, true)
    T.eq(m.MapElement({ tag = "turnin", text = "a", completed = true }, deps()).completed, true)
    T.eq(m.MapElement({ tag = "turnin", text = "a" }, deps()).completed, false)
  end,

  -- RestedXP-Farmschritt „.reputation 92,friendly“ (functions.lua reputation): Rufziel für ns.RepCheck
  ["Farmschritt .reputation trägt sein Rufziel"] = function()
    local m = load()
    local t = m.MapElement({ tag = "reputation", faction = 92, standing = 5, repValue = 0, operator = true,
      text = "Farme bis Freundlich bei Gelkisklan" }, deps())
    T.eq(t.repGoal.faction, 92); T.eq(t.repGoal.standing, 5); T.eq(t.repGoal.value, 0)
    T.eq(t.repGoal.below, false)
    T.eq(m.MapElement({ tag = "reputation", faction = 92, standing = 5, operator = false, text = "x" }, deps())
      .repGoal.below, true)
    T.eq(m.MapElement({ tag = "turnin", questId = 1, text = "x" }, deps()).repGoal, nil)
  end,

  -- RestedXP-Farmschritt „.xp 37+57500“ (functions.lua xp): XP-Ziel für ns.XPGoal; Bedingungen (überspringen,
  -- springen, „unter Stufe“) sind keine Ziele
  ["Farmschritt .xp trägt sein XP-Ziel, Bedingungen nicht"] = function()
    local m = load()
    local t = m.MapElement({ tag = "xp", level = 37, xp = 57500, text = "Farmt bis 57500 in Stufe 37" }, deps())
    T.eq(t.xpGoal.level, 37); T.eq(t.xpGoal.xp, 57500)
    T.eq(m.MapElement({ tag = "xp", level = 10, xp = 0, text = "x" }, deps()).xpGoal.xp, 0)
    T.eq(m.MapElement({ tag = "xp", level = 10, xp = 0, skipstep = 1, text = "x" }, deps()).xpGoal, nil)
    T.eq(m.MapElement({ tag = "xp", level = 10, xp = 0, ref = "a", text = "x" }, deps()).xpGoal, nil)
    T.eq(m.MapElement({ tag = "xp", level = 10, xp = 0, reverseLogic = true, text = "x" }, deps()).xpGoal, nil)
    T.eq(m.MapElement({ tag = "turnin", questId = 1, text = "x" }, deps()).xpGoal, nil)
  end,

  ["TaskKind bildet Tags ab"] = function()
    local m = load()
    T.eq(m.TaskKind(nil), "note")
    T.eq(m.TaskKind("unknownTag"), "note")
    T.eq(m.TaskKind("mob"), "kill")
    T.eq(m.TaskKind("buy"), "collect")
    T.eq(m.TaskKind("unitscan"), "talk")
    T.eq(m.TaskKind("hs"), "hearth")
    T.eq(m.TaskKind("trainer"), "train")
  end,

  ["target mit eigenem Text bleibt sichtbar"] = function()
    local t = load().MapElement({ tag = "target", targets = { "X" }, text = "Sprich mit X" }, deps())
    T.eq(t.hidden, false)
    T.eq(t.kind, "talk")
  end,

  ["Element ohne Text (z. B. isOnQuest) ist unsichtbar statt Lädt"] = function()
    local m = load()
    local t = m.MapElement({ tag = "isOnQuest" }, deps())
    T.eq(t.hidden, true)
    local s = m.MapStep({ index = 1, elements = { { tag = "isOnQuest" }, { tag = "xp", level = 10 },
                                                  { tag = "turnin", questId = 1, text = "Abgeben" } } }, deps())
    T.eq(#s.tasks, 1)
    T.eq(s.tasks[1].kind, "turnin")
  end,

  ["leerer String gilt als noch nicht geladen"] = function()
    T.eq(load().MapElement({ tag = "accept", text = "" }, deps()).text, "Lädt …")
  end,

  ["textOnly-Anweisungen gelten nie als erledigt"] = function()
    local t = load().MapElement({ text = ">> Sprich mit Kaltunk", textOnly = true, completed = true }, deps())
    T.eq(t.completed, false)
    T.eq(t.info, true)
    T.eq(t.hidden, false)
  end,

  ["leerer Schritt ergibt leere Aufgaben ohne Fehler"] = function()
    local s = load().MapStep({ index = 7, elements = {} }, deps())
    T.eq(#s.tasks, 0)
    T.eq(s.npc, nil)
    T.eq(s.location, nil)
    local s2 = load().MapStep({ index = 8 }, deps())
    T.eq(#s2.tasks, 0)
  end,

  ["Schrittfelder title, completed, sticky"] = function()
    local s = load().MapStep({ index = 2, title = "T", completed = true, sticky = "", elements = {} }, deps())
    T.eq(s.title, "T")
    T.eq(s.completed, true)
    T.eq(s.sticky, true)
  end,

  ["optional aus skipIfMissing"] = function()
    local M = load()
    T.eq(M.MapElement({ tag = "turnin", questId = 1301, text = "x", skipIfMissing = true }, deps()).optional, true)
    T.eq(M.MapElement({ tag = "turnin", questId = 1301, text = "x" }, deps()).optional, false)
  end,

  ["Porträt über Questie, wenn der Name passt"] = function()
    local seen
    local s = load().MapStep(mikhailStep(), deps({ npcResolver = function(task)
      seen = task.kind
      return 466, "Mikhail"
    end }))
    T.eq(s.npc.id, 466)
    T.eq(s.npc.name, "Mikhail")
    T.eq(seen, "turnin", "Abgabe vor Annahme gefragt")
  end,

  ["falscher Questie-Name: kein Modell, RestedXP-Name bleibt"] = function()
    local s = load().MapStep(mikhailStep(), deps({ npcResolver = function() return 9, "Jemand anderes" end }))
    T.eq(s.npc.id, nil)
    T.eq(s.npc.name, "Mikhail")
  end,

  ["ohne RestedXP-Namen übernimmt der Schritt Questies NPC"] = function()
    local step = { index = 1, elements = { { tag = "accept", questId = 1301, text = "James Hyal annehmen" } } }
    local s = load().MapStep(step, deps({ npcResolver = function() return 1001, "Connor Rivers" end }))
    T.eq(s.npc.id, 1001)
    T.eq(s.npc.name, "Connor Rivers")
  end,
  -- Teil 6: RestedXPs Symbol am Textanfang bestimmt die Art und wird entfernt
  ["IconKind erkennt RestedXP-Symbol am Anfang und entfernt es"] = function()
    local M = load()
    local k, t = M.IconKind("|TInterface/GossipFrame/GossipGossipIcon:0|t Talk to |cFF00FF25Vincent Hyal|r")
    T.eq(k, "talk"); T.eq(t, "Talk to |cFF00FF25Vincent Hyal|r")
    k, t = M.IconKind("|TInterface/GossipFrame/AvailableQuestIcon:0|tAnnehmen")
    T.eq(k, "accept"); T.eq(t, "Annehmen")
    k = M.IconKind("|TInterface/MINIMAP/TRACKING/Innkeeper:0|t Set your Hearthstone")
    T.eq(k, "hearth")
    k = M.IconKind("|TInterface/AddOns/RXPGuides/Textures/fp:0|t Get the flight path")
    T.eq(k, "fly")
  end,

  -- Review Teil 6: echte Zeilen aus „RXPReloaded Vanilla“ (31 576× Sprechblase, 224× Interagieren)
  ["IconKind erkennt die Symbole der echten Guides (kleingeschrieben, .blp, Größe)"] = function()
    local M = load()
    local k, t = M.IconKind("|Tinterface/worldmap/chatbubble_64grey.blp:20|tTalk to |cFF00FF25Vincent Hyal|r")
    T.eq(k, "talk"); T.eq(t, "Talk to |cFF00FF25Vincent Hyal|r")
    k, t = M.IconKind("|TInterface/cursor/crosshair/interact.blp:20|tClick on the |cRXP_PICK_Wanted Poster|r")
    T.eq(k, "interact"); T.eq(t, "Click on the |cRXP_PICK_Wanted Poster|r")
    -- Gegenstand am Anfang bleibt stehen
    local s = "|TInterface/Icons/INV_Misc_Book_08:0|t Read the book"
    k, t = M.IconKind(s)
    T.eq(k, nil); T.eq(t, s)
  end,

  ["IconKind lässt Gegenstands- und unbekannte Symbole stehen"] = function()
    local M = load()
    local s = "Use the |T134943:0|t[Assassin's Contract]"
    local k, t = M.IconKind(s)
    T.eq(k, nil); T.eq(t, s)
    s = "|TInterface/Icons/INV_Misc_Bag_08:0|t Something"
    k, t = M.IconKind(s)
    T.eq(k, nil); T.eq(t, s)
    T.eq((M.IconKind(nil)), nil)
  end,

  ["MapElement: Textzeile mit Gossip-Symbol wird talk ohne Doppel-Symbol"] = function()
    local d = deps(); d.formatText = function(s) return s end
    local e = load().MapElement({ text = "|TInterface/GossipFrame/GossipGossipIcon:0|t Talk to X", textOnly = true }, d)
    T.eq(e.kind, "talk"); T.eq(e.text, "Talk to X")
    -- eigene Art des Elements gewinnt, Symbol fällt trotzdem weg
    e = load().MapElement({ tag = "accept", questId = 1, text = "|TInterface/GossipFrame/AvailableQuestIcon:0|t Accept Y" }, d)
    T.eq(e.kind, "accept"); T.eq(e.text, "Accept Y")
  end,

  ["Porträt: Questie-Name passt zum Guide-Namen, wenn die Übersetzung abweicht"] = function()
    local de = { ["Prospector Stormpike"] = "Ausgrabungsleiter Sturmlanze" }
    local step = { index = 1, elements = {
      { tag = "turnin", questId = 514, text = "Gebt die Quest Brief an Stormpike ab" },
      { tag = "target", targets = { "Prospector Stormpike" }, textOnly = true },
    } }
    local s = load().MapStep(step, deps({ creatureName = function(n) return de[n] or n end,
      npcResolver = function() return 1356, "Prospector Stormpike" end }))
    T.eq(s.npc.id, 1356)
    T.eq(s.npc.name, "Ausgrabungsleiter Sturmlanze")
    T.eq(s.npc.alt, "Prospector Stormpike")
  end,

  -- Punkt 2: Totenkopf braucht die Nummer des Gegners – aus Questies Gegnern der Quest, passend zum Guide-Namen
  ["Gegner bekommen ihre Nummer über die Quest (Questie), passend zum Guide-Namen"] = function()
    local de = { ["Dark Iron Wolf"] = "Dunkeleisenwolf" }
    local step = { index = 1, elements = {
      { tag = "complete", questId = 77, obj = 1, text = "Töte Wölfe" },
      { tag = "mob", mobs = { "Dark Iron Wolf", "Somebody Else" }, text = "x" },
    } }
    local s = load().MapStep(step, deps({ creatureName = function(n) return de[n] or n end,
      questCreatures = function(q) return q == 77 and { { id = 2534, name = "Dark Iron Wolf" } } or {} end }))
    T.eq(s.units[1].name, "Dunkeleisenwolf"); T.eq(s.units[1].id, 2534)
    T.eq(s.units[2].id, nil)
  end,

  -- Punkt 3: ohne Questie gelernt wird unter dem Spielnamen; Forever lässt viele Namen englisch wie im Guide
  ["ohne Questie: gelernte Nummer auch über den Guide-Namen"] = function()
    local de = { ["Captain Garran Mumm"] = "Hauptmann Garran Mumm" }
    local learned = { ["Captain Garran Mumm"] = 8962 }
    local s = load().MapStep({ index = 1, elements = {
      { tag = "turnin", questId = 5, text = "x" },
      { tag = "target", targets = { "Captain Garran Mumm" } },
    } }, deps({ creatureName = function(n) return de[n] or n end, npcIdByName = function(n) return learned[n] end }))
    T.eq(s.npc.id, 8962)
    T.eq(s.units[1].id, 8962)
  end,

  -- Flug-Schritt ohne Quest: Nummer über den Guide-Namen (QuestieDB-Namenssuche), nicht RestedXPs Übersetzung
  ["NPC ohne Quest: Nummer über den Guide-Namen nach der Quest-Zuordnung"] = function()
    local de = { ["Caylais Moonfeather"] = "Teldira Mondfeder" }
    local byName = { ["Caylais Moonfeather"] = 3841 }
    local asked = {}
    local s = load().MapStep({ index = 1, elements = {
      { tag = "fly", text = "Fliegt nach Desolace" },
      { tag = "target", targets = { "Caylais Moonfeather" } },
    } }, deps({ creatureName = function(n) return de[n] or n end,
      npcIdByName = function(n) asked[#asked + 1] = n; return byName[n] end }))
    T.eq(s.npc.id, 3841)
    T.eq(asked[1], "Caylais Moonfeather", "Guide-Name zuerst")
  end,

  ["Quest-Zuordnung (Questie) hat Vorrang vor der Namenssuche"] = function()
    local s = load().MapStep(mikhailStep(), deps({
      npcIdByName = function() return 999 end,
      npcResolver = function() return 466, "Mikhail" end }))
    T.eq(s.npc.id, 466)
  end,

  -- QuestieDB übersetzt Namen im deutschen Spiel: der Index kennt dann „Caylais Mondfeder“ (wie im Schritt-Text),
  -- weder den Guide-Namen noch RestedXPs Retail-Übersetzung
  ["NPC ohne Quest: Name aus dem Schritt-Text als dritter Suchbegriff, nur wenn eindeutig"] = function()
    local de = { ["Caylais Moonfeather"] = "Teldira Mondfeder" }
    local byName = { ["Caylais Mondfeder"] = 3841 }
    local function step(text)
      return { index = 1, elements = {
        { tag = "fly", text = text },
        { tag = "target", targets = { "Caylais Moonfeather" } },
      } }
    end
    local d = deps({ creatureName = function(n) return de[n] or n end, npcIdByName = function(n) return byName[n] end })
    local s = load().MapStep(step("Sprich mit |cRXP_FRIENDLY_Caylais Mondfeder|r"), d)
    T.eq(s.npc.id, 3841)
    s = load().MapStep(step("Sprich mit |cRXP_FRIENDLY_Caylais Mondfeder|r und |cRXP_FRIENDLY_Thundris Windwirker|r"), d)
    T.eq(s.npc.id, nil, "zwei Namen im Text: nicht raten")
  end,
}
