-- Aufräumen im Fenster (ns.CleanupUI): nur am Guide-Ende, mit Gegenständen, Quests zum Aufgeben und zum Abgeben
local function load(adapter)
  local ns = { L = { CLEANUP = "Aufräumen", CLEANUP_ITEMS = "%d Gegenstände", CLEANUP_ITEM = "1 Gegenstand",
    CLEANUP_ABANDON_N = "%d aufgeben", CLEANUP_TURNIN_N = "%d abgeben" }, db = { window = {} } }
  T.loadAddonFile("RestedUI/Quest/Cleanup.lua", ns)
  ns.Adapter = adapter
  T.loadAddonFile("RestedUI/UI/Cleanup.lua", ns)
  return ns.CleanupUI, ns
end

return {
  -- Nutzerwunsch: „die soll erst zum Schluss kommen vom Guide“
  ["Nur am Guide-Ende: Zahl aus Gegenständen, Aufgeben und Abgeben"] = function()
    local data
    local CU = load({ GuideCleanup = function() return data end })
    CU:Refresh()
    T.eq(CU:Summary(), nil, "unterwegs nichts")
    data = { items = { { id = 1 } }, abandon = { { id = 10 } }, turnin = { { id = 12 }, { id = 13 } } }
    CU:Refresh()
    T.eq(CU:Summary(), "Aufräumen · 1 Gegenstand, 1 aufgeben, 2 abgeben")
    data = nil
    CU:Refresh()
    T.eq(CU:Summary(), nil, "nächster Guide: weg")
  end,

  ["Schalter aus: nichts"] = function()
    local CU, ns = load({ GuideCleanup = function() return { items = { { id = 1 } }, abandon = {}, turnin = {} } end })
    ns.db.window.cleanup = false
    CU:Refresh()
    T.eq(CU:Summary(), nil)
  end,
}
