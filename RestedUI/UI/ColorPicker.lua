local ADDON, ns = ...

-- Farbwähler im Modern-Look (Nutzer: „Farbauswahl-Fenster in RestedUI-Skin, nur beim Blizzard-Skin das des
-- Spiels“). Farbrad und Helligkeitsbalken zeichnet das Spiel selbst (ColorSelect); Fenster, Palette, Vorschau
-- „vorher/jetzt“, Hex-Feld und Knöpfe sind RestedUI. Ein eigenes Fenster statt das des Spiels umzufärben: das
-- teilen sich alle Addons.
local CP = {}
ns.ColorPicker = CP

local WHITE = "Interface\\Buttons\\WHITE8X8"
local WHEEL, BAR, GAP, PAD = 136, 20, 16, 16

-- Schnellwahl aus der Addon-Palette
CP.PALETTE = { "gold", "white", "areaBlue", "areaViolet", "areaRed", "warn", "teal" }

-- „#E6B24C“, „ff5722“, mit Leerzeichen → r, g, b; sonst nil
function CP.ParseHex(text)
  if type(text) ~= "string" then return nil end
  return ns.Theme.HexRGB((text:gsub("%s", ""):gsub("^#", ""):lower()))
end

-- neben das Fenster, auf die Seite mit mehr Platz
function CP.Side(panelCenterX, screenW)
  return panelCenterX < screenW / 2 and "RIGHT" or "LEFT"
end

-- Sitzung: alte Farbe merken, beim Ziehen melden, Abbrechen stellt zurück; onDone genau einmal.
-- o = { r, g, b, a?, hasAlpha?, onChange(r, g, b, a), onDone() }
local Session = {}
Session.__index = Session

function CP.Session(o)
  local a = o.hasAlpha and (o.a or 1) or nil
  return setmetatable({ o = o, old = { o.r or 1, o.g or 1, o.b or 1, a },
                        cur = { o.r or 1, o.g or 1, o.b or 1, a }, changed = false }, Session)
end

function Session:Current() return self.cur[1], self.cur[2], self.cur[3], self.cur[4] end

function Session:Set(r, g, b, a)
  if self.closed then return end
  local cur = self.cur
  cur[1], cur[2], cur[3] = r, g, b
  if self.o.hasAlpha and a then cur[4] = a end
  self.changed = true
  if self.o.onChange then self.o.onChange(cur[1], cur[2], cur[3], cur[4]) end
end

function Session:finish()
  if self.closed then return false end
  self.closed = true
  if self.o.onDone then pcall(self.o.onDone) end
  return true
end

function Session:Accept() self:finish() end

function Session:Cancel()
  if self.closed then return end
  if self.changed and self.o.onChange then
    local old = self.old
    pcall(self.o.onChange, old[1], old[2], old[3], old[4])
  end
  self:finish()
end

-- Fenster ---------------------------------------------------------------------------------------------
local function L(k) return ns.L[k] end

local function swatch(parent, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  local ring = b:CreateTexture(nil, "ARTWORK")
  ring:SetTexture(ns.Theme.TEX.circle)
  ring:SetAllPoints()
  ring:SetVertexColor(ns.Theme.RGBA("border"))
  local fill = b:CreateTexture(nil, "OVERLAY")
  fill:SetTexture(ns.Theme.TEX.circle)
  fill:SetPoint("TOPLEFT", 2, -2)
  fill:SetPoint("BOTTOMRIGHT", -2, 2)
  b.fill = fill
  return b
end

function CP:Build()
  if self.frame then return self.frame end
  local W, Theme = ns.W, ns.Theme
  local f = W.Panel(UIParent, Theme.RADIUS.window, "bg", "border")
  W.Shadow(f, 18)
  f:SetSize(PAD * 2 + WHEEL + GAP + BAR + GAP + 88, 300)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() f:StartMoving() end)
  f:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
  f:Hide()
  _G.RestedUIColorPicker = f
  table.insert(UISpecialFrames, "RestedUIColorPicker") -- Esc = Abbrechen (über OnHide)
  f:SetScript("OnHide", function() CP.OnHidden() end)
  self.frame = f

  local title = W.Text(f, 14, "semibold", "heading")
  title:SetPoint("TOPLEFT", PAD, -14)
  title:SetText(L("COLOR_PICK_TITLE"))
  local close = W.Button(f, "×", "icon", function() CP.Finish(false) end)
  close:SetPoint("TOPRIGHT", -10, -8)

  -- Farbrad und Helligkeit: das Spiel zeichnet beides in die Texturen
  local cs = CreateFrame("ColorSelect", nil, f)
  cs:SetPoint("TOPLEFT", PAD, -44)
  cs:SetSize(WHEEL + GAP + BAR, WHEEL)
  local wheel = cs:CreateTexture(nil, "ARTWORK")
  wheel:SetSize(WHEEL, WHEEL)
  wheel:SetPoint("TOPLEFT")
  cs:SetColorWheelTexture(wheel)
  local wheelThumb = cs:CreateTexture(nil, "OVERLAY")
  wheelThumb:SetTexture(Theme.TEX.ring)
  wheelThumb:SetSize(14, 14)
  cs:SetColorWheelThumbTexture(wheelThumb)
  local bar = cs:CreateTexture(nil, "ARTWORK")
  bar:SetSize(BAR, WHEEL)
  bar:SetPoint("LEFT", wheel, "RIGHT", GAP, 0)
  cs:SetColorValueTexture(bar)
  local barThumb = cs:CreateTexture(nil, "OVERLAY")
  barThumb:SetTexture(WHITE)
  barThumb:SetSize(BAR + 8, 3)
  cs:SetColorValueThumbTexture(barThumb)
  cs:SetScript("OnColorSelect", function(sel)
    if CP.updating or not CP.session then return end
    local r, g, b = sel:GetColorRGB()
    CP.session:Set(r, g, b)
    CP:ShowValues(true)
  end)
  f.select = cs

  -- rechts: vorher/jetzt und Hex
  local side = CreateFrame("Frame", nil, f)
  side:SetPoint("TOPLEFT", cs, "TOPRIGHT", GAP, 0)
  side:SetSize(88, WHEEL)
  local box = W.Panel(side, Theme.RADIUS.button, "surface", "border")
  box:SetPoint("TOPLEFT")
  box:SetSize(88, 52)
  local before = box:CreateTexture(nil, "OVERLAY")
  before:SetTexture(WHITE)
  before:SetPoint("TOPLEFT", 4, -4); before:SetPoint("BOTTOMRIGHT", box, "BOTTOM", 0, 4)
  local now = box:CreateTexture(nil, "OVERLAY")
  now:SetTexture(WHITE)
  now:SetPoint("TOPLEFT", box, "TOP", 0, -4); now:SetPoint("BOTTOMRIGHT", -4, 4)
  f.before, f.now = before, now
  -- Klick auf „vorher“: alte Farbe zurück
  local back = CreateFrame("Button", nil, box)
  back:SetPoint("TOPLEFT", before); back:SetPoint("BOTTOMRIGHT", before)
  back:SetScript("OnClick", function()
    local s = CP.session
    if s then s:Set(s.old[1], s.old[2], s.old[3], s.old[4]); CP:ShowValues() end
  end)
  local labels = W.Text(side, 10, "regular", "muted")
  labels:SetPoint("TOP", box, "BOTTOM", 0, -4)
  labels:SetText(L("COLOR_BEFORE_NOW"))

  local hexBg = W.Panel(side, Theme.RADIUS.button, "surface", "border")
  hexBg:SetSize(88, 24)
  hexBg:SetPoint("TOP", labels, "BOTTOM", 0, -10)
  local hash = W.Text(hexBg, 12, "regular", "muted")
  hash:SetPoint("LEFT", 7, 0)
  hash:SetText("#")
  local e = CreateFrame("EditBox", nil, hexBg)
  e:SetPoint("TOPLEFT", 18, -3); e:SetPoint("BOTTOMRIGHT", -6, 3)
  e:SetAutoFocus(false)
  e:SetMaxLetters(7)
  W.TrackFont(e, 12, "regular")
  e:SetTextColor(Theme.RGBA("text"))
  -- gültiger Wert wirkt sofort (beim Tippen), Esc/Enter verlässt das Feld
  e:SetScript("OnTextChanged", function(self, user)
    if not (user and CP.session) then return end
    local r, g, b = CP.ParseHex(self:GetText())
    if r then CP.session:Set(r, g, b); CP:ShowValues(false, true) end
  end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); CP:ShowValues() end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus(); CP:ShowValues() end)
  f.hex = e

  -- Deckkraft (nur wo erlaubt)
  local alpha = CreateFrame("Slider", nil, f)
  alpha:SetOrientation("HORIZONTAL")
  alpha:EnableMouse(true)
  alpha:SetMinMaxValues(0, 1)
  alpha:SetValueStep(0.01)
  alpha:SetSize(WHEEL + GAP + BAR + GAP + 88 - 70, 16)
  alpha:SetPoint("TOPLEFT", cs, "BOTTOMLEFT", 70, -14)
  local track = alpha:CreateTexture(nil, "BACKGROUND")
  track:SetTexture(WHITE)
  track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
  track:SetVertexColor(Theme.RGBA("surface"))
  alpha:SetThumbTexture(Theme.TEX.circle)
  local thumb = alpha:GetThumbTexture()
  thumb:SetSize(14, 14)
  thumb:SetVertexColor(Theme.RGBA("gold"))
  local alphaLabel = W.Text(f, 12, "regular", "text")
  alphaLabel:SetPoint("RIGHT", alpha, "LEFT", -10, 0)
  alphaLabel:SetText(L("OPACITY"))
  alpha:SetScript("OnValueChanged", function(_, v)
    if CP.updating or not CP.session then return end
    local r, g, b = CP.session:Current()
    CP.session:Set(r, g, b, v)
    CP:ShowValues(true)
  end)
  f.alpha, f.alphaLabel = alpha, alphaLabel

  -- Palette
  f.swatches = {}
  for i, token in ipairs(CP.PALETTE) do
    local s = swatch(f, 20)
    s.fill:SetVertexColor(Theme.RGBA(token))
    s:SetScript("OnClick", function()
      if not CP.session then return end
      local r, g, b = Theme.RGBA(token)
      CP.session:Set(r, g, b)
      CP:ShowValues()
    end)
    f.swatches[i] = s
  end

  local ok = W.Button(f, L("COLOR_APPLY"), "primary", function() CP.Finish(true) end)
  ok:SetSize(110, 28)
  ok:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  local cancel = W.Button(f, L("COLOR_CANCEL"), "secondary", function() CP.Finish(false) end)
  cancel:SetSize(110, 28)
  cancel:SetPoint("RIGHT", ok, "LEFT", -8, 0)
  f.ok, f.cancel = ok, cancel
  return f
end

-- Anzeige an die Sitzung angleichen; fromWheel: Rad/Regler nicht zurücksetzen (sonst springt der Griff),
-- fromHex: Feld nicht überschreiben, während man tippt
function CP:ShowValues(fromWheel, fromHex)
  local f, s = self.frame, self.session
  if not (f and s) then return end
  local r, g, b, a = s:Current()
  local o = s.old
  f.before:SetVertexColor(o[1], o[2], o[3], o[4] or 1)
  f.now:SetVertexColor(r, g, b, a or 1)
  self.updating = true
  if not fromWheel then
    f.select:SetColorRGB(r, g, b)
    if a then f.alpha:SetValue(a) end
  end
  if not fromHex then f.hex:SetText(ns.Theme.RGBHex(r, g, b):upper()) end
  self.updating = false
end

-- Palette und Deckkraft unten anordnen (mit/ohne Deckkraft-Regler)
local function layout(f, hasAlpha)
  f.alpha:SetShown(hasAlpha); f.alphaLabel:SetShown(hasAlpha)
  local y = -(44 + WHEEL + (hasAlpha and 44 or 18))
  for i, s in ipairs(f.swatches) do
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", PAD + (i - 1) * 28, y)
  end
  f:SetHeight(-y + 20 + 16 + 28 + PAD)
end

-- äußerstes Fenster unter UIParent, aus dem geöffnet wurde (anchor: eine Zeile darin; Optionsfenster oder
-- Zahnrad-Menü)
local function ownerOf(anchor)
  local panel = type(anchor) == "table" and anchor or nil
  while panel do
    local okP, parent = pcall(function() return panel:GetParent() end)
    if not (okP and type(parent) == "table") or parent == UIParent then break end
    panel = parent
  end
  return panel
end

-- neben dieses Fenster
local function place(f, panel)
  f:ClearAllPoints()
  local okC, cx = pcall(function() return panel:GetCenter() end)
  local okW, sw = pcall(function() return UIParent:GetWidth() end)
  local okS, ratio = pcall(function() return panel:GetEffectiveScale() / UIParent:GetEffectiveScale() end)
  if not (panel and okC and cx and okW and sw and sw > 0 and okS and ratio) then f:SetPoint("CENTER"); return end
  if CP.Side(cx * ratio, sw) == "RIGHT" then
    f:SetPoint("TOPLEFT", panel, "TOPRIGHT", 12, 0)
  else
    f:SetPoint("TOPRIGHT", panel, "TOPLEFT", -12, 0)
  end
end

-- o = { r, g, b, a?, hasAlpha?, anchor?, onChange(r, g, b, a), onDone() }
function CP.Open(o)
  -- schon offen (anderes Farbfeld): die bisherige Wahl gilt
  if CP.session then CP.Finish(true) end
  local f = CP:Build()
  CP.session = CP.Session(o)
  layout(f, o.hasAlpha and true or false)
  local owner = ownerOf(o.anchor)
  place(f, owner)
  -- Spieltest: Einstellungen geschlossen, der Farbwähler blieb stehen → schließt mit (wie Abbrechen/Esc);
  -- je Fenster nur ein Beobachter
  CP.owner = owner
  CP.watched = CP.watched or setmetatable({}, { __mode = "k" })
  if owner and not CP.watched[owner] and owner.HookScript then
    CP.watched[owner] = true
    owner:HookScript("OnHide", function(self) if CP.owner == self then CP.Finish(false) end end)
  end
  CP:ShowValues()
  f:Show()
  f:Raise()
end

-- true = Übernehmen, false = Abbrechen
function CP.Finish(accept)
  local s = CP.session
  if not s then return end
  CP.session = nil
  if accept then s:Accept() else s:Cancel() end
  if CP.frame and CP.frame:IsShown() then CP.frame:Hide() end
end

-- Fenster versteckt (Esc, Schließen der Oberfläche): ohne Bestätigung = Abbrechen
function CP.OnHidden()
  local s = CP.session
  if not s then return end
  CP.session = nil
  s:Cancel()
end
