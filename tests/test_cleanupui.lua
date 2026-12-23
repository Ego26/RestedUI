-- Zeile „Aufräumen“ im Fenster (ns.CleanupUI): Zählung der Quests über RestedXP
local function load(adapter)
  local ns = { L = { CLEANUP = "Aufräumen", CLEANUP_ITEMS = "%d Gegenstände", CLEANUP_ITEM = "1 Gegenstand",
    CLEANUP_QUESTS = "%d Quests", CLEANUP_QUEST = "1 Quest" }, db = { window = {} } }
  T.loadAddonFile("RestedUI/Quest/Cleanup.lua", ns)
  ns.Adapter = adapter
  T.loadAddonFile("RestedUI/UI/Cleanup.lua", ns)
  return ns.CleanupUI
end

return {
  -- Spieltest: am angehaltenen Guide-Ende blieb „Aufräumen · 6 Quests“ stehen, obwohl RestedXP dort nicht zählen kann
  ["Quests nicht zählbar: alte Zahl verschwindet"] = function()
    local can, busy = true, false
    local CU = load({
      CleanupItems = function() return {} end,
      CountOrphanQuests = function(_, cb) if not can or busy then return false end cb(6) return true end,
      CanQuestCleanup = function() return can end,
    })
    CU:Refresh()
    T.eq(CU:Summary(), "Aufräumen · 6 Quests")
    busy = true
    CU:Refresh()
    T.eq(CU:Summary(), "Aufräumen · 6 Quests", "Suchlauf läuft noch: Zahl bleibt (kein Flackern)")
    busy, can = false, false
    CU:Refresh()
    T.eq(CU:Summary(), nil, "nichts mehr anzubieten")
  end,
}
