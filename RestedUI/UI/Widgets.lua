local ADDON, ns = ...

-- Themed Bausteine. Alle Konstruktoren liefern normale WoW-Frames.
local W = {}
ns.W = W

local Theme = ns.Theme
local TEX_SIZE = 64
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function noSnap(tex)
  if tex.SetSnapToPixelGrid then
    tex:SetSnapToPixelGrid(false)
    tex:SetTexelSnappingBias(0)
  end
end

-- Eigene Symbole gibt es in festen Pixelgrößen (tools/gen_textures.lua). Spieltest: 64 px auf ~13 px wirkte
-- pixelig, mit Filter TRILINEAR verschwommen, 16 px auf 12,6 px immer noch unscharf. Scharf ist nur 1:1:
-- die nächstgrößere Fassung nehmen (12 px verloren Details wie die Punkte der Sprechblase) und so groß
-- anzeigen, dass sie genau so viele Bildschirmpixel ergibt (Bildschirmpixel je Einheit = effektive
-- Skalierung × Bildschirmhöhe / 768). Fremde Texturen bleiben.
W.ICON_PX = { 12, 14, 16, 20, 24, 32, 64 }

-- → Pfad der Fassung, ihre Größe in Bildschirmpixeln
function W.IconVariant(path, size, effectiveScale, physicalHeight)
  if type(path) ~= "string" or not path:find("icon_%a+$") then return path end
  local want = size or 64
  if effectiveScale and effectiveScale > 0 and physicalHeight and physicalHeight > 0 then
    want = want * effectiveScale * physicalHeight / 768
  end
  local best = W.ICON_PX[#W.ICON_PX]
  for _, v in ipairs(W.ICON_PX) do
    if v >= want - 0.05 then best = v; break end -- Rundungsrest: 14,0 bleibt 14
  end
  return best == 64 and path or (path .. "_" .. best), best
end

-- size: gewünschte Größe in Einheiten; setzt Textur und Größe (1:1 in Bildschirmpixeln) und rastet am
-- Pixelraster ein
W.icons = setmetatable({}, { __mode = "k" }) -- Symbol-Texturen für Skalierungswechsel (W.FitBorders)
function W.SetIcon(tex, path, size)
  W.icons[tex] = { path, size }
  local okS, scale = pcall(tex.GetEffectiveScale, tex)
  scale = okS and tonumber(scale) or nil
  local ph
  if GetPhysicalScreenSize then _, ph = GetPhysicalScreenSize() end
  local file, px = W.IconVariant(path, size, scale, ph)
  tex:SetTexture(file)
  if px and scale and scale > 0 and ph and ph > 0 then
    local units = px * 768 / ph / scale
    tex:SetSize(units, units)
  elseif size then
    tex:SetSize(size, size)
  end
  if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(true) end
end

-- 9-Slice aus einer 64x64-Rundrechteck-Textur -------------------------------
local function placeCorners(s, anchor, inset)
  s.TL:ClearAllPoints(); s.TL:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
  s.TR:ClearAllPoints(); s.TR:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -inset, -inset)
  s.BL:ClearAllPoints(); s.BL:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", inset, inset)
  s.BR:ClearAllPoints(); s.BR:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
end

-- Breite des Randstreifens in Einheiten des Rahmens: mindestens ein Bildschirmpixel. Der Rand ist der
-- Streifen zwischen Rand- und Füllfläche; schmaler als ein Pixel trifft er an manchen Kanten keinen
-- (Spieltest: rechter Goldrand am Porträt fehlte, die Ecken – Rand in der Textur – blieben)
function W.PixelInset(effectiveScale, physicalHeight)
  if not (effectiveScale and effectiveScale > 0 and physicalHeight and physicalHeight > 0) then return 1 end
  return math.max(1, 768 / physicalHeight / effectiveScale)
end
local function createSlices(frame, path, radius, layer, sublevel, inset, anchor)
  local f = radius / TEX_SIZE
  local s = {}
  anchor = anchor or frame -- Ecken an einer Fläche des Rahmens statt am Rahmen selbst
  local function tex(l, r, t, b)
    local x = frame:CreateTexture(nil, layer, nil, sublevel)
    x:SetTexture(path)
    x:SetTexCoord(l, r, t, b)
    noSnap(x)
    return x
  end
  s.TL = tex(0, f, 0, f); s.TL:SetSize(radius, radius)
  s.TR = tex(1 - f, 1, 0, f); s.TR:SetSize(radius, radius)
  s.BL = tex(0, f, 1 - f, 1); s.BL:SetSize(radius, radius)
  s.BR = tex(1 - f, 1, 1 - f, 1); s.BR:SetSize(radius, radius)
  placeCorners(s, anchor, inset)
  s.T = tex(f, 1 - f, 0, f); s.T:SetPoint("TOPLEFT", s.TL, "TOPRIGHT"); s.T:SetPoint("BOTTOMRIGHT", s.TR, "BOTTOMLEFT")
  s.B = tex(f, 1 - f, 1 - f, 1); s.B:SetPoint("TOPLEFT", s.BL, "TOPRIGHT"); s.B:SetPoint("BOTTOMRIGHT", s.BR, "BOTTOMLEFT")
  s.L = tex(0, f, f, 1 - f); s.L:SetPoint("TOPLEFT", s.TL, "BOTTOMLEFT"); s.L:SetPoint("BOTTOMRIGHT", s.BL, "TOPRIGHT")
  s.R = tex(1 - f, 1, f, 1 - f); s.R:SetPoint("TOPLEFT", s.TR, "BOTTOMLEFT"); s.R:SetPoint("BOTTOMRIGHT", s.BR, "TOPRIGHT")
  s.C = tex(f, 1 - f, f, 1 - f); s.C:SetPoint("TOPLEFT", s.TL, "BOTTOMRIGHT"); s.C:SetPoint("BOTTOMRIGHT", s.BR, "TOPLEFT")
  return s
end

local function colorSlices(slices, r, g, b, a)
  for _, t in pairs(slices) do t:SetVertexColor(r, g, b, a) end
end

local function texFor(radius)
  if radius >= 14 then return Theme.TEX.r14 end
  if radius >= 12 then return Theme.TEX.r12 end
  if radius >= 10 then return Theme.TEX.r10 end
  return Theme.TEX.r9
end

-- Panel ---------------------------------------------------------------------
local PanelMixin = {}

function PanelMixin:SetFill(token, alpha)
  colorSlices(self._fill, Theme.RGBA(token, alpha))
end

-- Füllung so einrücken, dass der Rand bei der aktuellen Skalierung sichtbar bleibt
function PanelMixin:FitBorder()
  if not self._border then return end
  local okS, scale = pcall(self.GetEffectiveScale, self)
  local _, ph
  if GetPhysicalScreenSize then _, ph = GetPhysicalScreenSize() end
  local inset = W.PixelInset(okS and scale or nil, ph)
  if inset == self._inset then return end
  self._inset = inset
  placeCorners(self._fill, self, inset)
end

function PanelMixin:SetBorder(token, alpha)
  if self._border then colorSlices(self._border, Theme.RGBA(token, alpha)) end
end

-- Rand als echte Umrisslinie statt voller Fläche unter der Füllung: bei durchsichtiger Füllung bleibt eine klare
-- Linie (Spieltest Deckkraft 40 %: Karten hoben sich erst ab 70 % ab). Gleiche Teilung wie r10, nur für Radius 10.
local OUTLINE = { [Theme.TEX.r10] = Theme.TEX.r10o }
function PanelMixin:UseOutline()
  local path = self._border and OUTLINE[self._path]
  if not path or self._outline then return end
  self._outline = true
  for _, t in pairs(self._border) do t:SetTexture(path) end
end

-- Aussehen „Blizzard“ (Spec 2026-12-07): eckig wie das Standard-UI statt runder Flächen.
-- slices = Modern (runde 9-Slice-Flächen); frame = Tooltip-Fläche + Tooltip-Rahmen; line = keine Fläche, goldene
-- Trennlinie oben (Karten im Fenster); outline = eckige Fläche mit dünnem farbigem Rand (Warnkarte, Porträt);
-- fill = schlichte eckige Fläche (Chips, Beschriftungen)
local OUTLINE = { warn = true, turnin = true, gold = true }
function W.PanelLook(fillToken, borderToken, skin)
  if skin ~= "blizzard" then return "slices" end
  if borderToken and OUTLINE[borderToken] then
    -- Karten im Fenster: dünner Rand; schwebende Schilder (Taxi-Hinweis, Abreise) brauchen Grund
    return fillToken == "card" and "outline" or "frame"
  end
  if fillToken == "card" and (borderToken == nil or borderToken == "sep") then return "line" end
  if borderToken == nil then return "fill" end
  return "frame"
end

local function blizzard() return Theme.IsBlizzard and Theme.IsBlizzard() or false end
W.IsBlizzard = blizzard

local TOOLTIP_BACKDROP = {
  -- deckend: UI-Tooltip-Background ist selbst halb durchsichtig (Spieltest: Schrittliste zeigte das
  -- Fenster dahinter); Farbe und Deckkraft kommen aus SetBackdropColor
  bgFile = WHITE,
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

-- Spieltexturen für Knöpfe und Balken (Blizzard-Aussehen)
local GAME_TEX = {
  buttonUp = "Interface\\Buttons\\UI-Panel-Button-Up",
  buttonDown = "Interface\\Buttons\\UI-Panel-Button-Down",
  buttonHighlight = "Interface\\Buttons\\UI-Panel-Button-Highlight",
  statusBar = "Interface\\TargetingFrame\\UI-StatusBar",
  checkUp = "Interface\\Buttons\\UI-CheckBox-Up",
  checkDown = "Interface\\Buttons\\UI-CheckBox-Down",
  check = "Interface\\Buttons\\UI-CheckBox-Check",
  checkHighlight = "Interface\\Buttons\\UI-CheckBox-Highlight",
  sliderThumb = "Interface\\Buttons\\UI-SliderBar-Button-Horizontal",
}
W.GAME_TEX = GAME_TEX

local function flatTex(frame, layer, sub)
  local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
  t:SetTexture(WHITE)
  return t
end

local BlizzMixin = {}
function BlizzMixin:SetFill(token, alpha)
  if self._look == "frame" and self.SetBackdropColor then
    self:SetBackdropColor(Theme.RGBA(token, alpha))
  elseif (self._look == "fill" or self._look == "outline") and self._flat then
    self._flat:SetVertexColor(Theme.RGBA(token, alpha))
  end
end
function BlizzMixin:SetBorder(token, alpha)
  if self._look == "frame" and self.SetBackdropBorderColor then
    self:SetBackdropBorderColor(Theme.RGBA(token, alpha))
  elseif self._look == "outline" then
    for _, t in ipairs(self._edges or {}) do t:SetVertexColor(Theme.RGBA(token, alpha)) end
  end
end
function BlizzMixin:FitBorder() end
function BlizzMixin:UseOutline() end

local function decorateBlizzard(frame, fillToken, borderToken, fillAlpha)
  local look = W.PanelLook(fillToken, borderToken, "blizzard")
  frame._look = look
  for k, v in pairs(BlizzMixin) do frame[k] = v end
  if look == "frame" then
    if not frame.SetBackdrop and BackdropTemplateMixin and Mixin then
      Mixin(frame, BackdropTemplateMixin)
      if frame.HookScript and frame.OnBackdropSizeChanged then
        frame:HookScript("OnSizeChanged", frame.OnBackdropSizeChanged)
      end
    end
    if frame.SetBackdrop then
      frame:SetBackdrop(TOOLTIP_BACKDROP)
    else -- ohne Backdrop-API: wenigstens eine eckige Fläche
      frame._look = "fill"
      frame._flat = flatTex(frame, "BACKGROUND", 1)
      frame._flat:SetAllPoints()
    end
    frame:SetFill(fillToken, fillAlpha)
    frame:SetBorder(borderToken or "border")
  elseif look == "line" then
    local l = flatTex(frame, "BACKGROUND", 1)
    l:SetPoint("TOPLEFT"); l:SetPoint("TOPRIGHT"); l:SetHeight(1)
    l:SetVertexColor(Theme.RGBA("sep"))
    frame._line = l
  elseif look == "outline" then
    frame._flat = flatTex(frame, "BACKGROUND", 1) -- Grund: Warnkarte hebt die Deckkraft an
    frame._flat:SetAllPoints()
    frame:SetFill(fillToken, fillAlpha)
    local e = {}
    for i = 1, 4 do e[i] = flatTex(frame, "BORDER", 0) end
    e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
    e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
    e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
    frame._edges = e
    frame:SetBorder(borderToken)
  else -- fill
    frame._flat = flatTex(frame, "BACKGROUND", 1)
    frame._flat:SetAllPoints()
    frame:SetFill(fillToken, fillAlpha)
  end
  return frame
end

local function decoratePanel(frame, radius, fillToken, borderToken, fillAlpha)
  if blizzard() then return decorateBlizzard(frame, fillToken, borderToken, fillAlpha) end
  local path = texFor(radius)
  if borderToken then
    frame._border = createSlices(frame, path, radius, "BACKGROUND", 0, 0)
    colorSlices(frame._border, Theme.RGBA(borderToken))
  end
  frame._fill = createSlices(frame, path, radius, "BACKGROUND", 1, borderToken and 1 or 0)
  for k, v in pairs(PanelMixin) do frame[k] = v end
  frame._path = path
  frame:SetFill(fillToken, fillAlpha)
  if borderToken then
    W.bordered[frame] = true
    frame:FitBorder()
    if frame.HookScript then frame:HookScript("OnShow", frame.FitBorder) end
  end
  return frame
end

-- Panels mit Rand (schwach gehalten): nach Skalierungswechsel alle neu einpassen
W.bordered = setmetatable({}, { __mode = "k" })
function W.FitBorders()
  for frame in pairs(W.bordered) do pcall(frame.FitBorder, frame) end
  for tex, a in pairs(W.icons) do pcall(W.SetIcon, tex, a[1], a[2]) end
end
if CreateFrame then
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("UI_SCALE_CHANGED")
  ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
  ev:RegisterEvent("PLAYER_ENTERING_WORLD") -- UI-Skala steht erst jetzt sicher fest (Symbole 1:1)
  ev:SetScript("OnEvent", function() W.HookLSM(); W.FontsOnEnter(); W.FitBorders() end)
end

-- Panel-Optik direkt auf einen bestehenden Rahmen zeichnen (Texturen ganz unten). Text auf
-- demselben Rahmen liegt so immer darüber – anders als bei einem Kind-Panel, dessen Ebene WoW
-- beim Einhängen in Scrollbereiche angleichen kann (Spieltest: leere Kacheln/Segmente).
function W.Decorate(frame, radius, fillToken, borderToken, fillAlpha)
  return decoratePanel(frame, radius or 10, fillToken or "card", borderToken, fillAlpha)
end

function W.Panel(parent, radius, fillToken, borderToken, fillAlpha)
  local frame = CreateFrame("Frame", nil, parent)
  return decoratePanel(frame, radius or 10, fillToken or "card", borderToken, fillAlpha)
end

-- Schatten: weicher Rand um schwebende Flächen. Texturen auf dem Rahmen selbst,
-- unterste Ebene → unter Rand und Füllung, kein eigener Frame, fängt keine Maus.
local SHADOW_EDGE = 24 / TEX_SIZE
function W.Shadow(frame, spread, alpha)
  -- Blizzard: Spielfenster haben keinen weichen Schatten
  if blizzard() then
    local s = { SetAlpha = function() end }
    frame._shadow = s
    return s
  end
  spread = spread or 12
  -- ganz außerhalb des Rahmens (Spieltest: bei durchscheinendem Fenster dunkelte die innere Hälfte einen
  -- Randstreifen ab, innen blieb ein hellerer Kasten). Jede Ecke als zwei Streifen außen herum – sie decken
  -- dasselbe ab wie früher die halbe Ecke außen, das innere Viertel entfällt; die Übergänge bleiben nahtlos.
  local sp, c = spread, spread * 2
  local f, h = SHADOW_EDGE, SHADOW_EDGE / 2
  local s = {}
  local function tex(l, r, t, b)
    local x = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    x:SetTexture(Theme.TEX.shadow)
    x:SetTexCoord(l, r, t, b)
    x:SetVertexColor(0, 0, 0, alpha or 0.45)
    return x
  end
  -- Ecken oben/unten: Streifen über bzw. unter dem Rahmen
  s.TL = tex(0, f, 0, h); s.TL:SetSize(c, sp); s.TL:SetPoint("TOPLEFT", frame, "TOPLEFT", -sp, sp)
  s.TR = tex(1 - f, 1, 0, h); s.TR:SetSize(c, sp); s.TR:SetPoint("TOPRIGHT", frame, "TOPRIGHT", sp, sp)
  s.BL = tex(0, f, 1 - h, 1); s.BL:SetSize(c, sp); s.BL:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -sp, -sp)
  s.BR = tex(1 - f, 1, 1 - h, 1); s.BR:SetSize(c, sp); s.BR:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", sp, -sp)
  -- Ecken seitlich: Streifen links bzw. rechts neben dem Rahmen
  s.TLv = tex(0, h, h, f); s.TLv:SetSize(sp, sp); s.TLv:SetPoint("TOPLEFT", frame, "TOPLEFT", -sp, 0)
  s.TRv = tex(1 - h, 1, h, f); s.TRv:SetSize(sp, sp); s.TRv:SetPoint("TOPRIGHT", frame, "TOPRIGHT", sp, 0)
  s.BLv = tex(0, h, 1 - f, 1 - h); s.BLv:SetSize(sp, sp); s.BLv:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -sp, 0)
  s.BRv = tex(1 - h, 1, 1 - f, 1 - h); s.BRv:SetSize(sp, sp); s.BRv:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", sp, 0)
  s.T = tex(f, 1 - f, 0, h); s.T:SetPoint("TOPLEFT", s.TL, "TOPRIGHT"); s.T:SetPoint("BOTTOMRIGHT", s.TR, "BOTTOMLEFT")
  s.B = tex(f, 1 - f, 1 - h, 1); s.B:SetPoint("TOPLEFT", s.BL, "TOPRIGHT"); s.B:SetPoint("BOTTOMRIGHT", s.BR, "BOTTOMLEFT")
  s.L = tex(0, h, f, 1 - f); s.L:SetPoint("TOPLEFT", s.TLv, "BOTTOMLEFT"); s.L:SetPoint("BOTTOMRIGHT", s.BLv, "TOPRIGHT")
  s.R = tex(1 - h, 1, f, 1 - f); s.R:SetPoint("TOPLEFT", s.TRv, "BOTTOMLEFT"); s.R:SetPoint("BOTTOMRIGHT", s.BRv, "TOPRIGHT")
  -- kein Mittelstück: es läge unter durchscheinenden Fenstern und dunkelte sie zusätzlich ab
  function s:SetAlpha(a) for k, t in pairs(self) do if type(t) == "table" and t.SetVertexColor then t:SetVertexColor(0, 0, 0, a) end end end
  frame._shadow = s
  return s
end

-- Scroll-Dekor: Ausblendkanten oben/unten und schmaler Scrollbalken, nur bei
-- Überlauf. contentH() liefert die Inhaltshöhe; colorToken = Fensterfarbe für die Kanten; inset = Abstand der
-- Kanten links und rechts (Spieltest: über die ganze Breite warfen sie einen Schleier bis über den Fensterrand)
function W.ScrollDecor(scroll, contentH, colorToken, inset)
  inset = inset or 0
  -- am Scrollbereich selbst (CurseForge: Balken blieb manchmal stehen – versteckt, während das Fenster unsichtbar
  -- war, feuert sein OnHide nicht; als Kind folgt der Balken ihm immer). Liegt ganz in seiner Fläche.
  local d = CreateFrame("Frame", nil, scroll)
  d:SetAllPoints(scroll)
  d:SetFrameLevel(scroll:GetFrameLevel() + 20) -- über allem Inhalt (auch Kartenecken)
  local EDGE = 18
  d.top = d:CreateTexture(nil, "OVERLAY")
  d.top:SetTexture(Theme.TEX.fade)
  d.top:SetPoint("TOPLEFT", inset, 0); d.top:SetPoint("TOPRIGHT", -inset, 0); d.top:SetHeight(EDGE)
  d.bottom = d:CreateTexture(nil, "OVERLAY")
  d.bottom:SetTexture(Theme.TEX.fade)
  d.bottom:SetTexCoord(0, 1, 1, 0)
  d.bottom:SetPoint("BOTTOMLEFT", inset, 0); d.bottom:SetPoint("BOTTOMRIGHT", -inset, 0); d.bottom:SetHeight(EDGE)
  -- Balken als Pille: runde Kappen oben und unten (Spieltest: der 3-px-Streifen wirkte eckig und klebte am Rand),
  -- mittig in der Lücke zwischen Karten und Fensterrand
  local THUMB_W = 4
  d.thumb = CreateFrame("Frame", nil, d)
  d.thumb:SetWidth(THUMB_W)
  local function part(top, bottom)
    local x = d.thumb:CreateTexture(nil, "OVERLAY", nil, 2)
    if blizzard() then
      x:SetTexture(WHITE) -- eckiger Balken wie im Spiel
    else
      x:SetTexture(Theme.TEX.circle)
      x:SetTexCoord(0, 1, top, bottom)
    end
    x:SetVertexColor(Theme.RGBA("muted", 0.5))
    noSnap(x)
    return x
  end
  local capT, capB = part(0, 0.5), part(0.5, 1)
  capT:SetSize(THUMB_W, THUMB_W / 2); capT:SetPoint("TOP")
  capB:SetSize(THUMB_W, THUMB_W / 2); capB:SetPoint("BOTTOM")
  local mid = part(0.5, 0.5)
  mid:SetPoint("TOPLEFT", capT, "BOTTOMLEFT"); mid:SetPoint("BOTTOMRIGHT", capB, "TOPRIGHT")
  function d:SetEdgeAlpha(a)
    local r, g, b = Theme.RGBA(colorToken or "bg")
    self.top:SetVertexColor(r, g, b, a or 1)
    self.bottom:SetVertexColor(r, g, b, a or 1)
  end
  function d:Update()
    local ch, vh, off = contentH() or 0, scroll:GetHeight() or 0, scroll:GetVerticalScroll() or 0
    local h, y = ns.ViewModel.ScrollThumb(ch, vh, off, vh - 8)
    if not h then
      self.top:Hide(); self.bottom:Hide(); self.thumb:Hide()
      return
    end
    self.top:SetShown(off > 1)
    self.bottom:SetShown(off < ch - vh - 1)
    self.thumb:ClearAllPoints()
    self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", -3, -(4 + y))
    self.thumb:SetHeight(h)
    self.thumb:Show()
  end
  d:SetEdgeAlpha(1)
  scroll:HookScript("OnVerticalScroll", function() d:Update() end)
  scroll:HookScript("OnSizeChanged", function() d:Update() end)
  -- eingeklappt / kein Guide: Scrollbereich weg → Kanten und Balken auch
  scroll:HookScript("OnHide", function() d:Hide() end)
  scroll:HookScript("OnShow", function() d:Show(); d:Update() end)
  d:SetShown(scroll:IsShown())
  d:Update()
  return d
end

-- Text ----------------------------------------------------------------------
local WEIGHTS = { regular = "regular", semibold = "semibold", bold = "bold" }

-- Schriftart aus den Einstellungen (ns.Fonts: Inter, Friz Quadrata, Arial Narrow, LibSharedMedia)
-- Messergebnis je Schriftdatei (W.FontCovers): false = zeigt nicht alles, was RestedUI schreibt
local covered = {}

-- face: fest vorgegeben (Symboltexte: "auto"), sonst die Wahl aus den Einstellungen. Eine gewählte
-- Schrift, die nachweislich nicht alles darstellt, wird nicht benutzt („Passend zum Aussehen“).
local function fontPath(weight, face)
  weight = WEIGHTS[weight] or "regular"
  local F = ns.Fonts
  if not F then return Theme.FONT[weight] end
  local db = ns.db and ns.db.window
  local skin = Theme.Skin and Theme.Skin() or "modern"
  local path = F.Path(face or (db and db.fontFace) or "auto", weight, skin, F.LSM())
  if not face and covered[path] == false then return F.Path("auto", weight, skin) end
  return path
end

function W.SetFont(fs, size, weight, face)
  if not fs:SetFont(fontPath(weight, face), size, "") then
    fs:SetFont(STANDARD_TEXT_FONT, size, "")
  end
end

-- Schriftgröße aus den Einstellungen; alle W.Text-Texte lassen sich neu skalieren
local registry = setmetatable({}, { __mode = "k" })

local function round(v) return math.floor(v + 0.5) end

function W.FontScale()
  local db = ns.db and ns.db.window
  return (db and ns.FONT_SCALE and ns.FONT_SCALE[db.fontSize]) or 1
end

function W.ApplyFontScale(factor)
  for fs, info in pairs(registry) do
    W.SetFont(fs, info.fixed and info.size or round(info.size * factor), info.weight, info.face)
  end
end

-- Reine Symboltexte („−“, „–“, „×“, „›“): vielen fremden Schriften fehlen diese Zeichen (Kästchen,
-- Spieltest) → immer in der Schrift des Aussehens (Inter bzw. Friz Quadrata); die Größe folgt weiter
function W.SymbolFont(fs)
  local info = registry[fs]
  if not info then return end
  info.face = "auto"
  W.SetFont(fs, info.fixed and info.size or round(info.size * W.FontScale()), info.weight, "auto")
end

-- WoW lädt eine Schriftdatei erst beim ersten Gebrauch; Texte, die davor gesetzt wurden,
-- bleiben leer, bis sich ihr Text ändert (Theme.lua lädt deshalb die eigenen Schriften vor).
-- Fremde Schriften (LibSharedMedia) kennen wir erst bei der Wahl: vorladen und danach jeden
-- Text einmal neu setzen. Eingabefelder nicht: SetText löst dort Eingabe-Ereignisse aus.
local preloader, preloaded = nil, {}
local function preload(path)
  if not (path and CreateFrame and UIParent) or preloaded[path] then return end
  preloaded[path] = true
  if not preloader then
    preloader = CreateFrame("Frame")
    preloader:SetPoint("TOP", UIParent, "BOTTOM", 0, -5000)
    preloader:SetSize(100, 100)
  end
  local fs = preloader:CreateFontString()
  fs:SetAllPoints()
  if pcall(fs.SetFont, fs, path, 14, "") then pcall(fs.SetText, fs, "cache") end
end

-- gewählte fremde Schrift jetzt (geladen) prüfen; taugt sie nicht, alles in „Passend“ neu setzen
local function checkFace()
  local face = ns.db and ns.db.window and ns.db.window.fontFace
  if type(face) ~= "string" or face:sub(1, 4) ~= "lsm:" or not (ns.Fonts and W.FontCovers) then return end
  local path = ns.Fonts.Path(face, "regular", "modern", ns.Fonts.LSM())
  if covered[path] == nil and W.FontCovers(path) == false then W.ApplyFontScale(W.FontScale()) end
end

local function retext()
  checkFace()
  for fs in pairs(registry) do
    local kind = fs.GetObjectType and fs:GetObjectType()
    local t = (kind == nil or kind == "FontString") and fs.GetText and fs:GetText()
    if t and t ~= "" then
      fs:SetText("")
      fs:SetText(t)
    end
  end
end

-- Maßstab für Breiten in Menüs: Schriftgröße mal Breite der Schrift gegenüber Inter (Spieltest: Harry P, MoK
-- schnitten „Schriftgröße“ ab). Platz immer für Friz Quadrata, die breiteste mitgelieferte Schrift (Spieltest:
-- jeder Schriftwechsel verschob Knöpfe und Fenster ein wenig); nur eine noch breitere gewählte Schrift macht
-- es größer. Nur breiter, höchstens 1,5; gemessen einmal je Schriftwechsel (ApplyFonts verwirft die Messung).
local SAMPLE = "Schriftgröße Danach-Schritte Navigation"
local widthFactor, measurer
local function measureFs()
  if not measurer then
    measurer = CreateFrame("Frame", nil, UIParent)
    measurer:Hide()
    measurer.fs = measurer:CreateFontString()
  end
  return measurer.fs
end
local function measureWidth()
  if not (CreateFrame and UIParent) then return 1 end
  local fs = measureFs()
  local function width(path)
    if not pcall(fs.SetFont, fs, path, 12, "") then return 0 end
    fs:SetText(SAMPLE)
    return fs:GetStringWidth() or 0
  end
  local a = width(Theme.FONT.regular)
  if a <= 0 then return 1 end
  local b = math.max(width(ns.Fonts.Path("friz")), width(fontPath("regular")))
  if b <= 0 then return 1 end
  return math.max(1, math.min(1.5, b / a))
end

function W.ResetLayoutScale() widthFactor = nil end

-- Breite eines Texts für Maße, die beim Schriftwechsel stehen bleiben sollen (Spieltest: Knöpfe von „Ansicht“
-- und „Schriftgröße“ verrutschten): mindestens so breit wie derselbe Text in Friz Quadrata
function W.StableWidth(fs)
  local w = fs:GetStringWidth() or 0
  local _, size = fs:GetFont()
  if not (size and CreateFrame and UIParent) then return w end
  local m = measureFs()
  if pcall(m.SetFont, m, ns.Fonts.Path("friz"), size, "") then
    m:SetText(fs:GetText() or "")
    w = math.max(w, m:GetStringWidth() or 0)
  end
  return w
end

-- Zeigt die Schrift die Buchstaben der Spielsprache (ns.Fonts.Covers)? Gemessen an einem versteckten
-- Text; true/false gemerkt. Unklar (Schrift lädt erst) frühestens nach 1 s neu messen: die Liste fragt
-- bei jedem Auffrischen. Laden passiert hier, also erst beim Öffnen des Zahnrad-Menüs, nicht beim Login
-- (CJK-Schriften sind über 10 MB groß).
local unclearAt, probe, probeRef, asFriz = {}, nil, nil, {}
function W.FontCovers(path)
  if type(path) ~= "string" or path == "" then return nil end
  if covered[path] ~= nil then return covered[path] end
  if not (CreateFrame and UIParent and ns.Fonts and ns.Fonts.Covers) then return nil end
  local now = GetTime and GetTime() or 0
  if unclearAt[path] and now - unclearAt[path] < 1 then return nil end
  preload(path)
  if not probe then
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    probe, probeRef = f:CreateFontString(), f:CreateFontString()
  end
  -- groß messen: ganze Pixel sind dann feiner (Fonts.Covers)
  local ok, set = pcall(probe.SetFont, probe, path, 64, "")
  if not ok or set == false then return nil end
  local r = ns.Fonts.Covers(function(text)
    probe:SetText(text)
    return probe:GetStringWidth()
  end)
  -- zeichnet das Spiel sie als Friz Quadrata (Datei fehlt im Client), bietet sie nichts Eigenes
  local friz = ns.Fonts.Path("friz")
  if r == true and path:lower() ~= friz:lower() and pcall(probeRef.SetFont, probeRef, friz, 64, "")
    and ns.Fonts.SameFont(function(text) probe:SetText(text); return probe:GetStringWidth() end,
      function(text) probeRef:SetText(text); return probeRef:GetStringWidth() end) then
    r, asFriz[path] = false, true
  end
  if r == nil then unclearAt[path] = now else covered[path] = r end
  return r
end

-- /rui fonts: Messung jeder Schrift zum Nachsehen (warum fehlt eine in der Liste?), am versteckten Text
-- der Prüfung
local function reportLine(fs, path)
  if not pcall(fs.SetFont, fs, path, 64, "") then return "SetFont fehlgeschlagen" end
  local ok, info = ns.Fonts.Covers(function(text)
    fs:SetText(text)
    return fs:GetStringWidth()
  end)
  info = info or {}
  local function n(v) return type(v) == "number" and string.format("%.2f", v) or tostring(v) end
  local line = string.format("%s nd=%s i=%s W=%s", tostring(ok), n(info.nd), n(info.wi), n(info.ww))
  if info.reason then line = line .. " (" .. info.reason .. ")" end
  if info.misses and #info.misses > 0 then
    line = line .. " fehlt " .. #info.misses .. ": " .. table.concat(info.misses, "")
  end
  return line
end

function W.FontReport()
  local out = {}
  if not (CreateFrame and UIParent and ns.Fonts and ns.Fonts.Covers) then return out end
  local hidden = CreateFrame("Frame", nil, UIParent)
  hidden:Hide()
  local hfs = hidden:CreateFontString()
  local fonts = {
    { "Inter", ns.Fonts.Path("inter", "regular", "modern") },
    { "Friz Quadrata", ns.Fonts.Path("friz") },
    { "Arial Narrow", ns.Fonts.Path("arialn") },
  }
  local lsm = ns.Fonts.LSM()
  if lsm and lsm.List then
    for _, name in ipairs(lsm:List("font") or {}) do
      fonts[#fonts + 1] = { name, lsm:Fetch("font", name, true) }
    end
  end
  out[1] = "RestedUI Schriften (" .. tostring(GetLocale and GetLocale()) .. "): "
    .. table.concat(ns.Fonts.RequiredChars(), "")
  for _, f in ipairs(fonts) do
    local name, path = f[1], f[2]
    if type(path) == "string" and path ~= "" then
      preload(path)
      out[#out + 1] = name .. " [" .. tostring(covered[path]) .. "] " .. path
        .. (asFriz[path] and " (zeichnet das Spiel als Friz Quadrata)" or "")
      out[#out + 1] = "  64: " .. reportLine(hfs, path)
    end
  end
  return out
end

-- unklare Messungen sofort wiederholen dürfen (neue Schrift angemeldet)
function W.ForgetFontCovers() unclearAt = {} end -- für Tests (deadcode: ok)

function W.LayoutScale()
  if not widthFactor then widthFactor = measureWidth() end
  return W.FontScale() * widthFactor
end

-- Schriftart oder -größe geändert: alle bekannten Texte neu setzen
function W.ApplyFonts()
  widthFactor = nil
  for _, weight in pairs(WEIGHTS) do preload(fontPath(weight)) end
  W.ApplyFontScale(W.FontScale())
  if C_Timer and C_Timer.After then -- Laden dauert ein paar Bilder; spät nochmal für langsame Platten
    C_Timer.After(0.2, retext)
    C_Timer.After(1.5, retext)
  end
end

-- Nach /reload mit fremder Schrift: einmal beim Betreten der Welt nachsetzen (eigene sind vorgeladen)
local entered = false
function W.FontsOnEnter()
  if entered then return end
  local face = ns.db and ns.db.window and ns.db.window.fontFace
  if type(face) ~= "string" or face:sub(1, 4) ~= "lsm:" then return end
  entered = true
  W.ApplyFonts()
end

-- Text mit fester Größe (fremde Texte, Eingabefelder), der beim Schriftwechsel mitgeht
function W.TrackFont(fs, size, weight)
  registry[fs] = { size = size, weight = weight, fixed = true }
  W.SetFont(fs, size, weight)
end

-- LibSharedMedia meldet Schriften oft erst nach unserem Start: die gewählte greift, sobald sie da ist
local lsmHooked = false
function W.HookLSM()
  if lsmHooked or not ns.Fonts then return end
  local lsm = ns.Fonts.LSM()
  if not (lsm and lsm.RegisterCallback) then return end
  lsmHooked = true
  lsm.RegisterCallback(W, "LibSharedMedia_Registered", function(_, kind, key)
    local face = ns.db and ns.db.window and ns.db.window.fontFace
    if kind == "font" and face == "lsm:" .. tostring(key) then W.ApplyFonts() end
  end)
  -- schon angemeldet, bevor wir einhaken konnten (LibSharedMedia kam erst nach RestedUI)
  local face = ns.db and ns.db.window and ns.db.window.fontFace
  if type(face) == "string" and face:sub(1, 4) == "lsm:" then W.ApplyFonts() end
end
W.HookLSM()

function W.Text(parent, size, weight, colorToken, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  registry[fs] = { size = size or 13, weight = weight }
  W.SetFont(fs, round((size or 13) * W.FontScale()), weight)
  fs:SetTextColor(Theme.RGBA(colorToken or "text"))
  if blizzard() and fs.SetShadowOffset then -- Spieltexte tragen einen harten Schatten
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
  end
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("MIDDLE")
  fs:SetWordWrap(true)
  return fs
end

-- Deckkraft-Regler des Guide-Fensters (Reddit: „macht nur die Ränder durchsichtig“): Knöpfe und Balken, die
-- dem Fenster folgen, blenden ihre Fläche mit aus; Schrift und Symbole bleiben voll lesbar. Andere Knöpfe
-- (Optionen, Menüs) bleiben deckend.
W.surface = 1
W.followers = setmetatable({}, { __mode = "k" })

function W.SurfaceFor(f)
  return (f and f._followOpacity) and W.surface or 1
end

function W.FollowOpacity(f)
  f._followOpacity = true
  W.followers[f] = true
  if f.Repaint then f:Repaint() end
  return f
end

function W.SetSurfaceAlpha(a)
  W.surface = a or 1
  for f in pairs(W.followers) do
    if f.Repaint then f:Repaint() end
  end
end

-- Button --------------------------------------------------------------------
local BUTTON_STYLES = {
  primary = { fill = "gold", text = "onGold" },
  secondary = { fill = "surface", text = "text" },
  icon = { fill = "surface", text = "muted" },
}

-- Spielknopf (UI-Panel-Button): linke Kappe, Mitte, rechte Kappe aus derselben Textur; gedrückt = Down-Textur
local BTN_CAP = 12 / 128
local function gameButton(b)
  local function part(l, r)
    local t = b:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(GAME_TEX.buttonUp)
    t:SetTexCoord(l, r, 0, 0.6875)
    return t
  end
  local L, M, R = part(0, BTN_CAP), part(BTN_CAP, 0.625 - BTN_CAP), part(0.625 - BTN_CAP, 0.625)
  L:SetPoint("TOPLEFT"); L:SetPoint("BOTTOMLEFT"); L:SetWidth(12)
  R:SetPoint("TOPRIGHT"); R:SetPoint("BOTTOMRIGHT"); R:SetWidth(12)
  M:SetPoint("TOPLEFT", L, "TOPRIGHT"); M:SetPoint("BOTTOMRIGHT", R, "BOTTOMLEFT")
  b._parts = { L, M, R }
  if b.SetHighlightTexture then
    b:SetHighlightTexture(GAME_TEX.buttonHighlight, "ADD")
    local hl = b.GetHighlightTexture and b:GetHighlightTexture()
    if type(hl) == "table" and hl.SetTexCoord then hl:SetTexCoord(0, 0.625, 0, 0.6875) end
  end
  function b:SetPressed(on)
    self.pressed = on and true or false
    for _, t in ipairs(self._parts) do t:SetTexture(on and GAME_TEX.buttonDown or GAME_TEX.buttonUp) end
  end
  b:SetScript("OnMouseDown", function(self) self:SetPressed(true) end)
  b:SetScript("OnMouseUp", function(self) self:SetPressed(self._down or false) end)
  function b:SetFill() end
  function b:SetBorder() end
  function b:FitBorder() end
end

W.SkinGameButton = gameButton

function W.Button(parent, text, style, onClick)
  style = BUTTON_STYLES[style] and style or "secondary"
  local s = BUTTON_STYLES[style]
  local b = CreateFrame("Button", nil, parent)
  local blizz = blizzard()
  if blizz then gameButton(b) else decoratePanel(b, Theme.RADIUS.button, s.fill, nil) end
  b:SetHeight(style == "icon" and 24 or 28)
  if style == "icon" then b:SetWidth(24) end
  local label = W.Text(b, style == "icon" and 13 or 12, "semibold", blizz and "gold" or s.text)
  if style == "icon" then W.SymbolFont(label) end -- „−“, „–“, „×“ fehlen vielen fremden Schriften
  label:SetPoint("CENTER")
  label:SetJustifyH("CENTER")
  label:SetWordWrap(false)
  label:SetText(text or "")
  b.label = label
  b._style = s
  -- Fläche nach Stil und Deckkraft; hover: etwas heller
  function b:Repaint(hover)
    local k = W.SurfaceFor(self)
    if blizz then
      for _, t in ipairs(self._parts or {}) do if t.SetAlpha then t:SetAlpha(k) end end
      return
    end
    local r, g, bl, al = Theme.RGBA(self._style.fill)
    if hover then
      r, g, bl, al = math.min(1, r * 1.08 + 0.02), math.min(1, g * 1.08 + 0.02), math.min(1, bl * 1.08 + 0.02), 1
    end
    colorSlices(self._fill, r, g, bl, (al or 1) * k)
  end
  b:SetScript("OnEnter", function(self)
    self:Repaint(true)
    if self.tooltip and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(self.tooltip)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    self:Repaint()
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
  b:SetScript("OnClick", function(self, ...) if onClick then onClick(self, ...) end end)
  function b:SetLabel(t) self.label:SetText(t) end
  function b:SetStyle(name)
    self._style = BUTTON_STYLES[name] or BUTTON_STYLES.secondary
    self:Repaint()
    self.label:SetTextColor(Theme.RGBA(blizz and "gold" or self._style.text))
  end
  return b
end

-- Badge (Aufgaben-Symbol) ---------------------------------------------------
-- Spieltest-Vergleich, Wahl „E“: 16-px-Symbole mit harten Kanten brauchen eine größere Plakette (24 statt 20)
W.BADGE_SIZE = 24
-- Symbol in der Plakette: zwei Drittel ihrer Größe (24 → 16; Karten-Tooltip 18 → 12)
function W.BadgeIconSize(badge)
  return math.floor((tonumber(badge) or W.BADGE_SIZE) * 2 / 3 + 0.5)
end

-- Eckradius: halbe Größe, damit die Plakette rund bleibt (Eckformen r9/r10/r12/r14)
function W.BadgeRadius(size)
  return math.floor((tonumber(size) or W.BADGE_SIZE) / 2)
end

-- size: nur für kleinere Plaketten (Karten-Tooltip 18)
function W.Badge(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  size = size or W.BADGE_SIZE
  f:SetSize(size, size)
  local plate = blizzard() and 0 or 0.16 -- Blizzard: Symbol ohne runde Plakette
  decoratePanel(f, W.BadgeRadius(size), "muted", nil, plate)
  if blizzard() then -- auch farbige Symbole (Questfarbe, Fundgebiet) ohne Plättchen
    local setFill = f.SetFill
    function f:SetFill(token) setFill(self, token, 0) end
  end
  f.glyph = W.Text(f, 11, "bold", "muted")
  W.SymbolFont(f.glyph) -- „•“ und andere Symbole: Schrift des Aussehens
  f.glyph:SetPoint("CENTER", 0, 0)
  f.glyph:SetJustifyH("CENTER")
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(W.BadgeIconSize(size), W.BadgeIconSize(size))
  f.icon:SetPoint("CENTER") -- am Pixelraster (W.SetIcon), sonst liegt es auf halben Pixeln und verschwimmt
  function f:SetKind(kind)
    local st = Theme.Style(kind)
    self:SetFill(st.color, plate)
    if st.texture then
      -- eigene einfarbige Symbole: weiß gezeichnet, hier in der Art-Farbe
      local okW, bw = pcall(self.GetWidth, self)
      ns.W.SetIcon(self.icon, st.texture, W.BadgeIconSize(okW and bw or nil))
      self.icon:SetVertexColor(Theme.RGBA(st.color))
      self.icon:Show()
      self.glyph:Hide()
    else
      self.glyph:SetText(st.glyph or "•")
      self.glyph:SetTextColor(Theme.RGBA(st.color))
      self.glyph:Show()
      self.icon:Hide()
    end
  end
  f:SetKind("note")
  return f
end

-- Fortschritt als Pille mit mittiger Beschriftung („Schritt x von y“ im Balken) ---
function W.ProgressPill(parent, height)
  height = height or 16
  local f = CreateFrame("Button", nil, parent)
  f:SetHeight(height)
  -- alles auf diesem einen Rahmen (eindeutige Ebenen – Spieltest: Text unter Flächen verschwunden):
  -- Spur = Panel-Optik (BACKGROUND), Füllung = abgerundete Teile an einer unsichtbaren Fläche
  -- (ARTWORK), Beschriftung OVERLAY
  local blizz = blizzard()
  if blizz then
    -- eckiger Statusbalken: schwarze Spur mit 1-px-Rand, Füllung UI-StatusBar in Gold
    f.edge = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    f.edge:SetTexture(WHITE); f.edge:SetAllPoints(); f.edge:SetVertexColor(Theme.RGBA("border", 0.8))
    f.track = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.track:SetTexture(WHITE); f.track:SetPoint("TOPLEFT", 1, -1); f.track:SetPoint("BOTTOMRIGHT", -1, 1)
    f.track:SetVertexColor(0, 0, 0, 0.75)
    function f:SetBorder(token, alpha) self.edge:SetVertexColor(Theme.RGBA(token, alpha or 0.8)) end
    function f:SetFill() end
    function f:FitBorder() end
  else
    W.Decorate(f, math.floor(height / 2), "surface", "border") -- Radius höchstens halbe Höhe
    -- Fläche ist um den Rand eingerückt: ihre Ecken nur halb so hoch wie sie, sonst überlappen oben und unten in
    -- der Mitte und zeichnen dort doppelt (Spieltest: Strich quer durch den Balken bei durchscheinendem Fenster)
    local fitBorder = f.FitBorder
    local function fitFill(self)
      local r = math.max(1, height / 2 - (self._inset or 1))
      for _, k in ipairs({ "TL", "TR", "BL", "BR" }) do self._fill[k]:SetSize(r, r) end
    end
    function f:FitBorder(...)
      fitBorder(self, ...)
      fitFill(self)
    end
    fitFill(f)
  end
  f.fillArea = f:CreateTexture(nil, "ARTWORK")
  f.fillArea:SetPoint("TOPLEFT", 1, -1)
  f.fillArea:SetPoint("BOTTOMLEFT", 1, 1)
  f.fillArea:SetColorTexture(0, 0, 0, 0)
  if blizz then
    local bar = f:CreateTexture(nil, "ARTWORK", nil, 1)
    bar:SetTexture(GAME_TEX.statusBar)
    bar:SetAllPoints(f.fillArea)
    bar:SetVertexColor(Theme.RGBA("gold", 0.85))
    f.fillSlices = { bar = bar }
  else
    f.fillSlices = createSlices(f, texFor(height / 2), math.floor(height / 2) - 1, "ARTWORK", 1, 0, f.fillArea)
    colorSlices(f.fillSlices, Theme.RGBA("gold", 0.45))
  end
  f.label = W.Text(f, 10.5, "semibold", "text")
  f.label:SetPoint("CENTER", 0, 0)
  f.label:SetJustifyH("CENTER")
  f.label:SetWordWrap(false)
  if f.label.SetShadowOffset then
    f.label:SetShadowOffset(0, -1)
    f.label:SetShadowColor(0, 0, 0, 0.8)
  end
  f.value = 0
  local function layout(self)
    local w = (self:GetWidth() or 0) - 2
    local v = math.max(0, math.min(1, self.value or 0))
    -- Füllung erst, wenn sie breit genug für ihre runden Enden ist (sonst entsteht nur ein Punkt –
    -- Spieltest); danach wächst sie normal mit
    local fw = w * v
    local show = fw >= (blizz and 1 or height - 2)
    for _, t in pairs(self.fillSlices) do t:SetShown(show) end
    if show then self.fillArea:SetWidth(fw) end
  end
  f:SetScript("OnSizeChanged", layout)
  function f:SetValue(v) self.value = v; layout(self) end
  function f:SetText(t) self.label:SetText(t or "") end
  -- Spur nach Deckkraft; hover: goldener Rand
  function f:Repaint(hover)
    local k = W.SurfaceFor(self)
    if blizz then
      self.edge:SetVertexColor(Theme.RGBA(hover and "gold" or "border", (hover and 0.6 or 0.8) * k))
      self.track:SetVertexColor(0, 0, 0, 0.75 * k)
      return
    end
    local _, _, _, fa = Theme.RGBA("surface")
    local _, _, _, ba = Theme.RGBA("border")
    self:SetFill("surface", (fa or 1) * k)
    self:SetBorder(hover and "gold" or "border", (hover and 0.6 or (ba or 1)) * k)
  end
  f:SetScript("OnEnter", function(self) self:Repaint(true) end)
  f:SetScript("OnLeave", function(self) self:Repaint() end)
  return f
end

-- Chip (Ort) ----------------------------------------------------------------
-- Punkt + gedämpfter Text. Mit SetMaxWidth bricht zu langer Text um und der Chip wird höher
-- (Spieltest: „Abgesandter des Scharlachroten Kreuzzugs · Desolace“ lief über die Karte hinaus).
local CHIP_H, CHIP_TEXT_X = 14, 12
function W.Chip(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(CHIP_H)
  f.dot = f:CreateTexture(nil, "ARTWORK")
  f.dot:SetTexture(Theme.TEX.circle)
  f.dot:SetSize(6, 6)
  f.dot:SetPoint("TOPLEFT", 1, -4) -- mittig zur ersten Zeile
  f.dot:SetVertexColor(Theme.RGBA("gold"))
  f.text = W.Text(f, 11, "regular", "muted")
  f.text:SetPoint("TOPLEFT", CHIP_TEXT_X, -1)
  f.text:SetJustifyV("TOP")
  f.text:SetWordWrap(false)
  function f:SetMaxWidth(w) self.maxW = w end
  function f:SetText(s)
    local t = self.text
    t:SetWordWrap(false)
    t:SetWidth(0)
    t:SetText(s or "")
    local full = t:GetStringWidth() or 0
    local room = self.maxW and (self.maxW - CHIP_TEXT_X) or nil
    if room and room > 0 and full > room then
      t:SetWidth(room)
      t:SetWordWrap(true)
      self:SetWidth(self.maxW)
      self:SetHeight(math.max(CHIP_H, (t:GetStringHeight() or 0) + 1))
    else
      self:SetWidth(CHIP_TEXT_X + full)
      self:SetHeight(CHIP_H)
    end
    self:SetShown(s ~= nil and s ~= "")
  end
  return f
end
