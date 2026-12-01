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
