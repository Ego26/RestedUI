local ADDON, ns = ...

-- Einkaufsliste am Auktionshaus (Spec 2026-12-11, Teil B): verlangt der aktuelle Schritt einen Kauf im Auktionshaus
-- (`#ah`) und nennt er Gegenstände, steht neben dem Auktionshaus eine Liste mit Stand und „Suchen“-Knopf. Hängt am
-- Auktionshaus-Fenster und verschwindet mit ihm. RestedXPs eigener Auktionshaus-Tab bleibt unberührt.
local SL = {}
ns.ShoppingList = SL

local WIDTH, ROW_H, PAD, HEAD_H, GAP, ICON, BUTTON_W = 280, 38, 12, 24, 8, 24, 72

local function L(key) return ns.L and ns.L[key] or key end

-- Aktueller Schritt (wie das Guide-Fenster: aus den aktiven Schritten der mit RestedXPs Index)
function SL.CurrentStep()
  local A = ns.Adapter
  if not (A and A.GetCurrentIndex and A.GetActiveSteps) then return nil end
  local okI, idx = pcall(A.GetCurrentIndex, A)
  if not (okI and idx) then return nil end
  local okS, steps = pcall(A.GetActiveSteps, A)
  for _, s in ipairs(okS and type(steps) == "table" and steps or {}) do
    if s.index == idx then return s end
  end
  return nil
end

-- Rechts neben dem Auktionshaus, außer dort ist kein Platz (alle Werte in Bildschirmpixeln)
function SL.Side(rightPx, widthPx, screenPx)
  if rightPx and screenPx and rightPx + GAP + widthPx > screenPx then return "left" end
  return "right"
end

local function itemIcon(id)
  local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if not get then return nil end
  local ok, icon = pcall(get, id)
  return ok and icon or nil
end

function SL.SearchRow(row)
  if row and row.item and ns.Shopping then ns.Shopping.Search(row.item) end
end

local function createRow(f, i)
  local W = ns.W
  local r = CreateFrame("Button", nil, f)
  local y = -(PAD + HEAD_H + (i - 1) * ROW_H)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", PAD, y)
  r:SetPoint("TOPRIGHT", -PAD, y)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ICON, ICON)
  r.icon:SetPoint("LEFT", 0, 0)
  r.search = W.Button(r, L("SHOP_SEARCH"), "secondary", function() SL.SearchRow(r) end)
  r.search:SetWidth(BUTTON_W)
  r.search:SetPoint("RIGHT", 0, 0)
  -- Name oben, Stand darunter: lange Namen („Geräucherter Weisenfisch“) passen ohne Abschneiden
  r.name = W.Text(r, 12, "semibold", "text")
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 2)
  r.name:SetPoint("RIGHT", r.search, "LEFT", -8, 0)
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  r.count = W.Text(r, 11, "regular", "muted")
  r.count:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
  r:SetScript("OnEnter", function(self)
    if self.item and ns.Shopping then ns.Shopping.ShowTooltip(self, { self.item }) end
  end)
  r:SetScript("OnLeave", function(self)
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
  return r
end

local function build()
  if SL.frame then return SL.frame end
  local W, Theme = ns.W, ns.Theme
  local f = W.Panel(UIParent, Theme.RADIUS.window, "bg", "border")
  f:SetWidth(WIDTH)
  f:EnableMouse(true)
  f.title = W.Text(f, 13, "semibold", "heading")
  f.title:SetPoint("TOPLEFT", PAD + 2, -PAD)
  f.title:SetText(L("SHOP_TITLE"))
  f.rows = {}
  f:Hide()
  SL.frame = f
  return f
end

local function place(f, ah)
  f:SetParent(ah)
  f:ClearAllPoints()
  local scale = ah.GetEffectiveScale and ah:GetEffectiveScale() or 1
  local screen = UIParent.GetRight and UIParent:GetRight()
  local uiScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  local right = ah.GetRight and ah:GetRight()
  local side = SL.Side(right and right * (scale or 1), WIDTH * (scale or 1), screen and screen * (uiScale or 1))
  if side == "left" then
    f:SetPoint("TOPRIGHT", ah, "TOPLEFT", -GAP, 0)
  else
    f:SetPoint("TOPLEFT", ah, "TOPRIGHT", GAP, 0)
  end
end

-- Liste zeigen, anpassen oder verstecken; true, wenn sie zu sehen ist
function SL:Update()
  local S = ns.Shopping
  local ah = _G.AuctionHouseFrame
  local step = SL.CurrentStep()
  if not (S and ah and S.ShowList(step, S.IsAHOpen(), S.ListEnabled())) then
    if self.frame then self.frame:Hide() end
    return false
  end
  local rows = S.ListRows(step)
  local f = build()
  for i, data in ipairs(rows) do
    local r = f.rows[i] or createRow(f, i)
    f.rows[i] = r
    r.item = { id = data.id, qty = data.qty, name = data.name }
    r.icon:SetTexture(itemIcon(data.id))
    r.name:SetText(S.ItemName(r.item) or "?")
    r.count:SetText(string.format("%d/%d", data.have, data.qty))
    r:SetAlpha(data.done and 0.5 or 1)
    r:Show()
  end
  for i = #rows + 1, #f.rows do f.rows[i]:Hide() end
  f:SetHeight(PAD * 2 + HEAD_H + #rows * ROW_H)
  place(f, ah)
  f:Show()
  return true
end

function SL.OnEvent(event)
  if event == "AUCTION_HOUSE_CLOSED" then
    if SL.frame then SL.frame:Hide() end
    return
  end
  -- Taschen ändern sich ständig: nur nachziehen, solange die Liste zu sehen ist
  if event == "BAG_UPDATE_DELAYED" and not (SL.frame and SL.frame:IsShown()) then return end
  local function update()
    local ok, err = pcall(SL.Update, SL)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
  -- Das Spiel lädt und zeigt das Auktionshaus-Fenster erst beim Öffnen – beim Ereignis kann es noch fehlen
  if event == "AUCTION_HOUSE_SHOW" and C_Timer and C_Timer.After then
    C_Timer.After(0, update)
  else
    update()
  end
end

if CreateFrame then
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "BAG_UPDATE_DELAYED" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  ev:SetScript("OnEvent", function(_, event) SL.OnEvent(event) end)
end

-- Schritt oder Aufgaben ändern sich bei offenem Auktionshaus: Liste folgt oder verschwindet
local function follow()
  if SL.frame and SL.frame:IsShown() or (ns.Shopping and ns.Shopping.IsAHOpen()) then SL.OnEvent("STEP") end
end
if ns.On and ns.E then
  ns.On(ns.E.STEP_CHANGED, follow)
  ns.On(ns.E.TASKS_UPDATED, follow)
end
