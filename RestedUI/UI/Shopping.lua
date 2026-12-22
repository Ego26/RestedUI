local ADDON, ns = ...

-- Gegenstände im Guide anklicken (Spec 2026-12-11): Tooltip wie im Spiel, Shift-Klick in den Chat, Klick sucht im
-- offenen Auktionshaus. Regeln als reine Funktionen; die Anbindung ans Auktionshaus (WoW Forever: modernes
-- AuctionHouseFrame) so, wie RestedXP selbst dort nach Ausrüstung sucht. RestedXPs AH-Tab bleibt unberührt.
local S = {}
ns.Shopping = S

local RETRY_SEC, MAX_TRIES = 0.5, 6

local function L(key) return ns.L and ns.L[key] or key end

local function window() return ns.db and ns.db.window or {} end
function S.Enabled() return window().itemClicks ~= false end
function S.ListEnabled() return window().shoppingList ~= false end

-- Was ein Klick auf eine Zeile mit Gegenständen tut: "link" (Shift), "search" (ein Gegenstand, AH offen),
-- "choose" (mehrere, AH offen) oder nil (Zeile verhält sich wie bisher)
function S.ClickAction(items, button, shift, ahOpen, enabled)
  if not enabled or type(items) ~= "table" or #items == 0 or button ~= "LeftButton" then return nil end
  if shift then return "link" end
  if not ahOpen then return nil end
  return #items == 1 and "search" or "choose"
end

local function itemInfo(id)
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not (get and id) then return nil end
  local ok, name, link = pcall(get, id)
  if ok then return name, link end
end

-- Name in Spielsprache; noch nicht im Spiel-Cache → RestedXPs Name aus dem Guide
function S.ItemName(item)
  if not item then return nil end
  local name = itemInfo(item.id)
  if type(name) == "string" and name ~= "" then return name end
  return item.name
end

-- Kurzname für Listen: Schlingendorntal-Seiten heißen alle gleich und wurden abgeschnitten („Die Grünen Hügel
-- de…“, Spieltest) → „Kap. 1 · Seite 4“; sonst der Gegenstandsname
function S.ShortName(item)
  if item and item.page then
    if item.chapter then return string.format(L("SHOP_PAGE_CHAPTER"), item.chapter, item.page) end
    return string.format(L("SHOP_PAGE"), item.page)
  end
  return S.ItemName(item)
end

-- Blizzard lädt das Auktionshaus erst beim ersten Öffnen: vorher gibt es AuctionHouseFrame nicht
function S.IsAHOpen()
  local f = _G.AuctionHouseFrame
  return (type(f) == "table" and type(f.IsShown) == "function" and f:IsShown()) and true or false
end

local function ready()
  local ah = _G.C_AuctionHouse
  if not (ah and ah.IsThrottledMessageSystemReady) then return true end
  local ok, yes = pcall(ah.IsThrottledMessageSystemReady)
  return not ok or yes
end

-- Sucht den Gegenstand im offenen Auktionshaus. Bremst der Server, später erneut (nie still verwerfen); nach
-- MAX_TRIES trotzdem – dann meldet das Spiel selbst, dass zu schnell gesucht wurde.
function S.Search(item, tries)
  if not (item and S.IsAHOpen()) then return false end
  local name = S.ItemName(item)
  if not name then return false end
  tries = tries or 0
  if tries < MAX_TRIES and not ready() and C_Timer and C_Timer.After then
    C_Timer.After(RETRY_SEC, function() S.Search(item, tries + 1) end)
    return true
  end
  local f = _G.AuctionHouseFrame
  local ok = pcall(function()
    local mode = _G.AuctionHouseFrameDisplayMode
    if mode and f.SetDisplayMode then f:SetDisplayMode(mode.Buy) end
    local cats = f.GetCategoriesList and f:GetCategoriesList()
    if cats and cats.SetSelectedCategory then cats:SetSelectedCategory(nil) end
    f:SetSearchText(name)
    f.SearchBar:StartSearch()
  end)
  return ok
end

-- Shift-Klick: Gegenstand in die Chatzeile (nur mit echtem Link; noch nicht im Cache → nichts)
function S.InsertLink(item)
  local _, link = itemInfo(item and item.id)
  if not (type(link) == "string" and ChatEdit_InsertLink) then return false end
  return ChatEdit_InsertLink(link) and true or false
end

-- lead: Volltext einer abgeschnittenen Zeile – steht dann oben, die Gegenstände folgen als Namen
function S.ShowTooltip(owner, items, lead)
  if not (GameTooltip and type(items) == "table" and items[1]) then return false end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if lead then
    GameTooltip:SetText(lead, 1, 1, 1, 1, true)
    for _, item in ipairs(items) do GameTooltip:AddLine(S.ItemName(item) or "?", 1, 1, 1) end
  elseif #items == 1 then
    GameTooltip:SetItemByID(items[1].id)
  else
    for i, item in ipairs(items) do
      if i == 1 then GameTooltip:SetText(S.ItemName(item) or "?", 1, 1, 1)
      else GameTooltip:AddLine(S.ItemName(item) or "?", 1, 1, 1) end
    end
  end
  if S.IsAHOpen() then
    GameTooltip:AddLine(L(#items == 1 and "ITEM_SEARCH_TIP" or "ITEMS_CHOOSE_TIP"), 0.9, 0.7, 0.3, true)
  end
  GameTooltip:AddLine(L("ITEM_LINK_TIP"), 0.7, 0.7, 0.75, true)
  GameTooltip:Show()
  return true
end

local function shiftDown() return IsShiftKeyDown and IsShiftKeyDown() and true or false end

-- Klick auf eine Zeile mit Gegenständen; true, wenn der Klick damit erledigt ist
function S.Click(owner, items, button)
  local action = S.ClickAction(items, button, shiftDown(), S.IsAHOpen(), S.Enabled())
  if action == "link" then
    for _, item in ipairs(items) do S.InsertLink(item) end
  elseif action == "search" then
    S.Search(items[1])
  elseif action == "choose" then
    local list = {}
    for _, item in ipairs(items) do
      list[#list + 1] = { text = S.ShortName(item) or "?", fn = function() S.Search(item) end }
    end
    if ns.ContextMenu then ns.ContextMenu:OpenChoices(list) end
  end
  return action ~= nil
end

-- bank: auch, was in der Bank liegt (das Spiel kennt es, sobald die Bank einmal offen war)
local function bagCount(id, bank)
  local get = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not get then return 0 end
  local ok, n = pcall(get, id, bank and true or false)
  return ok and tonumber(n) or 0
end

-- Zeilen der Einkaufsliste: für Kauf-Schritte (`#ah`) mit Gegenständen und für die Schlingendorntal-Seiten eines
-- Bank-Schritts (pages, siehe Mapping.StranglethornPages). Stand zählt die Taschen, bei Seiten auch die Bank.
function S.ListRows(step, countOf)
  if not step then return nil end
  local list = {}
  if step.ah and type(step.items) == "table" then
    for _, item in ipairs(step.items) do list[#list + 1] = item end
  end
  for _, item in ipairs(type(step.pages) == "table" and step.pages or {}) do list[#list + 1] = item end
  if #list == 0 then return nil end
  countOf = countOf or bagCount
  local rows = {}
  for _, item in ipairs(list) do
    local have = countOf(item.id, item.bank) or 0
    rows[#rows + 1] = { id = item.id, qty = item.qty or 1, name = item.name, page = item.page, chapter = item.chapter, have = have,
                        done = have >= (item.qty or 1) }
  end
  return rows
end

function S.ShowList(step, ahOpen, enabled)
  return (enabled and ahOpen and S.ListRows(step, function() return 0 end) ~= nil) and true or false
end
