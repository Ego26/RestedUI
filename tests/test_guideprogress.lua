-- Guide-Fortschritt im Guide-Menü (Spieltest 45-46 Tanaris: „bin ich wirklich fertig?“)
local function load(turnins, done, db)
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Text.lua", ns)
  ns.db = db or { window = {} }
  ns.loads = 0
  ns.Adapter = { GetGuideTurnins = function(_, group, name)
    ns.loads = ns.loads + 1
    return turnins[group .. "/" .. name]
  end }
  ns.QuestState = { IsCompleted = function(_, id) return done[id] == true end }
  ns.QuestData = { GetQuest = function(_, id) if id == 2 then return { name = "Wasserbeutelkopfgeld" } end end }
  T.loadAddonFile("RestedUI/Quest/GuideProgress.lua", ns)
  return ns, ns.GuideProgress
end

local LIST = {
  ["R/45-46 Tanaris"] = { { id = 1, text = "Turn in A" }, { id = 2, text = "Turn in B" }, { id = 3, text = "Abgeben: Wüstenläufer" } },
  ["R/Leer"] = {},
}

return {
  ["Status: alle abgegeben ✓, teils offen, noch nichts abgegeben, ohne Abgaben"] = function()
    local _, GP = load(LIST, {})
    local all = GP.Status(LIST["R/45-46 Tanaris"], function() return true end)
    T.eq(all.state, "done"); T.eq(#all.open, 0); T.eq(all.total, 3)
    local some = GP.Status(LIST["R/45-46 Tanaris"], function(id) return id == 1 end)
    T.eq(some.state, "open"); T.eq(#some.open, 2); T.eq(some.open[1].id, 2)
    T.eq(GP.Status(LIST["R/45-46 Tanaris"], function() return false end).state, "none", "noch nicht angefangen")
    T.eq(GP.Status({}, function() return true end), nil, "Guide ohne Abgaben")
    T.eq(GP.Status(nil, function() return true end), nil)
  end,

  -- Quest-Liste je Guide einmal pro Sitzung, ein Guide pro Bild; danach neu zeichnen (onReady)
  ["Get: erst einreihen, nach dem Laden Status; Liste nur einmal gelesen"] = function()
    local ns, GP = load(LIST, { [1] = true })
    local ready = 0
    GP.onReady = function() ready = ready + 1 end
    T.eq(GP:Get("R", "45-46 Tanaris"), nil, "noch nicht geladen")
    T.eq(ns.loads, 0, "nicht sofort lesen")
    GP:Process()
    T.eq(ns.loads, 1); T.eq(ready, 1)
    local st = GP:Get("R", "45-46 Tanaris")
    T.eq(st.state, "open"); T.eq(#st.open, 2)
    GP:Get("R", "45-46 Tanaris"); GP:Process()
    T.eq(ns.loads, 1, "einmal je Sitzung")
  end,

  ["Get: nicht lesbarer Guide und Guide ohne Abgaben → keine Markierung, kein erneutes Lesen"] = function()
    local ns, GP = load(LIST, {})
    GP:Get("R", "Fehlt"); GP:Get("R", "Leer"); GP:Process(); GP:Process()
    T.eq(GP:Get("R", "Fehlt"), nil); T.eq(GP:Get("R", "Leer"), nil)
    GP:Process()
    T.eq(ns.loads, 2)
  end,

  ["Get: Lesefehler bei RestedXP bricht nichts ab"] = function()
    local ns, GP = load(LIST, {})
    ns.Adapter.GetGuideTurnins = function() error("kaputt") end
    GP:Get("R", "45-46 Tanaris")
    GP:Process()
    T.eq(GP:Get("R", "45-46 Tanaris"), nil)
  end,

  ["Schalter aus: kein Status, nichts gelesen"] = function()
    local ns, GP = load(LIST, {}, { window = { guideProgress = false } })
    T.eq(GP:Get("R", "45-46 Tanaris"), nil)
    GP:Process()
    T.eq(ns.loads, 0)
  end,

  -- Tooltip: Spielname der Quest, sonst der Abgabe-Text ohne „Turn in“/„Abgeben“
  ["QuestName: Spielname, sonst Abgabe-Text ohne Vorsilbe"] = function()
    local _, GP = load(LIST, {})
    T.eq(GP.QuestName({ id = 2, text = "Turn in B" }), "Wasserbeutelkopfgeld")
    T.eq(GP.QuestName({ id = 1, text = "Turn in Die Wüstenläufer" }), "Die Wüstenläufer")
    T.eq(GP.QuestName({ id = 3, text = "Abgeben: Wüstenläufer" }), "Wüstenläufer")
    T.eq(GP.QuestName({ id = 4 }), "#4")
  end,
}
