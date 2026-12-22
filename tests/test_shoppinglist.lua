-- Einkaufsliste am Auktionshaus (Spec 2026-12-11, Teil B): nur bei Kauf-Schritten (`#ah`) mit Gegenständen

-- nachsichtige Rahmen-Attrappe, die Text, Sichtbarkeit, Ankerpunkte, Eltern und Skripte mitschreibt
local function anyObject(extra)
  local o = { points = {}, scripts = {} }
  for k, v in pairs(extra or {}) do o[k] = v end
  return setmetatable(o, { __index = function(_, k)
    if k:find("^%l") then return nil end
    if k == "SetText" then return function(self, t) rawset(self, "label", t) end end
    if k == "GetText" then return function(self) return rawget(self, "label") end end
    if k == "Show" then return function(self) rawset(self, "shown", true) end end
    if k == "Hide" then return function(self) rawset(self, "shown", false) end end
    if k == "IsShown" then return function(self) return rawget(self, "shown") and true or false end end
    if k == "SetAlpha" then return function(self, a) rawset(self, "alpha", a) end end
    if k == "SetParent" then return function(self, p) rawset(self, "parent", p) end end
    if k == "SetPoint" then return function(self, ...) self.points[#self.points + 1] = { ... } end end
    if k == "ClearAllPoints" then return function(self) rawset(self, "points", {}) end end
    if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
    if k == "GetEffectiveScale" then return function() return 1 end end
    if k:find("^Create") then return function() return anyObject() end end
    if k:find("^Get") or k:find("^Is") then return function() return nil end end
    return function() end
  end })
end

local GLOBALS = { "CreateFrame", "UIParent", "GetLocale", "AuctionHouseFrame", "C_AuctionHouse", "C_Timer",
  "GetItemInfo", "C_Item", "GetItemCount", "GetItemIcon", "GameTooltip" }

local function ahFrame(right)
  return anyObject({ shown = true, GetRight = function() return right end })
end

-- step: aktueller Schritt; ah: Auktionshaus-Attrappe oder false; → ns, restore
local function load(step, ah, counts)
  local old = {}
  for _, k in ipairs(GLOBALS) do old[k] = _G[k] end
  _G.CreateFrame = function() return anyObject() end
  _G.UIParent = anyObject({ GetRight = function() return 1920 end })
  _G.GetLocale = function() return "deDE" end
  _G.AuctionHouseFrame = ah or nil
  _G.C_AuctionHouse = { IsThrottledMessageSystemReady = function() return true end }
  _G.C_Timer = { After = function(_, fn) fn() end }
  _G.GetItemInfo = function() return nil end
  _G.C_Item = nil
  _G.GetItemCount = function(id) return (counts or {})[id] or 0 end
  _G.GetItemIcon = function(id) return 1000 + id end
  _G.GameTooltip = nil
  local ns = {}
  for _, f in ipairs({ "RestedUI/Locale.lua", "RestedUI/Core.lua", "RestedUI/Theme.lua", "RestedUI/Fonts.lua",
                       "RestedUI/UI/Widgets.lua", "RestedUI/UI/Shopping.lua", "RestedUI/UI/ShoppingList.lua" }) do
    T.loadAddonFile(f, ns)
  end
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  ns.Adapter = {
    GetCurrentIndex = function() return step and step.index end,
    GetActiveSteps = function() return { { index = 1, tasks = {} }, step } end,
  }
  return ns, function() for _, k in ipairs(GLOBALS) do _G[k] = old[k] end end
end

local function ahStep()
  return { index = 7, ah = true, items = {
    { id = 20744, qty = 1, name = "Minor Wizard Oil" }, { id = 21072, qty = 20, name = "Smoked Sagefish" } } }
end

return {
  ["AH auf bei #ah-Schritt: Liste mit Zeilen, Stand und Suchen"] = function()
    local ah = ahFrame(900)
    local ns, restore = load(ahStep(), ah, { [20744] = 1, [21072] = 5 })
    local searched
    local ok, err = pcall(function()
      ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
      ns.Shopping.Search = function(item) searched = item.id; return true end
    end)
    local f = ns.ShoppingList.frame
    restore()
    T.truthy(ok, tostring(err))
    T.eq(f.shown, true)
    T.eq(f.title.label, ns.L.SHOP_TITLE)
    T.eq(f.rows[1].name.label, "Minor Wizard Oil")
    T.eq(f.rows[2].count.label, "5/20")
    T.eq(f.rows[1].alpha, 0.5, "genug vorhanden → gedimmt")
    T.eq(f.rows[2].alpha, 1)
    T.eq(f.parent, ah, "hängt am Auktionshaus, verschwindet mit ihm")
    f.rows[2].search.scripts.OnClick(f.rows[2].search, "LeftButton")
    T.eq(searched, 21072)
    T.eq(f.points[1][1], "TOPLEFT"); T.eq(f.points[1][3], "TOPRIGHT")
  end,

  -- Review Focus 3: Schritt wechselt bei offenem Auktionshaus
  ["Schritt wechselt bei offenem AH: ohne #ah verschwindet die Liste"] = function()
    local current = ahStep()
    local ns, restore = load(current, ahFrame(900))
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    T.eq(ns.ShoppingList.frame.shown, true)
    current.ah = false
    ns.Fire(ns.E.STEP_CHANGED)
    local shown = ns.ShoppingList.frame.shown
    restore()
    T.eq(shown, false)
  end,

  ["AH zu, Schalter aus oder AH nie geladen: keine Liste"] = function()
    local ns, restore = load(ahStep(), ahFrame(900))
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_CLOSED")
    local afterClose = ns.ShoppingList.frame.shown
    ns.db.window.shoppingList = false
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    local afterOff = ns.ShoppingList.frame.shown
    restore()
    T.eq(afterClose, false); T.eq(afterOff, false)
    -- Review Focus 5: Auktionshaus-UI nie geladen
    local ns2, restore2 = load(ahStep(), false)
    local ok, err = pcall(function() ns2.ShoppingList.OnEvent("BAG_UPDATE_DELAYED"); ns2.Fire(ns2.E.STEP_CHANGED) end)
    local frame = ns2.ShoppingList.frame
    restore2()
    T.truthy(ok, tostring(err)); T.eq(frame, nil)
  end,

  -- Spiel lädt das Auktionshaus erst beim Öffnen: beim Ereignis gibt es das Fenster noch nicht → einen Frame später
  ["AUCTION_HOUSE_SHOW vor dem Fenster: Liste erscheint einen Frame später"] = function()
    local ns, restore = load(ahStep(), false)
    local later
    _G.C_Timer = { After = function(sec, fn) T.eq(sec, 0); later = fn end }
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    local before = ns.ShoppingList.frame and ns.ShoppingList.frame.shown
    _G.AuctionHouseFrame = ahFrame(900)
    T.truthy(later, "nachsehen geplant")
    later()
    local after = ns.ShoppingList.frame and ns.ShoppingList.frame.shown
    restore()
    T.truthy(not before); T.eq(after, true)
  end,

  -- Review: `#completewith`-Schritte macht RestedXP sticky und springt über sie hinweg – sie sind aktiv, aber nie
  -- der aktuelle Index (Zwerg/Gnom „OilWandFood“). Die Liste nimmt alle aktiven Kauf-Schritte, gleiche Gegenstände einmal.
  ["Mitlaufender Kauf-Schritt (sticky) zählt, gleiche Gegenstände einmal"] = function()
    local sticky = { index = 4, sticky = true, ah = true, items = { { id = 20744, qty = 1, name = "Minor Wizard Oil" } } }
    local ns, restore = load({ index = 7, tasks = {} }, ahFrame(900))
    ns.Adapter.GetActiveSteps = function() return { sticky, ahStep() } end
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    local f = ns.ShoppingList.frame
    local n = 0
    for _, r in ipairs(f.rows) do if r.shown then n = n + 1 end end
    ns.Adapter.GetActiveSteps = function() return { sticky } end
    ns.Fire(ns.E.STEP_CHANGED)
    local n2 = 0
    for _, r in ipairs(f.rows) do if r.shown then n2 = n2 + 1 end end
    restore()
    T.eq(f.shown, true)
    T.eq(n, 2, "Öl einmal, Fisch einmal")
    T.eq(n2, 1)
  end,

  -- Spieltest 42-44 Schlingendorntal: Bank-Schritt ohne `#ah`, Seiten nur im Text → Liste mit Bank-Stand
  ["Seiten des Bank-Schritts: Liste am Auktionshaus, Bank zählt mit"] = function()
    local step = { index = 9, ah = false, items = {}, pages = {
      { id = 2725, qty = 1, bank = true, page = 1, chapter = 1 }, { id = 2728, qty = 1, bank = true, page = 4, chapter = 1 } } }
    local ns, restore = load(step, ahFrame(900))
    local bankAsked
    _G.GetItemCount = function(id, bank) if bank then bankAsked = true end; return (bank and id == 2725) and 1 or 0 end
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    local f = ns.ShoppingList.frame
    local shown, ticked = f and f.shown, f and f.rows[1].tick.shown
    local second = f and f.rows[2].count.label
    local label = f and f.rows[2].name.label
    restore()
    T.eq(label, string.format(ns.L.SHOP_PAGE_CHAPTER, 1, 4), "Kapitel und Seite statt des abgeschnittenen Namens")
    T.eq(shown, true); T.eq(bankAsked, true)
    T.eq(ticked, true, "Seite 1 liegt in der Bank")
    T.eq(second, "0/1")
  end,

  -- Review: Name noch nicht im Spiel-Cache → erst der Name aus RestedXP, nach dem Laden der richtige
  ["Gegenstand-Infos nachgeladen: Liste zieht die Namen nach, versteckt bleibt sie zu"] = function()
    local ns, restore = load(ahStep(), ahFrame(900))
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    local before = ns.ShoppingList.frame.rows[1].name.label
    _G.GetItemInfo = function(id) return id == 20744 and "Schwaches Zauberöl" or nil end
    ns.ShoppingList.OnEvent("GET_ITEM_INFO_RECEIVED")
    local after = ns.ShoppingList.frame.rows[1].name.label
    restore()
    T.eq(before, "Minor Wizard Oil"); T.eq(after, "Schwaches Zauberöl")
    local ns2, restore2 = load(ahStep(), ahFrame(900))
    ns2.ShoppingList.OnEvent("GET_ITEM_INFO_RECEIVED")
    local frame = ns2.ShoppingList.frame
    restore2()
    T.eq(frame, nil, "ohne offene Liste nichts bauen")
  end,

  -- Review: Tooltip der Zeile verspricht Klick und Shift-Klick – beides muss auch gehen; genug vorhanden → Haken
  ["Listenzeile: Klick sucht, Shift-Klick in den Chat, Haken bei genug"] = function()
    local ns, restore = load(ahStep(), ahFrame(900), { [20744] = 1 })
    local searched, linked
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    ns.Shopping.Search = function(item) searched = item.id; return true end
    ns.Shopping.InsertLink = function(item) linked = item.id; return true end
    local rows = ns.ShoppingList.frame.rows
    rows[2].scripts.OnClick(rows[2], "LeftButton")
    _G.IsShiftKeyDown = function() return true end
    rows[1].scripts.OnClick(rows[1], "LeftButton")
    _G.IsShiftKeyDown = nil
    local tick1, tick2 = rows[1].tick:IsShown(), rows[2].tick:IsShown()
    restore()
    T.eq(searched, 21072); T.eq(linked, 20744)
    T.eq(tick1, true); T.eq(tick2, false)
  end,

  ["Kein Platz rechts: Liste links am Auktionshaus"] = function()
    local ns, restore = load(ahStep(), ahFrame(1800))
    ns.ShoppingList.OnEvent("AUCTION_HOUSE_SHOW")
    local p = ns.ShoppingList.frame.points[1]
    restore()
    T.eq(p[1], "TOPRIGHT"); T.eq(p[3], "TOPLEFT")
    T.eq(ns.ShoppingList.Side(1800, 280, 1920), "left")
    T.eq(ns.ShoppingList.Side(900, 280, 1920), "right")
  end,
}
