-- Fake-LibQuestieDB mit Quest 100 (töte NPC 10), Quest 200 (sammle Item 30 von NPC 20)
local function fakeDB(opts)
  opts = opts or {}
  local quests = {
    [100] = { objectives = { [1] = { { 10 } } } },
    [200] = { objectives = { [3] = { { 30 } } } },
  }
  local npcs = {
    [10] = { name = "Tapoke Jahn", spawns = { [11] = { { 40, 50 }, { 41, 51 }, { -1, -1 } }, [12] = { { 5, 5 } } } },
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

return {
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
    teardown()
  end,
}
