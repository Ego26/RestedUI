local ADDON, ns = ...

-- Einstellungs-Popover am Zahnrad des Guide-Fensters: Gruppen aus OwnOptions.PopoverGroups;
-- Steuerelemente und Speichern wie im Optionsfenster.
local GW = ns.GuideWindow
local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local function L(key) return ns.L[key] end

local POP_W, POP_PAD = 300, 14

local function groupTitle(page, width, text)
  local f = CreateFrame("Frame", nil, page)
  f:SetSize(width, 22)
  f.text = W.Text(f, 12, "semibold", "headingMuted")
  f.text:SetPoint("BOTTOMLEFT", 0, 4)
  f.text:SetText(text)
  function f:Refresh() end
  return f
end

local function separator(page, width)
  local f = CreateFrame("Frame", nil, page)
  f:SetSize(width, 13)
  local line = GW.Hairline(f)
  line:SetPoint("LEFT", 0, 0); line:SetPoint("RIGHT", 0, 0)
  function f:Refresh() end
  return f
end

function GW:BuildSettings()
  local p = W.Panel(UIParent, Theme.RADIUS.card, "card", "border")
  W.Shadow(p, 14)
  p:SetFrameStrata("DIALOG")
  p:SetClampedToScreen(true)
  -- Breite wächst mit der Schriftgröße (Spieltest: bei „Groß“ Überlappungen)
  local popW = math.floor(POP_W * W.LayoutScale() + 0.5)
  p:SetWidth(popW)
  p:EnableMouse(true)
  -- immer seitlich am Fenster angeheftet, nicht frei verschiebbar (Spieltest: frei abgelegt landete es
  -- weit weg vom Fenster)
  p:Hide()
  _G.RestedUISettingsPopup = p
  -- Klick außerhalb schließt (wie ein App-Popover); Auswahllisten zählen als „innen“
  pcall(p.RegisterEvent, p, "GLOBAL_MOUSE_DOWN")
  p:SetScript("OnEvent", function(self, _, button)
    if not self:IsShown() or self:IsMouseOver() then return end
    if GW.gearButton and GW.gearButton:IsMouseOver() then return end
    -- Rechtsklick auf die Fokus-Leiste schaltet selbst um
    local bar = ns.FocusShown() and ns.FocusBar and ns.FocusBar.frame
    if bar and button == "RightButton" and ns.db.focus.rightClick ~= false and bar:IsMouseOver() then return end
    local list = _G.RestedUIOptionList
    if list and list:IsShown() and list:IsMouseOver() then return end
    self:Hide()
  end)
  tinsert(UISpecialFrames, "RestedUISettingsPopup")
  -- Regler losgelassen (Fenster skaliert): wieder seitlich ans Fenster
  p.Redock = function() GW:DockSettings() end

  local R, OO = ns.OptionRenderer, ns.OwnOptions
  local inner = popW - 2 * POP_PAD
  local page = R.NewPage(p, inner)
  page.rowH = math.floor(28 * W.FontScale() + 0.5) -- kompakter als im Optionsfenster (32), wächst mit der Schrift
  page:SetPoint("TOPLEFT", POP_PAD, -8)
  -- Guide wählen ganz oben (Nutzer-Kommentar: bei RestedXP über das Zahnrad, bei uns nicht zu finden)
  local choose = CreateFrame("Frame", nil, page)
  choose:SetSize(inner, 34)
  local chooseBtn = W.Button(choose, L("CHOOSE_GUIDE"), "primary", function()
    p:Hide()
    if ns.GuideMenu then ns.GuideMenu:Open(ns.FocusShown() and ns.FocusBar.frame or GW.titleButton) end
  end)
  chooseBtn:SetPoint("TOPLEFT", 0, -6); chooseBtn:SetPoint("RIGHT", choose, "RIGHT", 0, 0)
  function choose:Refresh() end
  page:Add(choose)
  page:Add(separator(page, inner))
  for gi, g in ipairs(OO.PopoverGroups()) do
    if gi > 1 then page:Add(separator(page, inner)) end
    page:Add(groupTitle(page, inner, L(g.title)))
    for _, key in ipairs(g.keys) do
      local it = OO.Find(key)
      if it then R:AddOwnItem(page, it, "popover") end
    end
  end
  page:Add(separator(page, inner))

  -- Fuß: zwei gleich breite Knöpfe
  local foot = CreateFrame("Frame", nil, page)
  foot:SetSize(inner, 28)
  local reset = W.Button(foot, L("RESET_SIZE"), "secondary", function() GW:ResetSize() end)
  reset:SetPoint("TOPLEFT", 0, 0); reset:SetPoint("RIGHT", foot, "CENTER", -4, 0)
  local all = W.Button(foot, L("OPT_ALL_SETTINGS"), "secondary", function()
    p:Hide()
    if ns.OptionsWindow then ns.OptionsWindow:Open() end
  end)
  all:SetPoint("TOPLEFT", foot, "TOP", 4, 0); all:SetPoint("RIGHT", 0, 0)
  function foot:Refresh() end
  page:Add(foot)

  p.page = page
  p:SetHeight(page.y + 8 + 6)
  return p
end

-- Zahnrad-Menü verwerfen und (falls offen) mit aktuellen Werten neu öffnen (z. B. nach Profilwechsel)
function GW:RebuildSettings()
  if not self.settings then return end
  local shown = self.settings:IsShown()
  self.settings:Hide()
  self.settings = nil
  if shown and self.gearButton then self:OpenSettings(self.gearButton) end
end

function GW:OpenSettings(anchor)
  local p = self.settings
  if not p then
    p = self:BuildSettings()
    self.settings = p
  end
  if p:IsShown() then p:Hide(); return end
  ns.db.window.popPoint = nil -- frühere, frei verschobene Lage gilt nicht mehr
  self:DockSettings(anchor)
  self:UpdateSettings()
  p:Show()
end

-- oben bündig seitlich am RestedUI-Fenster (wandert mit): rechts daneben, am rechten Bildschirmrand
-- links daneben; im Fokus ebenso an der Fokus-Leiste (darunter sitzt der Pfeil); ohne beides unter dem Zahnrad
function GW:DockSettings(anchor)
  local p = self.settings
  if not p then return end
  anchor = anchor or self.gearButton
  p:ClearAllPoints()
  local win = ns.FocusShown() and ns.FocusBar and ns.FocusBar.frame or self.frame
  if win and win:IsShown() and win:GetLeft() then
    local r = win:GetEffectiveScale() / p:GetEffectiveScale()
    local side = VM.DockSide(win:GetLeft() * r, win:GetRight() * r, p:GetWidth(), UIParent:GetWidth())
    if side == "right" then
      p:SetPoint("TOPLEFT", win, "TOPRIGHT", VM.DOCK_GAP, 0)
    else
      p:SetPoint("TOPRIGHT", win, "TOPLEFT", -VM.DOCK_GAP, 0)
    end
    return
  end
  if not anchor then p:SetPoint("CENTER"); return end
  local ratio = anchor:GetEffectiveScale() / p:GetEffectiveScale()
  local side = VM.PopoverSide((anchor:GetLeft() or 0) * ratio, (anchor:GetRight() or 0) * ratio, p:GetWidth(),
    UIParent:GetWidth())
  if side == "right" then
    p:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -8)
  else
    p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
  end
end

function GW:UpdateSettings()
  local p = self.settings
  if p and p.page then p.page:RefreshValues() end
end
