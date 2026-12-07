local ADDON, ns = ...

-- Optionsfenster: Navigation links (Schnellzugriff, RestedUI-Bereiche, übersprungene Quests,
-- RestedXP-Reiter), Inhalt rechts (scrollbar).
local OW = {}
ns.OptionsWindow = OW

local W, Theme = ns.W, ns.Theme
local WIDTH, HEIGHT, NAV_W, HEADER_H = 760, 540, 200, 52
local CONTENT_W = WIDTH - NAV_W - 56

function OW:Create()
  if self.frame then return self.frame end
  local f = W.Panel(UIParent, Theme.RADIUS.window, "bg", "border")
  W.Shadow(f, 18)
  f:SetSize(WIDTH, HEIGHT)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:Hide()
  _G.RestedUIOptions = f
  tinsert(UISpecialFrames, "RestedUIOptions")
  self.frame = f

  local header = CreateFrame("Frame", nil, f)
  header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:SetHeight(HEADER_H)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() f:StartMoving() end)
  header:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
  -- Der Kopf ist 52 px hoch: genug Platz fuer das volle Symbol K3.
  local logo = header:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(Theme.TEX.logo)
  logo:SetSize(36, 36)
  logo:SetPoint("LEFT", 12, 0)
  local title = W.Text(header, 15, "semibold", "heading")
  title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
  title:SetText(ns.L.OPT_TITLE)
  local close = W.Button(header, "×", "icon", function() f:Hide() end)
  close:SetPoint("RIGHT", -14, 0)
  -- Version und Urheber dezent im Kopf (immer sichtbar)
  local credit = W.Text(header, 11, "regular", "muted")
  credit:SetPoint("RIGHT", close, "LEFT", -12, 0)
  credit:SetJustifyH("RIGHT")
  credit:SetWordWrap(false)
  credit:SetText("v" .. ns.Version() .. " · " .. ns.L.INFO_BY)

  -- Navigation: scrollt, wenn die Einträge nicht ins Fenster passen (Spieltest: unten lief die Liste heraus)
  local navFrame = CreateFrame("ScrollFrame", nil, f)
  navFrame:SetPoint("TOPLEFT", 12, -HEADER_H)
  navFrame:SetPoint("BOTTOMLEFT", 12, 12)
  navFrame:SetWidth(NAV_W)
  local nav = CreateFrame("Frame", nil, navFrame)
  nav:SetSize(NAV_W, 1)
  navFrame:SetScrollChild(nav)
  navFrame:EnableMouseWheel(true)
  navFrame:SetScript("OnMouseWheel", function(sf, delta)
    local maxScroll = math.max(0, (nav.contentHeight or 0) - sf:GetHeight())
    sf:SetVerticalScroll(math.max(0, math.min(maxScroll, sf:GetVerticalScroll() - delta * 40)))
  end)
  nav.buttons = {}
  self.nav, self.navFrame = nav, navFrame
  self.navDecor = W.ScrollDecor(navFrame, function() return nav.contentHeight end, "bg")

  local sep = f:CreateTexture(nil, "ARTWORK")
  sep:SetTexture("Interface\\Buttons\\WHITE8X8")
  sep:SetVertexColor(Theme.RGBA("sep"))
  sep:SetWidth(1)
  sep:SetPoint("TOPLEFT", navFrame, "TOPRIGHT", 8, 0)
  sep:SetPoint("BOTTOMLEFT", navFrame, "BOTTOMRIGHT", 8, 0)

  -- Inhalt
  local scroll = CreateFrame("ScrollFrame", nil, f)
  scroll:SetPoint("TOPLEFT", navFrame, "TOPRIGHT", 24, -4)
  scroll:SetPoint("BOTTOMRIGHT", -6, 12) -- 12 px rechts frei für den Scrollbalken
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(sf, delta)
    local child = sf:GetScrollChild()
    local maxScroll = math.max(0, (child and child:GetHeight() or 0) - sf:GetHeight())
    sf:SetVerticalScroll(math.max(0, math.min(maxScroll, sf:GetVerticalScroll() - delta * 40)))
  end)
  self.scroll = scroll
  self.scrollDecor = W.ScrollDecor(scroll, function()
    local child = scroll:GetScrollChild()
    return child and child:GetHeight() or 0
  end, "bg")

  ns.Adapter:OnRXPOptionsChanged(function()
    if OW.suppress then return end
    if f:IsShown() and OW.current and OW.current:find("^rxp:") then OW:Select(OW.current) end
  end)
  f:SetScript("OnShow", function() OW:BuildNav(); OW:Select(OW.current or "quick") end)
  return f
end

local function navButton(nav, i)
  local b = nav.buttons[i]
  if b then return b end
  b = CreateFrame("Button", nil, nav)
  b:SetHeight(26)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints()
  b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
  b.hl:SetVertexColor(Theme.RGBA("gold", 0.08))
  b.bar = b:CreateTexture(nil, "ARTWORK")
  b.bar:SetTexture("Interface\\Buttons\\WHITE8X8")
  b.bar:SetVertexColor(Theme.RGBA("gold"))
  b.bar:SetWidth(3)
  b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT")
  b.text = W.Text(b, 12, "regular", "text")
  b.text:SetPoint("LEFT", 12, 0)
  b.text:SetPoint("RIGHT", -6, 0)
  b.text:SetWordWrap(false)
  b:SetScript("OnClick", function(self) if self.entry and self.entry.key then OW:Select(self.entry.key) end end)
  nav.buttons[i] = b
  return b
end

function OW:BuildNav()
  local L = ns.L
  local entries = { { key = "quick", text = L.OPT_QUICK }, { header = L.OPT_RESTEDUI } }
  self.entries = {}
  for _, s in ipairs(ns.OwnOptions.Sections()) do
    entries[#entries + 1] = { key = "own:" .. s.key, text = L[s.title], section = s }
  end
  entries[#entries + 1] = { key = "skipped", text = L.OPT_SKIPPED }
  -- eigene Profile, unabhängig von RestedXP: „Standard“ für alle Charaktere oder eigene
  if ns.Profiles and ns.Profiles.OptionsTable() then
    entries[#entries + 1] = { key = "profiles", text = L.OPT_PROFILES }
  end
  entries[#entries + 1] = { key = "info", text = L.OPT_INFO }
  entries[#entries + 1] = { header = L.OPT_RESTEDXP }
  local app, opts = ns.Adapter:GetRXPOptions()
  if opts then
    for _, g in ipairs(ns.AceModel.Groups(opts, app)) do
      -- getrennte Profile klar benennen (Spieltest: zwei gleich aussehende „Profile“ verwirrten)
      local text = g.key == "profiles" and L.OPT_RXP_PROFILES or g.name
      entries[#entries + 1] = { key = "rxp:" .. g.key, text = text, path = g.path }
    end
  else
    entries[#entries + 1] = { text = L.OPT_LOADING }
  end

  local y = 0
  for i = 1, math.max(#entries, #self.nav.buttons) do
    local b = navButton(self.nav, i)
    local e = entries[i]
    if e then
      b.entry = e
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", 0, -y)
      b:SetPoint("RIGHT", self.nav, "RIGHT", 0, 0)
      if e.header then
        b.text:SetText(e.header)
        b.text:SetTextColor(Theme.RGBA("muted"))
        b:EnableMouse(false)
        y = y + 30
      elseif e.note then
        b.text:SetText(e.note)
        b.text:SetTextColor(Theme.RGBA("warn"))
        b:EnableMouse(false)
        y = y + 26
      else
        b.text:SetText(e.text)
        b.text:SetTextColor(Theme.RGBA("text"))
        b:EnableMouse(e.key ~= nil)
        y = y + 26
      end
      b.bar:Hide()
      b:Show()
      if e.key then self.entries[e.key] = e end
    else
      b:Hide()
    end
  end
  self.nav.contentHeight = y
  self.nav:SetHeight(math.max(1, y))
  local maxScroll = math.max(0, y - (self.navFrame:GetHeight() or 0))
  if self.navFrame:GetVerticalScroll() > maxScroll then self.navFrame:SetVerticalScroll(maxScroll) end
  if self.navDecor then self.navDecor:Update() end
end

function OW:Select(key)
  local entry = self.entries and self.entries[key]
  if not entry then key, entry = "quick", self.entries and self.entries.quick end
  -- Neuaufbau derselben Seite: Scroll-Position behalten
  local keepScroll = (key == self.current and self.page) and self.scroll:GetVerticalScroll() or nil
  self.current = key
  for _, b in ipairs(self.nav.buttons) do
    b.bar:SetShown(b.entry and b.entry.key == key and true or false)
  end
  if self.page then self.page:Hide() end
  local R = ns.OptionRenderer
  local page
  local ok, err = pcall(function()
    if key == "quick" then
      page = R:RenderQuick(self.scroll, CONTENT_W)
    elseif key == "skipped" then
      page = R:RenderSkipped(self.scroll, CONTENT_W)
    elseif key == "info" then
      page = R:RenderInfo(self.scroll, CONTENT_W)
    elseif key == "profiles" then
      -- AceDBOptions-Seite, schlank: kurzer Satz statt der langen Erklärungen (eigene Kopie)
      local tbl = ns.Profiles.LeanOptions(ns.Profiles.OptionsTable(), ns.L.PROFILE_INTRO)
      page = R:RenderRXPGroup(self.scroll, CONTENT_W, "RestedUI", { type = "group", args = { profiles = tbl } },
        { "profiles" })
    elseif key:find("^own:") then
      page = R:RenderOwnSection(self.scroll, CONTENT_W, entry.section)
    elseif key:find("^rxp:") then
      local app, opts = ns.Adapter:GetRXPOptions()
      if opts then page = R:RenderRXPGroup(self.scroll, CONTENT_W, app, opts, entry.path) end
    end
  end)
  if not ok and ns.ReportError then ns.ReportError(err) end
  if not page then return end
  page.onRebuild = function() OW:Select(key) end
  self.page = page
  self.scroll:SetScrollChild(page)
  page:Show()
  local maxScroll = math.max(0, page:GetHeight() - self.scroll:GetHeight())
  self.scroll:SetVerticalScroll(math.min(keepScroll or 0, maxScroll))
  self.scrollDecor:Update()
end

function OW:Toggle()
  local f = self:Create()
  f:SetShown(not f:IsShown())
end

function OW:Open(key)
  local f = self:Create()
  if key then self.current = key end
  if f:IsShown() then self:Select(self.current or "quick") else f:Show() end
end
