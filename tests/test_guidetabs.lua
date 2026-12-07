-- Guide-Tabs: Regeln (wechseln, hinzufügen, schließen, aufräumen, Platz) und die Leiste

local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/UI/GuideTabs.lua", ns)
  return ns.GuideTabs
end

local function e(key) return { group = "G", name = key, key = key, title = "Guide " .. key } end
local function guide(key) return { key = key, group = "G", name = key, displayName = "Guide " .. key } end
local function keys(state)
  local out = {}
  for i, t in ipairs(state.list) do out[i] = t.key end
  return table.concat(out, ",")
end

return {
  ["Sync: leere Liste → ein Tab"] = function()
    local GT = load()
    local s = { list = {}, active = 1 }
    T.eq(GT.Sync(s, guide("a")), true)
    T.eq(keys(s), "a"); T.eq(s.active, 1); T.eq(s.list[1].title, "Guide a"); T.eq(s.list[1].group, "G")
  end,

  ["Sync: bekannter Guide → nur aktiv"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b") }, active = 1 }
    GT.Sync(s, guide("b"))
    T.eq(keys(s), "a,b"); T.eq(s.active, 2)
    T.eq(GT.Sync(s, guide("b")), false, "nichts geändert")
  end,

  -- Nutzer: neuer Guide über den Titel oder automatisch → alter Tab zu, neuer auf (ausgetauscht)
  ["Sync: neuer Guide ersetzt den aktiven"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b") }, active = 2 }
    GT.Sync(s, guide("c"))
    T.eq(keys(s), "a,c"); T.eq(s.active, 2)
  end,

  ["Add: neuer Tab ans Ende und aktiv"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b") }, active = 1 }
    GT.Add(s, e("c"))
    T.eq(keys(s), "a,b,c"); T.eq(s.active, 3)
    GT.Add(s, e("a"))
    T.eq(keys(s), "a,b,c", "schon da: kein zweiter"); T.eq(s.active, 1)
  end,

  ["Close: letzter Tab bleibt"] = function()
    local GT = load()
    local s = { list = { e("a") }, active = 1 }
    T.eq(GT.Close(s, 1), nil)
    T.eq(keys(s), "a")
  end,

  ["Close: aktiver → rechter Nachbar"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b"), e("c") }, active = 2 }
    local nxt = GT.Close(s, 2)
    T.eq(keys(s), "a,c"); T.eq(s.active, 2); T.eq(nxt and nxt.key, "c")
  end,

  ["Close: aktiver ganz rechts → linker"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b") }, active = 2 }
    local nxt = GT.Close(s, 2)
    T.eq(keys(s), "a"); T.eq(s.active, 1); T.eq(nxt and nxt.key, "a")
  end,

  ["Close: inaktiver → active-Index rückt nach"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b"), e("c") }, active = 3 }
    T.eq(GT.Close(s, 1), nil, "nichts zu laden")
    T.eq(keys(s), "b,c"); T.eq(s.active, 2)
  end,

  ["Prune: fehlender Guide verschwindet, active bleibt gültig"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b"), e("c") }, active = 3 }
    GT.Prune(s, function(_, name) return name ~= "b" and name ~= "c" end)
    T.eq(keys(s), "a"); T.eq(s.active, 1)
    local bad = { list = { e("a") }, active = 7 }
    GT.Prune(bad, function() return true end)
    T.eq(bad.active, 1, "Index außerhalb → gültig")
  end,

  ["Fit: alles passt"] = function()
    local GT = load()
    local shown, more = GT.Fit({ 80, 90 }, 300, 24, 24, 1)
    T.eq(table.concat(shown, ","), "1,2"); T.eq(more, false)
  end,

  ["Fit: 280 px, 5 Tabs à 100 → Rest hinter »"] = function()
    local GT = load()
    local shown, more = GT.Fit({ 100, 100, 100, 100, 100 }, 280, 24, 24, 1)
    T.eq(table.concat(shown, ","), "1,2"); T.eq(more, true)
  end,

  -- aktiver Tab hinten: bleibt sichtbar, an der letzten Stelle
  ["Fit: aktiver Tab bleibt sichtbar"] = function()
    local GT = load()
    local shown, more = GT.Fit({ 100, 100, 100, 100, 100 }, 280, 24, 24, 5)
    T.eq(table.concat(shown, ","), "1,5"); T.eq(more, true)
    local one = GT.Fit({ 300, 300 }, 280, 24, 24, 2)
    T.eq(table.concat(one, ","), "2", "nur der aktive passt (gekürzt)")
  end,
}
