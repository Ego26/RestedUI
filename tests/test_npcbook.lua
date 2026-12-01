-- Teil 7: NPC-Nummer und -Titel selbst lernen (ohne Questie)
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/NpcBook.lua", ns)
  return ns.NpcBook
end

return {
  -- „Im Gebäude“ selbst lernen: beim Ansprechen drinnen/draußen merken, unter Spiel- und Guide-Namen
  ["LearnIndoor: drinnen/draußen je Name, letzter Stand gilt"] = function()
    local B = load()
    local store = {}
    B.LearnIndoor(store, { "Gastwirt Anderson", "Innkeeper Anderson" }, true)
    T.eq(B.IndoorByName(store, "Innkeeper Anderson"), true)
    T.eq(B.IndoorByName(store, "Gastwirt Anderson"), true)
    B.LearnIndoor(store, { "Innkeeper Anderson" }, false)
    T.eq(B.IndoorByName(store, "Innkeeper Anderson"), false)
    T.eq(B.IndoorByName(store, "Unbekannt"), nil)
    B.LearnIndoor(store, { nil, "" }, true)
    T.eq(next(store["Unbekannt"] or {}), nil)
  end,

  ["IdFromGUID: nur Kreaturen, Nummer an 6. Stelle"] = function()
    local B = load()
    T.eq(B.IdFromGUID("Creature-0-4372-0-1437-5082-00001A2B3C"), 5082)
    T.eq(B.IdFromGUID("Player-4372-0ABCDEF"), nil)
    T.eq(B.IdFromGUID("Pet-0-4372-0-1437-416-0100"), nil)
    T.eq(B.IdFromGUID(nil), nil)
  end,

  ["Subtitle: Titelzeile ohne spitze Klammern, Stufenzeile ist kein Titel"] = function()
    local B = load()
    T.eq(B.Subtitle("<Gastwirt>", "Stufe %d"), "Gastwirt")
    T.eq(B.Subtitle("Flugmeister", "Stufe %d"), "Flugmeister")
    T.eq(B.Subtitle("Stufe 30 Humanoid", "Stufe %d"), nil)
    T.eq(B.Subtitle("Level 30 Humanoid", "Level %d"), nil)
    T.eq(B.Subtitle("Stufe ?? Elite", "Stufe %d"), nil)
    T.eq(B.Subtitle(nil, "Stufe %d"), nil)
  end,

  -- Review: Guide-Namen sind englisch, der Client deutsch → beim Ansprechen unter beiden Namen lernen
  ["LearnInteraction: angesprochener NPC unter Spiel- und Guide-Namen"] = function()
    local B = load()
    local store = {}
    T.eq(B.LearnInteraction(store, "Creature-0-1-0-1437-5082-00AB", "Gastwirt Anderson", "Innkeeper Anderson"), true)
    T.eq(B.IdByName(store, "Innkeeper Anderson"), 5082)
    T.eq(B.IdByName(store, "Gastwirt Anderson"), 5082)
    -- schon bekannt → keine Änderung (false), Spieler/Gegenstände → nichts
    T.eq(B.LearnInteraction(store, "Creature-0-1-0-1437-5082-00AB", "Gastwirt Anderson", "Innkeeper Anderson"), false)
    T.eq(B.LearnInteraction(store, "Player-1-ABC", "X", "Y"), false)
    T.eq(B.LearnInteraction(store, "GameObject-0-1-0-1-123-00", "Kiste", "Box"), false)
  end,

  ["Learn/Lookup: Name → Nummer und Titel, gespeichert in der übergebenen Tabelle"] = function()
    local B = load()
    local store = {}
    B.Learn(store, "Vincent Hyal", 5082, "Gastwirt")
    B.Learn(store, "Vincent Hyal", 5082, nil) -- Titel bleibt erhalten
    T.eq(B.IdByName(store, "Vincent Hyal"), 5082)
    T.eq(B.SubByName(store, "Vincent Hyal"), "Gastwirt")
    T.eq(B.IdByName(store, "Unbekannt"), nil)
    T.eq(B.IdByName(nil, "X"), nil)
  end,
}
