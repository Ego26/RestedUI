-- Gegenstände anklicken und im Auktionshaus suchen (Spec 2026-12-11)

local GLOBALS = { "AuctionHouseFrame", "AuctionHouseFrameDisplayMode", "C_AuctionHouse", "C_Timer", "GetItemInfo",
  "C_Item", "ChatEdit_InsertLink", "GetItemCount" }

-- Spiel-Attrappen setzen, f ausführen, danach alles zurück
local function with(env, f)
  local old = {}
  for _, k in ipairs(GLOBALS) do old[k] = _G[k]; _G[k] = env[k] end
  local ok, err = pcall(f)
  for _, k in ipairs(GLOBALS) do _G[k] = old[k] end
  if not ok then error(err, 0) end
end

local function load()
  local ns = { db = { window = {} } }
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/UI/Shopping.lua", ns)
  return ns.Shopping, ns
end

-- Auktionshaus-Fenster wie in WoW Forever (modernes AH)
local function ahFrame(shown)
  local f = { shown = shown, searched = 0 }
  function f:IsShown() return self.shown end
  function f:SetDisplayMode(m) self.mode = m end
  function f:GetCategoriesList() return { SetSelectedCategory = function(_, c) f.category = c; f.categorySet = true end } end
  function f:SetSearchText(t) self.searchText = t end
  f.SearchBar = { StartSearch = function() f.searched = f.searched + 1 end }
  return f
end

local function env(extra)
  local e = {
    AuctionHouseFrame = ahFrame(true),
    AuctionHouseFrameDisplayMode = { Buy = "BUY" },
    C_AuctionHouse = { IsThrottledMessageSystemReady = function() return true end },
    C_Timer = { After = function(_, fn) fn() end },
  }
  for k, v in pairs(extra or {}) do e[k] = v end
  return e
end

return {
  ["ClickAction: aus, Shift, AH offen eins/mehrere, AH zu"] = function()
    local S = load()
    local one, two = { { id = 1 } }, { { id = 1 }, { id = 2 } }
    T.eq(S.ClickAction(one, "LeftButton", false, true, false), nil)
    T.eq(S.ClickAction(nil, "LeftButton", false, true, true), nil)
    T.eq(S.ClickAction({}, "LeftButton", false, true, true), nil)
    T.eq(S.ClickAction(one, "LeftButton", true, false, true), "link")
    T.eq(S.ClickAction(one, "LeftButton", false, true, true), "search")
    T.eq(S.ClickAction(two, "LeftButton", false, true, true), "choose")
    T.eq(S.ClickAction(one, "LeftButton", false, false, true), nil)
    T.eq(S.ClickAction(one, "RightButton", false, true, true), nil)
  end,

  -- Review Focus 1: Gegenstand noch nicht im Spiel-Cache → Name aus RestedXPs itemName
  ["Search: Kaufansicht, ohne Kategorie, Suchtext aus dem Guide-Namen"] = function()
    local S = load()
    local e = env({ GetItemInfo = function() return nil end })
    with(e, function()
      T.eq(S.Search({ id = 21072, qty = 20, name = "Smoked Sagefish" }), true)
    end)
    local f = e.AuctionHouseFrame
    T.eq(f.mode, "BUY"); T.eq(f.categorySet, true); T.eq(f.category, nil)
    T.eq(f.searchText, "Smoked Sagefish"); T.eq(f.searched, 1)
  end,

  ["Search: Name aus dem Spiel, wenn bekannt"] = function()
    local S = load()
    local e = env({ GetItemInfo = function(id) return id == 21072 and "Geräucherter Weisenfisch" or nil end })
    with(e, function() S.Search({ id = 21072, name = "Smoked Sagefish" }) end)
    T.eq(e.AuctionHouseFrame.searchText, "Geräucherter Weisenfisch")
  end,

  -- Review Focus 2: Server bremst → später erneut, nie still verworfen
  ["Search: gebremst → später erneut, nicht verworfen"] = function()
    local S = load()
    local calls, waits = 0, 0
    local e = env({
      C_AuctionHouse = { IsThrottledMessageSystemReady = function() calls = calls + 1; return calls >= 3 end },
      C_Timer = { After = function(sec, fn) waits = waits + 1; T.eq(sec, 0.5); fn() end },
    })
    with(e, function() T.eq(S.Search({ id = 1, name = "A" }), true) end)
    T.eq(calls, 3); T.eq(waits, 2); T.eq(e.AuctionHouseFrame.searched, 1)
  end,

  ["Search: bleibt gebremst → nach 6 Versuchen trotzdem suchen"] = function()
    local S = load()
    local waits = 0
    local e = env({
      C_AuctionHouse = { IsThrottledMessageSystemReady = function() return false end },
      C_Timer = { After = function(_, fn) waits = waits + 1; fn() end },
    })
    with(e, function() S.Search({ id = 1, name = "A" }) end)
    T.eq(waits, 6); T.eq(e.AuctionHouseFrame.searched, 1)
  end,

  -- Review Focus 5: Blizzard lädt das Auktionshaus erst beim Öffnen
  ["Ohne geladenes oder offenes Auktionshaus: false, kein Fehler"] = function()
    local S = load()
    with(env({ AuctionHouseFrame = false }), function()
      _G.AuctionHouseFrame = nil
      T.eq(S.IsAHOpen(), false)
      T.eq(S.Search({ id = 1, name = "A" }), false)
    end)
    local e = env({ AuctionHouseFrame = ahFrame(false) })
    with(e, function()
      T.eq(S.IsAHOpen(), false)
      T.eq(S.Search({ id = 1, name = "A" }), false)
    end)
    T.eq(e.AuctionHouseFrame.searched, 0)
  end,

  ["InsertLink: ohne Link false, mit Link in den Chat"] = function()
    local S = load()
    local inserted
    with(env({ GetItemInfo = function() return nil end, ChatEdit_InsertLink = function(l) inserted = l; return true end }),
      function() T.eq(S.InsertLink({ id = 1, name = "A" }), false) end)
    T.eq(inserted, nil)
    with(env({ GetItemInfo = function() return "A", "|cffffffff|Hitem:1|h[A]|h|r" end,
               ChatEdit_InsertLink = function(l) inserted = l; return true end }),
      function() T.eq(S.InsertLink({ id = 1 }), true) end)
    T.eq(inserted, "|cffffffff|Hitem:1|h[A]|h|r")
  end,

  ["Click: mehrere Gegenstände bei offenem AH → Auswahl, Wahl sucht"] = function()
    local S, ns = load()
    local choices
    ns.ContextMenu = { OpenChoices = function(_, items) choices = items end }
    local e = env({ GetItemInfo = function() return nil end })
    with(e, function()
      T.eq(S.Click({}, { { id = 1, name = "Öl" }, { id = 2, name = "Fisch" } }, "LeftButton"), true)
      T.eq(#choices, 2); T.eq(choices[2].text, "Fisch")
      choices[2].fn()
    end)
    T.eq(e.AuctionHouseFrame.searchText, "Fisch")
  end,

  ["Click: Schalter aus → nichts"] = function()
    local S, ns = load()
    ns.db.window.itemClicks = false
    local e = env()
    with(e, function() T.eq(S.Click({}, { { id = 1, name = "A" } }, "LeftButton"), false) end)
    T.eq(e.AuctionHouseFrame.searched, 0)
  end,

  ["ListRows/ShowList: nur #ah mit Gegenständen und offenem AH; genug → done"] = function()
    local S = load()
    local step = { ah = true, items = { { id = 1, qty = 1, name = "A" }, { id = 2, qty = 20, name = "B" } } }
    local count = function(id) return id == 1 and 3 or 5 end
    local rows = S.ListRows(step, count)
    T.eq(#rows, 2); T.eq(rows[1].done, true); T.eq(rows[2].have, 5); T.eq(rows[2].done, false)
    T.eq(S.ListRows({ ah = false, items = step.items }, count), nil)
    T.eq(S.ListRows({ ah = true, items = {} }, count), nil)
    T.eq(S.ListRows(nil, count), nil)
    T.eq(S.ShowList(step, true, true), true)
    T.eq(S.ShowList(step, false, true), false)
    T.eq(S.ShowList(step, true, false), false)
    T.eq(S.ShowList({ ah = false, items = step.items }, true, true), false)
  end,

  ["ShortName: Seiten als Kapitel und Seite, sonst der Gegenstandsname"] = function()
    local S, ns = load()
    T.eq(S.ShortName({ id = 2728, page = 4, chapter = 1 }), string.format(ns.L.SHOP_PAGE_CHAPTER, 1, 4))
    T.eq(S.ShortName({ id = 2728, page = 4 }), string.format(ns.L.SHOP_PAGE, 4))
    T.eq(S.ShortName({ id = 9, name = "Oil" }), "Oil")
  end,

  -- Seiten aus dem Bank-Schritt (Schlingendorntal): ohne `#ah`, gezählt mit der Bank
  ["ListRows: Seiten zählen Taschen und Bank"] = function()
    local S = load()
    local asked = {}
    local count = function(id, bank) asked[id] = bank; return id == 2725 and 1 or 0 end
    local rows = S.ListRows({ ah = false, items = {}, pages = { { id = 2725, qty = 1, bank = true },
                                                               { id = 2728, qty = 1, bank = true } } }, count)
    T.eq(#rows, 2); T.eq(rows[1].done, true); T.eq(rows[2].done, false)
    T.eq(asked[2725], true, "mit Bank gezählt")
    T.eq(S.ShowList({ pages = { { id = 2725, qty = 1, bank = true } } }, true, true), true)
  end,

  -- Review: in „Nebenbei“ ersetzte der Gegenstand-Tooltip den Volltext abgeschnittener Zeilen
  ["ShowTooltip mit Vorspann: erst der Volltext, dann Gegenstände und Hinweise"] = function()
    local S = load()
    local lines, byId = {}, 0
    local tip = {}
    function tip:SetOwner() end
    function tip:SetText(t) lines = { t } end
    function tip:AddLine(t) lines[#lines + 1] = t end
    function tip:SetItemByID() byId = byId + 1 end
    function tip:Show() end
    local old = _G.GameTooltip
    _G.GameTooltip = tip
    local ok, err = pcall(with, env(), function()
      S.ShowTooltip({}, { { id = 5, name = "Fisch" } }, "Kauf 5 Fische beim Händler und dann noch mehr")
    end)
    _G.GameTooltip = old
    if not ok then error(err, 0) end
    T.eq(lines[1], "Kauf 5 Fische beim Händler und dann noch mehr")
    T.eq(lines[2], "Fisch")
    T.eq(byId, 0, "kein Gegenstand-Tooltip, der den Text verdrängt")
    T.truthy(#lines >= 4, "Such- und Link-Hinweis folgen")
  end,
}
