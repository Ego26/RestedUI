local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/Gossip.lua", ns)
  return ns.Gossip
end

-- Spieltest: „Gastwirt anklicken → direkt der Dialog, ob Southshore Heimat werden soll“ (wie Zygor).
-- Erkennung nur über das Symbol (sprachunabhängig; RestedXP sucht zusätzlich das englische
-- Wort und greift im deutschen Client nicht)
return {
  ["BinderIndex: Heimat-Option über Symbol oder Art"] = function()
    local G = load()
    local i, o = G.BinderIndex({
      { icon = 132060, name = "Ich möchte etwas kaufen" },
      { icon = 132052, name = "Macht dieses Gasthaus zu Eurem Heimatort.", gossipOptionID = 99 },
    })
    T.eq(i, 2); T.eq(o.gossipOptionID, 99)
    T.eq((G.BinderIndex({ { icon = 136458, name = "x" } })), 1)
    T.eq((G.BinderIndex({ { name = "Heimat", type = "binder" } })), 1, "alte Schnittstelle: Art")
    T.eq(G.BinderIndex({ { icon = 132060, name = "Kaufen" } }), nil)
    T.eq(G.BinderIndex(nil), nil)
  end,

  -- Spieltest: Guide gewechselt, Ruhestein schon in Süderstade – „.home >> Text“ ohne Ortsnummer
  -- hakt RestedXP nie ab. Steht der gebundene Ort im Aufgabentext, ist sie erledigt.
  ["AlreadyBound: gebundener Ort steht im Aufgabentext"] = function()
    local G = load()
    T.eq(G.AlreadyBound("Bindet euren Ruhestein in |cRXP_PICK_Süderstade|r", "Süderstade"), true)
    T.eq(G.AlreadyBound("Set your Hearthstone to Southshore", "Süderstade"), false)
    T.eq(G.AlreadyBound("Bindet euren Ruhestein in Menethil", "Süderstade"), false)
    T.eq(G.AlreadyBound("x", nil), false)
    T.eq(G.AlreadyBound(nil, "Süderstade"), false)
  end,

  -- Spieltest: Forever-Client nennt den Ort „Southshore“, der deutsche Guide „Süderstade“ → Text passt
  -- nie. Namensunabhängig: beim Binden Gastwirt (Nummer/Name) und Ort merken
  ["BoundHere: beim Gastwirt dieses Schritts gebunden und Heimatort unverändert"] = function()
    local G = load()
    local bind = { npcId = 2352, npc = "Gastwirt Anderson", location = "Southshore" }
    T.eq(G.BoundHere({ npc = { id = 2352, name = "Innkeeper Anderson" } }, bind, "Southshore"), true)
    T.eq(G.BoundHere({ npc = { name = "Gastwirt Anderson" } }, bind, "Southshore"), true, "ohne Nummer: Name")
    T.eq(G.BoundHere({ npc = { id = 2352 } }, bind, "Menethil Harbor"), false, "seitdem woanders gebunden")
    T.eq(G.BoundHere({ npc = { id = 1 } }, bind, "Southshore"), false, "anderer Gastwirt")
    T.eq(G.BoundHere({ npc = { id = 2352 } }, nil, "Southshore"), false)
    T.eq(G.BoundHere({}, bind, "Southshore"), false)
  end,

  -- Spieltest: vorher gebunden (kein gemerkter Gastwirt). Am Ziel nennt das Spiel den Unterbereich
  -- („Southshore“) – gleiche Namensquelle wie der Heimatort → dort schon gebunden
  ["BoundBySubzone: am Ziel und Unterbereich = Heimatort"] = function()
    local G = load()
    T.eq(G.BoundBySubzone("Southshore", "Southshore", 13), true)
    T.eq(G.BoundBySubzone("Southshore", "Southshore", 400), false, "noch weit weg")
    T.eq(G.BoundBySubzone("Tarrens Mühle", "Southshore", 10), false)
    T.eq(G.BoundBySubzone("", "", 10), false)
    T.eq(G.BoundBySubzone("Southshore", "Southshore", nil), false)
  end,

  ["WantsHome: nur mit offener Heimat-Aufgabe im aktiven Schritt"] = function()
    local G = load()
    T.eq(G.WantsHome({ { tasks = { { kind = "talk" }, { kind = "home" } } } }), true)
    T.eq(G.WantsHome({ { tasks = { { kind = "home", completed = true } } } }), false)
    T.eq(G.WantsHome({ { tasks = { { kind = "home", skipped = true } } } }), false)
    T.eq(G.WantsHome({ { tasks = { { kind = "hearth" } } } }), false, "Ruhestein benutzen ist etwas anderes")
    T.eq(G.WantsHome({}), false)
    T.eq(G.WantsHome(nil), false)
  end,
}
