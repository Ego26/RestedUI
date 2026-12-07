local ADDON, ns = ...

-- Tooltip-Karte für Kartenpunkte (Spieltest: „besser und moderner“, wie Zygor/RestedXP, aber im
-- RestedUI-Stil): Titel, Aufgaben mit Symbol, Weg-Hinweis, Fußzeile mit Entfernung · Zeit und
-- „Klicken: Schritt öffnen“. Eigener Rahmen statt GameTooltip; Inhalt aus ViewModel.PinTip.
local MapTip = {}
ns.MapTip = MapTip

local W = ns.W
local PAD, GAP, BADGE = 12, 6, 18
local MIN_W, MAX_W = 190, 300

local function create()
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetFrameStrata("TOOLTIP")
  f:SetClampedToScreen(true)
  f:EnableMouse(false)
  f:Hide()
  W.Decorate(f, 10, "bg", "border", 0.97)
  W.Shadow(f, 12, 0.5)
  f.title = W.Text(f, 13, "semibold", "heading")
  f.sep = f:CreateTexture(nil, "ARTWORK")
  f.sep:SetColorTexture(ns.Theme.RGBA("sep"))
  f.sep:SetHeight(1)
  f.foot = W.Text(f, 11, "semibold", "muted")
  f.foot:SetWordWrap(false)
  f.click = W.Text(f, 11, "semibold", "gold")
  f.click:SetWordWrap(false)
  f.click:SetJustifyH("RIGHT")
  f.rows = {}
  return f
end

local function row(f, i)
  local r = f.rows[i]
  if not r then
    r = { badge = W.Badge(f, BADGE), text = W.Text(f, 12, "regular", "text") }
    r.badge:SetSize(BADGE, BADGE)
    f.rows[i] = r
  end
  return r
end

-- natürliche Breite eines Textes (ohne Umbruch)
local function natural(fs)
  fs:SetWidth(0)
  return fs:GetStringWidth() or 0
end

-- Texte setzen und messen → Innenbreite, Breite der Fußzeile, Klick-Hinweis (Text oder nil)
local function measure(f, title, lines, footer, clickable)
  f.title:SetText(title or "")
  local want = natural(f.title)
  for i, l in ipairs(lines) do
    local r = row(f, i)
    r.text:SetText(l.text or "")
    r.text:SetTextColor(ns.Theme.RGBA(l.textColor or (l.header and "gold") or "text"))
    if not l.header then r.badge:SetKind(l.kind or "goto") end
    -- Fundgebiet: Symbol in der Farbe seines Flecks
    if l.color then
      r.badge:SetFill(l.color, 0.18)
      r.badge.icon:SetVertexColor(ns.Theme.RGBA(l.color))
      r.badge.glyph:SetTextColor(ns.Theme.RGBA(l.color))
    end
    want = math.max(want, (l.header and 0 or BADGE + 8) + natural(r.text))
  end
  f.foot:SetText(footer or "")
  -- clickable: true → „Klicken: Schritt öffnen“, Text → dieser Hinweis
  if clickable == true then clickable = ns.L.MAP_TIP_CLICK end
  f.click:SetText(clickable or "")
  local footW = (footer and natural(f.foot) or 0) + (clickable and natural(f.click) or 0)
  want = math.max(want, footW + ((footer and clickable) and 16 or 0))
  return math.floor(math.min(MAX_W, math.max(MIN_W, want)) + 0.5), footW, clickable
end

-- Zeilen ab y untereinander → neues y
local function placeRows(f, lines, inner, y)
  for i, r in ipairs(f.rows) do
    local l = lines[i]
    r.badge:SetShown(l ~= nil and not l.header)
    r.text:SetShown(l ~= nil)
    if l and l.header then
      -- Kopfzeile eines Schritts (zusammengelegter Punkt): ohne Symbol, Abstand zum vorigen Schritt
      y = y + (i > 1 and GAP * 2 or GAP)
      r.text:SetWidth(inner)
      r.text:ClearAllPoints()
      r.text:SetPoint("TOPLEFT", PAD, -y)
      y = y + r.text:GetStringHeight()
    elseif l then
      y = y + GAP
      r.text:SetWidth(inner - BADGE - 8)
      -- Symbol auf Höhe der ersten Zeile wie im Guide-Fenster (Spieltest: bei mehrzeiligen Aufgaben saß
      -- der Punkt mittig neben dem Absatz)
      local th = r.text:GetStringHeight() or 0
      local _, size = r.text:GetFont()
      local line = math.min(th, size or th)
      local textTop = math.max(0, (BADGE - line) / 2)
      r.badge:ClearAllPoints()
      r.badge:SetPoint("TOPLEFT", PAD, -y)
      r.text:ClearAllPoints()
      r.text:SetPoint("TOPLEFT", PAD + BADGE + 8, -(y + textTop))
      y = y + math.max(BADGE, textTop + th)
    end
  end
  return y
end

-- Trenner, Fußzeile (Entfernung · Zeit) und Klick-Hinweis ab y → neues y
local function placeFooter(f, footer, clickable, footW, inner, y)
  local hasText = footer ~= nil and footer ~= ""
  local hasFoot = hasText or clickable
  f.sep:SetShown(hasFoot)
  f.foot:SetShown(hasFoot)
  f.click:SetShown(hasFoot)
  if not hasFoot then return y end
  y = y + 10
  f.sep:ClearAllPoints()
  f.sep:SetPoint("TOPLEFT", PAD, -y)
  f.sep:SetPoint("TOPRIGHT", -PAD, -y)
  y = y + 9
  f.foot:ClearAllPoints()
  f.foot:SetPoint("TOPLEFT", PAD, -y)
  f.click:ClearAllPoints()
  -- passen Fußzeile und Klick-Hinweis nicht nebeneinander, kommt der Hinweis darunter
  -- (Spieltest: „Wegpunkt 3 von 5 dieses Schritts“ lief in „Klicken: Schritt öffnen“)
  if hasText and clickable and footW + 16 > inner then
    f.foot:SetWidth(inner)
    y = y + f.foot:GetStringHeight() + 4
    f.click:SetPoint("TOPRIGHT", -PAD, -y)
    return y + f.click:GetStringHeight()
  end
  f.click:SetPoint("TOPRIGHT", -PAD, -y)
  return y + math.max(f.foot:GetStringHeight(), f.click:GetStringHeight())
end

-- owner: Kartenpunkt; title/lines/footer aus PinTip; clickable → Klick-Hinweis zeigen
function MapTip:Show(owner, title, lines, footer, clickable)
  local f = self.frame or create()
  self.frame = f
  lines = lines or {}
  local inner, footW
  inner, footW, clickable = measure(f, title, lines, footer, clickable)

  -- Aufbau von oben: Titel, Zeilen, Trenner + Fußzeile
  f.title:SetWidth(inner)
  f.title:ClearAllPoints()
  f.title:SetPoint("TOPLEFT", PAD, -PAD)
  local y = placeRows(f, lines, inner, PAD + f.title:GetStringHeight())
  y = placeFooter(f, footer, clickable, footW, inner, y)
  f:SetSize(inner + PAD * 2, y + PAD)

  f:ClearAllPoints()
  f:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 6, 4)
  f:Show()
end

function MapTip:Hide()
  if self.frame then self.frame:Hide() end
end
