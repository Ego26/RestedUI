-- Fake-LibQuestieDB mit Quest 100 (töte NPC 10), Quest 200 (sammle Item 30 von NPC 20)
local function fakeDB(opts)
  opts = opts or {}
  local quests = {
    [100] = { objectives = { [1] = { { 10 } } } },
    [200] = { objectives = { [3] = { { 30 } } } },
  }
  local npcs = {
    [10] = { name = "Tapoke Jahn", subName = "Gastwirt", spawns = { [11] = { { 40, 50 }, { 41, 51 }, { -1, -1 } }, [12] = { { 5, 5 } } } },
    [20] = { name = "Murloc", spawns = { [11] = { { 60, 70 } } } },
  }
  if opts.many then
    local list = {}
    for i = 1, 200 do list[i] = { i / 3, i / 3 } end
    npcs[10].spawns[11] = list
  end
  local items = { [30] = { npcDrops = { 20 } } }
  return {
    Quest = { Get = function(id, key) return quests[id] and quests[id][key] end },
    Npc = { Get = function(id, key) return npcs[id] and npcs[id][key] end },
    Item = { Get = function(id, key) return items[id] and items[id][key] end },
    Object = { Get = function() return nil end },
  }
end

local function load(db)
  _G.LibQuestieDB = db
  -- AreaId 11 → UiMap 1437, 12 → 1424 (wie Questies ZoneDB)
  _G.QuestieLoader = db and {
    ImportModule = function(_, name)
      if name == "ZoneDB" then
        return { GetUiMapIdByAreaId = function(_, area) return ({ [11] = 1437, [12] = 1424 })[area] end }
      end
      return {}
    end,
  } or nil
  local ns = {}
  T.loadAddonFile("RestedUI/Adapter/Questie.lua", ns)
  return ns.QuestieData
end

local function teardown() _G.LibQuestieDB, _G.QuestieLoader = nil, nil end

-- Händler, Lehrer, Gastwirte („Bevor du gehst“): englische Titel aus den Rohdaten, Namen übersetzt
local function serviceDB()
  local npcs = {
    [1] = { name = "Christi", npcFlags = 16384 + 4, friendlyToFaction = "A", spawns = { [11] = { { 66, 6 } } } },
    [2] = { name = "Bael", npcFlags = 16, subName = "Kriegerlehrer", raw = "Warrior Trainer", friendlyToFaction = "A",
            spawns = { [11] = { { 60, 7 } }, [12] = { { 1, 1 } } } },
    [3] = { name = "Murloc", npcFlags = 0, spawns = { [11] = { { 50, 50 } } } },
    [4] = { name = "Weit weg", npcFlags = 128, spawns = { [12] = { { 20, 20 } } } },
    -- Spieltest Desolace: „Superverkaufomat 680“ läuft durchs Gebiet, am Fundort stand niemand
    [5] = { name = "Wanderhändler", npcFlags = 4, spawns = { [11] = { { 40, 40 } } },
            waypoints = { [11] = { { { 40, 40 }, { 45, 52 }, { 60, 70 } } } } },
    [6] = { name = "Steher", npcFlags = 4, spawns = { [11] = { { 30, 30 } } },
            waypoints = { [11] = { { { 30, 30 }, { 30.4, 30.2 } } } } },
    [7] = { name = "Runde", npcFlags = 0, spawns = { [11] = { { 10, 10 } } },
            waypoints = { [11] = { { { 10, 10 }, { 12, 10 } }, { { 10, 10 }, { 20, 10 }, { 20, 20 }, { 10.1, 10.1 } } } } },
  }
  local db = fakeDB()
  db.Npc = {
    Get = function(id, key) return npcs[id] and npcs[id][key] end,
    GetRaw = function(id, key)
      local n = npcs[id]
      if not n then return nil end
      if key == "subName" then return n.raw end
      return n[key]
    end,
    GetAllIds = function() return { 1, 2, 3, 4, 5, 6 } end,
  }
  return db
end

return {
  ["Dienst-NPCs: Verzeichnis in Häppchen, je Karte mit Fundort, Kennung, Fraktion, englischem Titel"] = function()
    local Q = load(serviceDB())
    local oldTimer = _G.C_Timer
    local queued = {}
    _G.C_Timer = { After = function(_, fn) queued[#queued + 1] = fn end }
    local ok, err = pcall(function()
      T.eq(Q:ServiceNpcs(1437), nil, "noch nicht gebaut")
      Q:StartServiceIndex()
      while #queued > 0 do table.remove(queued, 1)() end
      local list = Q:ServiceNpcs(1437)
      T.eq(#list, 4, "Murloc ohne Dienst, Gastwirt auf anderer Karte")
      table.sort(list, function(a, b) return a.id < b.id end)
      T.eq(list[3].name, "Wanderhändler"); T.eq(list[3].wanders, true, "läuft herum: mit Laufweg anbieten")
      T.eq(list[4].name, "Steher"); T.eq(list[4].wanders, nil, "kleines Hin und Her zählt als fester Platz")
      T.eq(list[1].name, "Christi"); T.eq(list[1].flags, 16388); T.eq(list[1].faction, "A")
      T.near(list[1].x, 0.66); T.near(list[1].y, 0.06)
      T.eq(list[2].sub, "Warrior Trainer", "englisch, damit die Klasse erkennbar ist")
      T.eq(#Q:ServiceNpcs(1424), 2)
      T.eq(Q.Wanders(nil), false)
      T.eq(Q.Wanders({ [11] = { { 10, 10 }, { 10, 40 } } }), true, "Punkte direkt unter der Zone")
    end)
    _G.C_Timer = oldTimer
    teardown()
    T.truthy(ok, tostring(err))
  end,

  -- Nutzerwunsch: Laufwege herumlaufender NPCs zeigen (Händler, Quest-NPCs)
  ["Laufweg: nur bei Herumläufern, längster Pfad in Weltkoordinaten, Runde erkannt"] = function()
    local Q = load(serviceDB())
    local toWorld = function(map, x, y)
      return map == 1437 and { wx = x * 1000, wy = y * 1000, instance = 1 } or nil
    end
    local ok, err = pcall(function()
      T.eq(Q:NpcRoute(1, toWorld), nil, "steht fest")
      T.eq(Q:NpcRoute(6, toWorld), nil, "kleines Hin und Her")
      local r = Q:NpcRoute(5, toWorld)
      T.eq(r.id, 5); T.eq(r.instance, 1); T.eq(#r.points, 3)
      T.near(r.points[2].wx, 450); T.near(r.points[2].wy, 520)
      T.eq(r.closed, false)
      local loop = Q:NpcRoute(7, toWorld)
      T.eq(#loop.points, 4, "längster Pfad")
      T.eq(loop.closed, true, "Ende trifft den Anfang")
    end)
    teardown()
    T.truthy(ok, tostring(err))
  end,

  ["ohne LibQuestieDB nicht verfügbar, leere Liste, kein Fehler"] = function()
    local Q = load(nil)
    T.eq(Q:IsAvailable(), false)
    T.eq(#Q:GetAreaPoints({ kind = "kill", questId = 100 }, 1437), 0)
    T.eq(Q:GetNpcName(10), nil)
    teardown()
  end,

  ["Töten-Ziel liefert Fundorte der Karte (0-1), Instanzpunkte verworfen"] = function()
    local Q = load(fakeDB())
    local pts = Q:GetAreaPoints({ kind = "complete", questId = 100 }, 1437)
    T.eq(#pts, 2)
    T.near(pts[1].x, 0.40); T.near(pts[1].y, 0.50)
    T.eq(#Q:GetAreaPoints({ kind = "complete", questId = 100 }, 1424), 1)
    teardown()
  end,

  -- Performance: Fundorte ändern sich nie; Fenster und Karte fragen sie bei jeder Aktualisierung ab
  ["Fundorte je Quest und Karte nur einmal aus Questie gelesen"] = function()
    local d = fakeDB()
    local reads, get = 0, d.Quest.Get
    d.Quest.Get = function(...) reads = reads + 1; return get(...) end
    local Q = load(d)
    local a = Q:GetAreaPoints({ kind = "complete", questId = 100 }, 1437)
    local b = Q:GetAreaPoints({ kind = "kill", questId = 100 }, 1437)
    T.eq(reads, 1); T.eq(#b, #a)
    T.eq(#Q:GetAreaPoints({ kind = "complete", questId = 100 }, 1424), 1, "andere Karte eigener Eintrag")
    T.eq(reads, 2)
    teardown()
  end,

  ["Sammel-Ziel über npcDrops"] = function()
    local Q = load(fakeDB())
    local pts = Q:GetAreaPoints({ kind = "collect", questId = 200 }, 1437)
    T.eq(#pts, 1)
    T.near(pts[1].x, 0.60)
    teardown()
  end,

  ["andere Aufgabentypen und fehlende Quest liefern nichts"] = function()
    local Q = load(fakeDB())
    T.eq(#Q:GetAreaPoints({ kind = "talk", questId = 100 }, 1437), 0)
    T.eq(#Q:GetAreaPoints({ kind = "kill", questId = 999 }, 1437), 0)
    T.eq(#Q:GetAreaPoints({ kind = "kill" }, 1437), 0)
    teardown()
  end,

  ["mehr als 80 Punkte werden gleichmäßig ausgedünnt"] = function()
    local Q = load(fakeDB({ many = true }))
    local pts = Q:GetAreaPoints({ kind = "kill", questId = 100 }, 1437)
    T.eq(#pts, 80)
    teardown()
  end,

  ["NPC-Name"] = function()
    local Q = load(fakeDB())
    T.eq(Q:GetNpcName(10), "Tapoke Jahn")
    T.eq(Q:GetNpcName(999), nil)
    -- Titel unter dem Namen (z. B. „Gastwirt“) – sagt wie Zygor, wo man sucht
    T.eq(Q:GetNpcSubName(10), "Gastwirt")
    T.eq(Q:GetNpcSubName(20), nil)
    teardown()
  end,

  ["Quest mit NPC-Starter, Ort, Vorquests und XP"] = function()
    local db = fakeDB()
    db.Quest.Get = function(id, key)
      local q = ({
        [1301] = { name = "James Hyal", questLevel = 30, startedBy = { [1] = { 10 } },
                   preQuestSingle = { 1300 }, preQuestGroup = { 1299, 1298 } },
      })[id]
      return q and q[key]
    end
    db.Support = { Get = function(name)
      if name == "QuestXP" then return { db = { [1301] = { 30, 2450 } } } end
    end }
    local Q = load(db)
    local q = Q:GetQuest(1301)
    T.eq(q.id, 1301); T.eq(q.name, "James Hyal"); T.eq(q.level, 30); T.eq(q.xp, 2450)
    T.eq(q.preSingle[1], 1300); T.eq(#q.preGroup, 2)
    T.eq(#q.starters, 1)
    local s = q.starters[1]
    T.eq(s.kind, "npc"); T.eq(s.id, 10); T.eq(s.name, "Tapoke Jahn")
    T.eq(s.uiMap, 1437); T.near(s.x, 0.40); T.near(s.y, 0.50)
    T.eq(q.objectives, 0, "James Hyal: nur überbringen")
    teardown()
  end,

  -- Wartekarte: wo man die Vorquest abgibt
  ["Abgabe-NPC und -Objekt mit Ort (finishedBy)"] = function()
    local db = fakeDB()
    db.Quest.Get = function(id, key)
      local q = ({ [6] = { name = "Q6", startedBy = {}, finishedBy = { [1] = { 10 }, [2] = { 77 } } } })[id]
      return q and q[key]
    end
    db.Object.Get = function(id, key)
      local o = ({ [77] = { name = "Kiste", spawns = { [12] = { { 20, 30 } } } } })[id]
      return o and o[key]
    end
    local Q = load(db)
    local q = Q:GetQuest(6)
    T.eq(#q.finishers, 2)
    T.eq(q.finishers[1].kind, "npc"); T.eq(q.finishers[1].id, 10); T.eq(q.finishers[1].name, "Tapoke Jahn")
    T.eq(q.finishers[1].uiMap, 1437); T.near(q.finishers[1].x, 0.40)
    T.eq(q.finishers[2].kind, "object"); T.eq(q.finishers[2].name, "Kiste"); T.eq(q.finishers[2].uiMap, 1424)
    T.eq(#q.starters, 0)
    teardown()
  end,

  ["Objekt-Starter und Item-Starter ohne Ort"] = function()
    local db = fakeDB()
    db.Quest.Get = function(id, key)
      local q = ({ [5] = { name = "Q5", startedBy = { [2] = { 77 }, [3] = { 88 } } } })[id]
      return q and q[key]
    end
    db.Object.Get = function(id, key)
      local o = ({ [77] = { name = "Steckbrief", spawns = { [12] = { { 20, 30 } } } } })[id]
      return o and o[key]
    end
    db.Item.Get = function(id, key) return id == 88 and key == "name" and "Brief" or nil end
    local Q = load(db)
    local q = Q:GetQuest(5)
    T.eq(#q.starters, 2)
    T.eq(q.starters[1].kind, "object"); T.eq(q.starters[1].uiMap, 1424); T.eq(q.starters[1].name, "Steckbrief")
    T.eq(q.starters[2].kind, "item"); T.eq(q.starters[2].uiMap, nil); T.eq(q.starters[2].name, "Brief")
    T.eq(q.xp, nil)
    teardown()
  end,

  ["unbekannte Quest nil, ohne Questie nil"] = function()
    local Q = load(fakeDB())
    T.eq(Q:GetQuest(999999), nil)
    teardown()
    Q = load(nil)
    T.eq(Q:GetQuest(1), nil)
    T.eq(Q:GetQuestXP(1), nil)
    teardown()
  end,

  -- Spieltest/Wowhead: 1301 „James Hyal“ ist nur ein optionaler Hinweis auf 1302 (Brotkrumen-Quest)
  ["Brotkrumen-Quest: breadcrumbFor in Quest und Vorquest-Abfrage"] = function()
    local db = fakeDB()
    db.Quest.Get = function(id, key)
      local q = ({ [1301] = { name = "James Hyal", breadcrumbForQuestId = 1302 },
                   [1302] = { name = "James Hyal" } })[id]
      return q and q[key]
    end
    local Q = load(db)
    T.eq(Q:GetQuest(1301).breadcrumbFor, 1302)
    T.eq(Q:GetPrereqs(1301).breadcrumbFor, 1302)
    T.eq(Q:GetQuest(1302).breadcrumbFor, nil)
    teardown()
  end,

  -- Spieltest Uthek die Weise: „Seltsame Allianz“ (1382) braucht Gelkisklan Freundlich zum Abgeben
  ["Ruf: Ruf-Ziel und Ruf-Voraussetzung einer Quest"] = function()
    local db = fakeDB()
    db.Quest.Get = function(id, key)
      local q = ({ [1382] = { name = "Strange Alliance", objectives = { [4] = { 92, 3000 } } },
                   [7] = { name = "Cenarion", requiredMinRep = { 609, 9000 } },
                   [600] = { name = "Booty", requiredMaxRep = { 21, 3000 } } })[id]
      return q and q[key]
    end
    local Q = load(db)
    T.eq(Q:GetQuest(1382).repObjective[1], 92)
    T.eq(Q:GetQuest(1382).repObjective[2], 3000)
    T.eq(Q:GetQuest(1382).minRep, nil)
    T.eq(Q:GetQuest(7).minRep[2], 9000)
    T.eq(Q:GetQuest(600).maxRep[1], 21, "Annahme nur bis zu einer Stufe")
    T.eq(Q:GetQuest(7).maxRep, nil)
    teardown()
  end,

  ["IsAreaTask: nur Töten/Erledigen/Sammeln mit Quest"] = function()
    local Q = load(fakeDB())
    T.eq(Q:IsAreaTask({ kind = "complete", questId = 5 }), true)
    T.eq(Q:IsAreaTask({ kind = "kill", questId = 5 }), true)
    T.eq(Q:IsAreaTask({ kind = "turnin", questId = 5 }), false)
    T.eq(Q:IsAreaTask({ kind = "complete" }), false)
    T.eq(Q:IsAreaTask(nil), false)
    teardown()
  end,

  ["leichte Vorquest-Abfrage ohne Questgeber"] = function()
    local db = fakeDB()
    db.Quest.Get = function(id, key)
      local q = ({ [1301] = { name = "James Hyal", preQuestSingle = { 1300 }, startedBy = { [1] = { 10 } } } })[id]
      return q and q[key]
    end
    db.Support = { Get = function() return { db = { [1301] = { 30, 2450 } } } end }
    local Q = load(db)
    local p = Q:GetPrereqs(1301)
    T.eq(p.preSingle[1], 1300); T.eq(#p.preGroup, 0); T.eq(p.xp, 2450); T.eq(p.starters, nil)
    T.eq(Q:GetPrereqs(999), nil)
    teardown()
  end,

  ["NPC zur Aufgabe: Questgeber, Abnehmer, Ziel-Gegner"] = function()
    local db = fakeDB()
    db.Quest.Get = function(id, key)
      local q = ({ [7] = { name = "Q", startedBy = { [1] = { 10 } }, finishedBy = { [1] = { 20 } },
                          objectives = { [1] = { { 10 } } } } })[id]
      return q and q[key]
    end
    local Q = load(db)
    local id, name = Q:GetTaskNpc({ kind = "accept", questId = 7 })
    T.eq(id, 10); T.eq(name, "Tapoke Jahn")
    id, name = Q:GetTaskNpc({ kind = "turnin", questId = 7 })
    T.eq(id, 20); T.eq(name, "Murloc")
    T.eq((Q:GetTaskNpc({ kind = "complete", questId = 7 })), 10)
    T.eq(Q:GetTaskNpc({ kind = "note", questId = 7 }), nil)
    T.eq(Q:GetTaskNpc({ kind = "accept" }), nil)
    teardown()
  end,

  ["fehlgeschlagene NPC-Abfrage wird nicht dauerhaft gemerkt"] = function()
    local db = fakeDB()
    local ready = false
    db.Quest.Get = function(id, key)
      if not ready then return nil end
      local q = ({ [7] = { name = "Q", startedBy = { [1] = { 10 } } } })[id]
      return q and q[key]
    end
    local Q = load(db)
    T.eq(Q:GetTaskNpc({ kind = "accept", questId = 7 }), nil)
    ready = true
    T.eq((Q:GetTaskNpc({ kind = "accept", questId = 7 })), 10)
    teardown()
  end,

  -- Quest-Check filtert Quests anderer Völker/Klassen: Masken wie Questie (Forever-Völker über Bit 32)
  ["PlayerMasks: Volk aus QuestieDBs Tabelle, Klasse als Bit"] = function()
    local db = fakeDB()
    db.Enum = { raceMaskById = { [1] = 1, [95] = 4294967296 } }
    local Q = load(db)
    local oldR, oldC = _G.UnitRace, _G.UnitClass
    local race, class = 95, 8
    _G.UnitRace = function() return "Himmelsgeborener", "Skyborne", race end
    _G.UnitClass = function() return "Magier", "MAGE", class end
    local ok, err = pcall(function()
      local m = Q:PlayerMasks()
      T.eq(m.race, 4294967296, "Forever-Volk: eigenes Bit")
      T.eq(m.class, 128, "Magier = Klasse 8")
      race = 2
      T.eq(Q:PlayerMasks().race, 2, "nicht in der Tabelle: 2^(ID-1)")
    end)
    _G.UnitRace, _G.UnitClass = oldR, oldC
    teardown()
    T.truthy(ok, tostring(err))
  end,

  ["GetQuest: Völker- und Klassenmaske dabei"] = function()
    local db = fakeDB()
    local get = db.Quest.Get
    db.Quest.Get = function(id, key)
      if id == 100 and key == "name" then return "Töte Tapoke" end
      if id == 100 and key == "requiredRaces" then return 77 end
      if id == 100 and key == "requiredClasses" then return 0 end
      return get(id, key)
    end
    local Q = load(db)
    local q = Q:GetQuest(100)
    T.eq(q.races, 77); T.eq(q.classes, 0)
    teardown()
  end,

  ["GetQuestCreatures: alle Gegner-Ziele einer Quest mit Namen"] = function()
    local db = fakeDB()
    local Q = load(db)
    local list = Q:GetQuestCreatures(100)
    T.eq(#list, 1); T.eq(list[1].id, 10); T.eq(list[1].name, "Tapoke Jahn")
    T.eq(#Q:GetQuestCreatures(4242), 0)
    teardown()
  end,

  -- Spieltest Auberdine: „.target Caylais Moonfeather“, RestedXPs Übersetzung „Teldira Mondfeder“ (Retail-Name),
  -- Flug-Schritt ohne Quest → keine Nummer. QuestieDBs Namenssuche (englisch wie im Guide) liefert sie.
  ["NpcIdByName: erst wenn der Namensindex in Häppchen fertig ist, dann eindeutig"] = function()
    local db = fakeDB()
    local batches, ready = 0, false
    local index = { ["Caylais Moonfeather"] = { 3841 }, ["Stormwind Guard"] = { 68, 1423 } }
    db.Npc.BuildNameIndexAsync = function(n)
      for _ = 1, 3 do batches = batches + 1; coroutine.yield() end
      ready = true
    end
    db.Npc.IdsByName = function(name)
      assert(ready, "nie synchron bauen (Ruckler)")
      return index[name]
    end
    local queue = {}
    local oldTimer = _G.C_Timer
    _G.C_Timer = { After = function(_, f) queue[#queue + 1] = f end }
    local Q = load(db)
    local done = 0
    local ok, err = pcall(function()
      T.eq(Q:NpcIdByName("Caylais Moonfeather"), nil, "Index noch nicht fertig")
      Q:StartNameIndex(function() done = done + 1 end)
      Q:StartNameIndex() -- zweiter Aufruf startet nichts Neues
      while #queue > 0 do table.remove(queue, 1)() end
      T.eq(batches, 3); T.eq(done, 1, "Bescheid, wenn fertig")
      T.eq(Q:NpcIdByName("Caylais Moonfeather"), 3841)
      T.eq(Q:NpcIdByName("Stormwind Guard"), 68, "mehrere: die erste")
      T.eq(Q:NpcIdByName("Niemand"), nil)
      T.eq(Q:NpcIdByName(nil), nil)
    end)
    _G.C_Timer = oldTimer
    teardown()
    T.truthy(ok, tostring(err))
  end,

  ["NpcIdByName: QuestieDB ohne Namenssuche → nil, kein Fehler"] = function()
    local Q = load(fakeDB())
    Q:StartNameIndex()
    T.eq(Q:NpcIdByName("Caylais Moonfeather"), nil)
    teardown()
  end,

  -- Namen im Guide-Text in Spielsprache: Gegenstände und Objekte über ihren englischen Namen finden
  ["IdByName: NPCs, dann Gegenstände und Objekte in Häppchen; vorher „noch nicht fertig“"] = function()
    local db = fakeDB()
    local built = {}
    local function entity(name, index)
      local e = db[name]
      e.BuildNameIndexAsync = function() coroutine.yield(); built[name] = true end
      e.IdsByName = function(n) assert(built[name], "nie synchron bauen"); return index[n] end
    end
    entity("Npc", { ["Aged Kodo"] = { 4700 } })
    entity("Item", { ["Crudely Dried Meat"] = { 5843 } })
    entity("Object", { ["Sack of Meat"] = { 177 } })
    db.Object.Get = function(id, key) return id == 177 and key == "name" and "Fleischsack" or nil end
    local queue = {}
    local oldTimer = _G.C_Timer
    _G.C_Timer = { After = function(_, f) queue[#queue + 1] = f end }
    local Q = load(db)
    local done = 0
    local ok, err = pcall(function()
      local id, ready = Q:IdByName("Item", "Crudely Dried Meat")
      T.eq(id, nil); T.eq(ready, false, "noch nicht fertig: nicht merken")
      Q:StartNameIndex(function() done = done + 1 end)
      while #queue > 0 do table.remove(queue, 1)() end
      T.eq(done, 3, "Bescheid je Verzeichnis")
      T.eq(Q:IdByName("Npc", "Aged Kodo"), 4700)
      T.eq(Q:IdByName("Item", "Crudely Dried Meat"), 5843)
      id, ready = Q:IdByName("Object", "Niemand")
      T.eq(id, nil); T.eq(ready, true)
      T.eq(Q:IdByName("Object", "Sack of Meat"), 177)
      T.eq(Q:LocalName("Object", 177), "Fleischsack")
      T.eq(Q:NpcIdByName("Aged Kodo"), 4700, "alter Weg geht weiter")
    end)
    _G.C_Timer = oldTimer
    teardown()
    T.truthy(ok, tostring(err))
  end,

  ["IdByName: Verzeichnis ohne Namenssuche → fertig, nichts gefunden"] = function()
    local Q = load(fakeDB())
    local id, ready = Q:IdByName("Item", "X")
    T.eq(id, nil); T.eq(ready, true)
    teardown()
  end,
}
