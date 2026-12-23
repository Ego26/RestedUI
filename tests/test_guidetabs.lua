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

-- Leiste mit Rahmen-Attrappen: merkt Text, Sichtbarkeit und Skripte (OnClick …)
local function anyObject()
  local o = { scripts = {} }
  return setmetatable(o, { __index = function(_, k)
    if k:find("^%l") then return nil end
    if k == "SetText" then return function(self, t) rawset(self, "label", t) end end
    if k == "Show" then return function(self) rawset(self, "shown", true) end end
    if k == "Hide" then return function(self) rawset(self, "shown", false) end end
    if k == "SetWidth" then return function(self, v) rawset(self, "width", v) end end
    if k == "SetShown" then return function(self, on) rawset(self, "shown", on and true or false) end end
    if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
    if k == "GetStringWidth" or k == "GetUnboundedStringWidth" then return function(self) return 7 * #(rawget(self, "label") or "") end end
    if k:find("^Get") then return function() return 0 end end
    if k:find("^Is") then return function() return false end end
    if k:find("^Create") then return function() return anyObject() end end
    return function() end
  end })
end

-- w = { current = key } – Adapter-Attrappe: OpenGuide wechselt den Guide und meldet GUIDE_CHANGED;
-- w.how zählt, wie geöffnet wurde (Tab-Wechsel behält den Platz, „+“ wie das Guide-Menü)
local function ui(w)
  local names = { "CreateFrame", "UIParent", "GetLocale", "GameTooltip" }
  local old = {}
  for _, k in ipairs(names) do old[k] = _G[k] end
  _G.CreateFrame = function() return anyObject() end
  _G.UIParent = anyObject()
  _G.GetLocale = function() return "deDE" end
  _G.GameTooltip = nil
  local ns = {}
  for _, f in ipairs({ "RestedUI/Locale.lua", "RestedUI/Core.lua", "RestedUI/Theme.lua", "RestedUI/Fonts.lua",
                       "RestedUI/UI/Widgets.lua", "RestedUI/UI/ViewModel.lua", "RestedUI/UI/GuideTabs.lua" }) do
    T.loadAddonFile(f, ns)
  end
  for _, k in ipairs(names) do _G[k] = old[k] end
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  ns.cdb = ns.ApplyDefaults({}, ns.CDEFAULTS)
  w.loaded = {}
  ns.Adapter = {
    IsReady = function() return true end,
    -- ohne Guide liefert RestedXP seinen leeren Guide (isEmpty), nicht nil
    GetGuide = function()
      if w.empty then return { key = "empty", group = "", name = "empty", displayName = "", isEmpty = true } end
      return w.current and guide(w.current) or nil
    end,
    HasGuide = function(_, _, name) return not (w.missing and w.missing[name]) end,
    GuideKey = function(_, _, name) return name end,
    OpenGuide = function(_, group, name, how)
      w.loaded[#w.loaded + 1] = group .. "/" .. name
      w.how = w.how or {}
      w.how[#w.how + 1] = how
      w.current = name
      ns.Fire(ns.E.GUIDE_CHANGED)
    end,
  }
  ns.GuideMenu = { Open = function(_, anchor, opts) w.menu = opts end }
  local GT = ns.GuideTabs
  local saved = {}
  for _, k in ipairs(names) do saved[k] = _G[k] end
  _G.CreateFrame = function() return anyObject() end
  if w.tabs then ns.cdb.tabs = w.tabs end
  GT:Create(anyObject())
  ns.Fire(ns.E.GUIDE_CHANGED)
  GT:Update(300)
  for _, k in ipairs(names) do _G[k] = saved[k] end
  return GT, ns
end

local function withFrames(fn)
  local old = _G.CreateFrame
  _G.CreateFrame = function() return anyObject() end
  local ok, err = pcall(fn)
  _G.CreateFrame = old
  if not ok then error(err, 0) end
end

local function click(b) b.scripts.OnClick(b, "LeftButton") end

return {
  ["Leiste: Guide geladen → ein Tab mit Titel"] = function()
    local GT, ns = ui({ current = "a" })
    T.eq(keys(ns.cdb.tabs), "a")
    T.eq(GT.tabs.used, 1)
    T.eq(GT.tabs.items[1].text.label, "Guide a")
    T.eq(GT.tabs.items[1].shown, true)
  end,

  ["Leiste: Guidewechsel über Menü ersetzt den Tab"] = function()
    local w = { current = "a" }
    local _, ns = ui(w)
    w.current = "b"
    ns.Fire(ns.E.GUIDE_CHANGED)
    T.eq(keys(ns.cdb.tabs), "b")
  end,

  ["Leiste: „+“ und Wahl → zweiter Tab, Guide geladen"] = function()
    local w = { current = "a" }
    local GT, ns = ui(w)
    withFrames(function()
      click(GT.plus)
      T.truthy(w.menu and w.menu.onPick, "Menü mit onPick geöffnet")
      w.menu.onPick("G", "b", "Guide b")
    end)
    T.eq(keys(ns.cdb.tabs), "a,b"); T.eq(ns.cdb.tabs.active, 2)
    T.eq(w.loaded[1], "G/b"); T.eq(w.how[1], "menu", "neuer Tab wie aus dem Menü")
  end,

  ["Leiste: Klick auf Tab lädt dessen Guide"] = function()
    local w = { current = "b" }
    local GT, ns = ui(w)
    ns.cdb.tabs.list, ns.cdb.tabs.active = { e("a"), e("b") }, 2
    withFrames(function()
      GT:Update(300)
      click(GT.tabs.items[1])
    end)
    T.eq(w.loaded[1], "G/a")
    T.eq(ns.cdb.tabs.active, 1)
  end,

  ["Leiste: × am aktiven lädt den Nachbarn"] = function()
    local w = { current = "a" }
    local GT, ns = ui(w)
    ns.cdb.tabs.list, ns.cdb.tabs.active = { e("a"), e("b") }, 1
    withFrames(function()
      GT:Update(300)
      click(GT.tabs.items[1].close)
    end)
    T.eq(keys(ns.cdb.tabs), "b"); T.eq(w.loaded[1], "G/b"); T.eq(w.how[1], "tab", "Tab-Wechsel behält den Platz")
  end,

  -- 280 px Fenster, fünf Tabs: der Rest steht hinter „»“, der aktive bleibt sichtbar
  ["Leiste: zu schmal → » mit den übrigen Tabs"] = function()
    local w = { current = "e" }
    local GT, ns = ui(w)
    ns.cdb.tabs.list, ns.cdb.tabs.active = { e("a"), e("b"), e("c"), e("d"), e("e") }, 5
    ns.GuideMenu.OpenList = function(_, anchor, nodes) w.list = nodes end
    withFrames(function()
      GT:Update(280)
      T.eq(GT.more.shown, true, "» sichtbar")
      T.eq(GT.tabs.items[5].shown, true, "aktiver Tab sichtbar")
      click(GT.more)
    end)
    T.truthy(w.list and #w.list >= 2, "übrige Tabs in der Liste")
    local firstHidden = GT.hidden[1]
    T.eq(w.list[1].label, ns.cdb.tabs.list[firstHidden].title)
    withFrames(function() w.list[1].run() end)
    T.eq(w.loaded[1], "G/" .. ns.cdb.tabs.list[firstHidden].name, "Wahl lädt den Guide")
  end,

  -- Nutzerwunsch: × immer sichtbar, nicht erst beim Darüberfahren
  ["Leiste: mehrere Tabs → × an jedem, auch ohne Maus"] = function()
    local GT = ui({ current = "a", tabs = { list = { e("a"), e("b") }, active = 1 } })
    local t1, t2 = GT.tabs.items[1], GT.tabs.items[2]
    T.eq(t1.close.shown, true)
    T.eq(t2.close.shown, true)
    t2.scripts.OnLeave(t2)
    T.eq(t2.close.shown, true, "bleibt nach dem Verlassen")
  end,

  ["Leiste: einziger Tab → kein ×"] = function()
    local GT = ui({ current = "a" })
    local t = GT.tabs.items[1]
    t.scripts.OnEnter(t)
    T.eq(t.close.shown, false)
  end,

  -- Spieltest (Blizzard-Look): der Tooltip über dem × verdeckte das × und die Tab-Zeile. Das × braucht keinen
  -- Tooltip; der volle Titel erscheint unter der Leiste, nie über den Tabs.
  ["Leiste: Tooltips verdecken die Tabs nicht"] = function()
    local GT = ui({ current = "a", tabs = { list = { e("a"), e("b") }, active = 1 } })
    local tip = { owned = nil }
    function tip:SetOwner(owner, anchor) self.owner, self.anchor = owner, anchor end
    function tip:SetText() end
    function tip:Show() self.shown = true end
    function tip:IsOwned(o) return self.owner == o end
    function tip:Hide() self.shown = false end
    local old = _G.GameTooltip
    _G.GameTooltip = tip
    local t = GT.tabs.items[1]
    t.scripts.OnEnter(t)
    T.eq(tip.anchor, "ANCHOR_BOTTOM", "Titel unter der Leiste")
    t.scripts.OnLeave(t)
    tip.shown = nil
    t.close.scripts.OnEnter(t.close)
    _G.GameTooltip = old
    T.eq(tip.shown, nil, "kein Tooltip am ×")
  end,

  -- Spieltest: der einzige Tab hält keinen Platz für das × frei
  ["Leiste: einziger kurzer Tab zeigt den ganzen Titel"] = function()
    local GT = ui({ current = "Tempel" }) -- „Guide Tempel“, 12 Zeichen à 7 px
    T.eq(GT.tabs.items[1].text.width, 84)
  end,

  -- Spieltest: lange Namen mit „…“ kürzen, damit zwei Tabs nebeneinander passen statt hinter »
  ["Leiste: zwei lange Titel passen nebeneinander (300 px)"] = function()
    local GT = ui({ current = "Schlingendorntal",
                    tabs = { list = { e("Schlingendorntal"), e("Versunkener Tempel") }, active = 1 } })
    T.eq(GT.tabs.items[1].shown, true)
    T.eq(GT.tabs.items[2].shown, true)
    T.eq(GT.more.shown, false, "kein »")
  end,

  -- Review: RestedXP lädt Guides beim Einloggen über mehrere Frames (Hardcore) oder leert die Liste beim
  -- Neu-Import – „gibt es nicht“ heißt dann nur „noch nicht“. Gespeicherte Tabs bleiben.
  ["Login: gespeicherte Tabs bleiben, solange RestedXP noch lädt"] = function()
    local w = { current = "a", tabs = { list = { e("a"), e("b"), e("c") }, active = 1 }, missing = { b = true, c = true } }
    local _, ns = ui(w)
    T.eq(keys(ns.cdb.tabs), "a,b,c")
    ns.Fire(ns.E.GUIDE_CHANGED)
    T.eq(keys(ns.cdb.tabs), "a,b,c")
  end,

  -- Review: ohne Guide (RestedXPs leerer Guide) keine Leiste, und der leere Guide ersetzt keinen Tab
  ["Leerer Guide: keine Leiste, Tabs bleiben"] = function()
    local w = { current = "a", tabs = { list = { e("a"), e("b") }, active = 1 } }
    local GT, ns = ui(w)
    w.empty = true
    ns.Fire(ns.E.GUIDE_CHANGED)
    T.eq(GT:Enabled(), false)
    T.eq(keys(ns.cdb.tabs), "a,b")
  end,

  -- Review: Nachbar-Guide gibt es nicht mehr → übersprungen und entfernt, der nächste gültige lädt
  ["× am aktiven: fehlender Nachbar wird übersprungen"] = function()
    local w = { current = "a", tabs = { list = { e("a"), e("b"), e("c") }, active = 1 } }
    local GT, ns = ui(w)
    w.missing = { b = true }
    withFrames(function() click(GT.tabs.items[1].close) end)
    T.eq(keys(ns.cdb.tabs), "c"); T.eq(w.loaded[1], "G/c")
  end,

  ["Tab-Klick auf fehlenden Guide: Tab verschwindet, nichts geladen"] = function()
    local w = { current = "a", tabs = { list = { e("a"), e("b") }, active = 1 } }
    local GT, ns = ui(w)
    w.missing = { b = true }
    withFrames(function() click(GT.tabs.items[2]) end)
    T.eq(keys(ns.cdb.tabs), "a"); T.eq(ns.cdb.tabs.active, 1); T.eq(#w.loaded, 0)
  end,

  -- Review: kaputte gespeicherte Tabs (Zahl statt Eintrag, Eintrag ohne Gruppe/Name, Unsinn als active) →
  -- weg damit statt Lua-Fehler
  ["Gespeicherte Tabs kaputt: unbrauchbare Einträge fallen weg, kein Fehler"] = function()
    local GT, ns = ui({ current = "a", tabs = { list = { 5, { group = "G" }, "x", e("a"), e("b") }, active = "x" } })
    local s = GT:State()
    T.eq(keys(s), "a,b")
    T.eq(s.active, 1)
    local ok, err = pcall(function() GT:Update(300) end)
    T.truthy(ok, tostring(err))
  end,

  ["Leiste: Schalter aus → Enabled false"] = function()
    local GT, ns = ui({ current = "a" })
    T.eq(GT:Enabled(), true)
    ns.db.window.guideTabs = false
    T.eq(GT:Enabled(), false)
  end,

  ["Sync: leere Liste → ein Tab"] = function()
    local GT = load()
    local s = { list = {}, active = 1 }
    T.eq(GT.Sync(s, guide("a")), true)
    T.eq(keys(s), "a"); T.eq(s.active, 1); T.eq(s.list[1].title, "Guide a"); T.eq(s.list[1].group, "G")
  end,

  -- Review: RestedXP kann den Schlüssel eines Guides ändern (Update, Neu-Import) → derselbe Guide (Gruppe + Name)
  -- in einem anderen Tab wird wiedererkannt statt den aktiven Tab zu ersetzen (sonst zweimal derselbe Guide)
  ["Sync: anderer Schlüssel, gleicher Guide in anderem Tab → dorthin, kein doppelter Tab"] = function()
    local GT = load()
    local old = e("a"); old.key = "alt-a"
    local s = { list = { old, e("b") }, active = 2 }
    GT.Sync(s, guide("a"))
    T.eq(keys(s), "a,b")
    T.eq(s.active, 1)
  end,

  -- Nutzerwunsch: Guide fertig, nächster ist schon in einem Tab offen → dorthin und den fertigen Tab schließen
  ["Sync nach „Nächster Guide“: schon offener Tab wird aktiv, der fertige verschwindet"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b"), e("c") }, active = 1 }
    GT.Sync(s, guide("c"), "a")
    T.eq(keys(s), "b,c"); T.eq(s.active, 2)
    local t = { list = { e("a"), e("b") }, active = 1 }
    GT.Sync(t, guide("b"))
    T.eq(keys(t), "a,b", "Tab-Klick: nichts schließen"); T.eq(t.active, 2)
  end,

  ["Add: gleicher Guide mit vorläufigem Schlüssel → kein zweiter Tab"] = function()
    local GT = load()
    local s = { list = { e("a"), e("b") }, active = 2 }
    local entry = e("a"); entry.key = "?G||a"
    GT.Add(s, entry)
    T.eq(#s.list, 2)
    T.eq(s.active, 1)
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
  ["Deckkraft: Tabs folgen dem Regler des Fensters"] = function()
    local GT, ns = ui({ current = "a" })
    local fills = {}
    for i = 1, GT.tabs.used do
      local t = GT.tabs.items[i]
      t.SetFill = function(_, _, a) fills[i] = a end
    end
    ns.W.surface = 0.5
    GT:Update(300)
    ns.W.surface = 1
    T.truthy(fills[1], "Tab neu gezeichnet")
    T.near(fills[1], 0.5, nil, "aktiver Tab: 1 × 0,5")
  end,
}
