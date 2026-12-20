local ADDON, ns = ...

-- Steuerelemente des Optionsfensters in RestedUI-Optik.
-- Jedes Element ist ein Frame mit fester Breite, eigener Höhe, :Refresh() und :SetEnabled(bool).
local C = {}
ns.OptionControls = C

local W, Theme = ns.W, ns.Theme
local WHITE = "Interface\\Buttons\\WHITE8X8"
-- Maße wachsen mit Schriftgröße und Breite der Schriftart (Spieltest: bei „Groß“ und bei breiten
-- fremden Schriften Überlappungen)
local function S(v) return math.floor(v * (W.LayoutScale and W.LayoutScale() or W.FontScale()) + 0.5) end
local function ROW() return S(32) end
local function CW() return S(200) end

local function base(parent, width, height)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, height or parent.rowH or ROW()) -- Popover: kompaktere Zeilen (parent.rowH)
  f.enabled = true
  function f:Refresh() end
  function f:SetEnabled(on)
    self.enabled = on and true or false
    self:SetAlpha(self.enabled and 1 or 0.45)
    if self.input then
      if self.input.SetEnabled then self.input:SetEnabled(self.enabled) end
      if self.input.EnableMouse then self.input:EnableMouse(self.enabled) end
    end
  end
  return f
end

-- Tooltip neben das ganze Fenster (Zahnrad-Menü oder Optionsfenster) statt über die Zeile – auf die Seite
-- mit mehr Platz (Spieltest: Tooltips verdeckten die Einträge darunter)
function C.TipSide(panelCenterX, screenW)
  return panelCenterX < screenW / 2 and "RIGHT" or "LEFT"
end

local function outerPanel(f)
  local p = f
  while p.GetParent and p:GetParent() and p:GetParent() ~= UIParent do p = p:GetParent() end
  return p
end

-- GameTooltip für die Zeile f öffnen, auf Höhe der Zeile neben dem Fenster; im großen Optionsfenster
-- (breiter als TIP_BESIDE_MAX) wie bisher an der Zeile, sonst läge er weit weg von der Maus
C.TIP_BESIDE_MAX = 520
function C.ShowTip(f, title, desc)
  local panel = outerPanel(f)
  local okC, cx = pcall(panel.GetCenter, panel)
  local top, ptop = f:GetTop(), panel:GetTop()
  local narrow = (panel:GetWidth() or 0) <= C.TIP_BESIDE_MAX
  if not (narrow and okC and cx and top and ptop and UIParent) then
    GameTooltip:SetOwner(f, "ANCHOR_TOPLEFT")
  else
    GameTooltip:SetOwner(f, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local ps, ts = panel:GetEffectiveScale(), GameTooltip:GetEffectiveScale()
    local dy = (top * f:GetEffectiveScale() - ptop * ps) / ts
    local screenW = UIParent:GetWidth() * UIParent:GetEffectiveScale()
    if C.TipSide(cx * ps, screenW) == "RIGHT" then
      GameTooltip:SetPoint("TOPLEFT", panel, "TOPRIGHT", 8 * ps / ts, dy)
    else
      GameTooltip:SetPoint("TOPRIGHT", panel, "TOPLEFT", -8 * ps / ts, dy)
    end
  end
  GameTooltip:SetText(title or "", 1, 1, 1)
  if desc and desc ~= "" then GameTooltip:AddLine(desc, nil, nil, nil, true) end
  GameTooltip:Show()
end

local function label(f, text, desc, reserve)
  f.label = W.Text(f, 12, "regular", "text")
  f.label:SetPoint("LEFT", 0, 0)
  f.label:SetPoint("RIGHT", f, "RIGHT", -(reserve or (CW() + 12)), 0)
  f.label:SetWordWrap(true)
  f.label:SetText(text or "")
  if desc and desc ~= "" then
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self) C.ShowTip(self, text, desc) end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
end

-- Tooltip der Zeile auch über den Bedienelementen selbst zeigen (Schalter, Regler, Knöpfe)
local function bindTip(f, ...)
  local show = f:GetScript("OnEnter")
  if not show then return end
  for i = 1, select("#", ...) do
    local region = select(i, ...)
    if region and region.HookScript then
      region:HookScript("OnEnter", function() show(f) end)
      region:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
  end
end

function C.Header(parent, width, text)
  local f = base(parent, width, 30)
  f.text = W.Text(f, 13, "semibold", "heading")
  f.text:SetPoint("BOTTOMLEFT", 0, 8)
  f.text:SetText(text or "")
  f.line = f:CreateTexture(nil, "ARTWORK")
  f.line:SetTexture(WHITE)
  f.line:SetVertexColor(Theme.RGBA("sep"))
  f.line:SetHeight(1)
  f.line:SetPoint("BOTTOMLEFT", 0, 2)
  f.line:SetPoint("BOTTOMRIGHT", 0, 2)
  return f
end

function C.Text(parent, width, text, size)
  local f = base(parent, width, 20)
  f.text = W.Text(f, size or 12, "regular", "muted")
  f.text:SetPoint("TOPLEFT", 0, -2)
  f.text:SetWidth(width)
  f.text:SetText(text or "")
  f:SetHeight(math.max(20, math.ceil(f.text:GetStringHeight() or 14) + 8))
  return f
end

-- Schalter (Pille mit Knopf)
function C.Toggle(parent, width, text, desc, get, set)
  local f = base(parent, width)
  label(f, text, desc, S(52)) -- Schalter ist nur 36 px breit
  local sw = CreateFrame("Button", nil, f)
  sw:SetPoint("RIGHT", 0, 0)
  f.input = sw
  bindTip(f, sw)
  -- Blizzard-Aussehen: Kästchen mit Haken wie in den Spieleinstellungen
  if W.IsBlizzard() then
    local G = W.GAME_TEX
    sw:SetSize(24, 24)
    sw.box = sw:CreateTexture(nil, "ARTWORK")
    sw.box:SetTexture(G.checkUp); sw.box:SetAllPoints()
    sw.check = sw:CreateTexture(nil, "OVERLAY")
    sw.check:SetTexture(G.check); sw.check:SetAllPoints()
    sw:SetHighlightTexture(G.checkHighlight, "ADD")
    function f:Refresh()
      local on = get() and true or false
      self.value = on
      sw.check:SetShown(on)
    end
    sw:SetScript("OnClick", function() if f.enabled then set(not f.value) end end)
    f:Refresh()
    return f
  end
  sw:SetSize(36, 20)
  sw.track = W.Panel(sw, Theme.RADIUS.button, "surface", "border")
  sw.track:SetAllPoints()
  sw.knob = sw.track:CreateTexture(nil, "OVERLAY") -- auf dem Panel, sonst liegt es darunter
  sw.knob:SetTexture(Theme.TEX.circle)
  sw.knob:SetSize(14, 14)
  function f:Refresh()
    local on = get() and true or false
    self.value = on
    sw.track:SetFill(on and "gold" or "surface")
    sw.knob:ClearAllPoints()
    sw.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
    sw.knob:SetVertexColor(Theme.RGBA(on and "onGold" or "muted"))
  end
  sw:SetScript("OnClick", function() if f.enabled then set(not f.value) end end)
  f:Refresh()
  return f
end

-- Schieberegler mit Wertanzeige; setzt beim Loslassen
-- Fenster mit dem Regler beim Ziehen festhalten (Spieltest: das Zahnrad-Menü hängt am Guide-Fenster, das beim
-- Skalieren mitwandert – der Regler lief unter der Maus weg); danach dockt es wieder an (panel.Redock)
local function pin(f)
  local p = outerPanel(f)
  local okL, l = pcall(function() return p:GetLeft() end)
  local okT, t = pcall(function() return p:GetTop() end)
  if not (okL and okT and l and t) then return end
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
end

local function unpin(f)
  local p = outerPanel(f)
  local redock = rawget(p, "Redock")
  if redock then pcall(redock) end
end

-- live(v): beim Ziehen sofort anwenden (Nutzer: „muss immer live mitgehen“); set(v) einmal beim Loslassen
function C.Range(parent, width, text, desc, min, max, step, get, set, format, live)
  local f = base(parent, width)
  -- im schmalen Zahnrad-Menü kürzerer Regler (Spieltest: „Skalieru...“)
  local cw = width < S(320) and S(180) or CW()
  label(f, text, desc, cw + 12)
  f.valueText = W.Text(f, 11, "semibold", "text")
  f.valueText:SetPoint("RIGHT", 0, 0)
  f.valueText:SetWidth(52)
  f.valueText:SetJustifyH("RIGHT")
  local s = CreateFrame("Slider", nil, f)
  s:SetOrientation("HORIZONTAL")
  s:EnableMouse(true) -- ohne Vorlage ist ein Slider sonst nicht greifbar
  s:SetSize(cw - 60, 16)
  s:SetPoint("RIGHT", f.valueText, "LEFT", -8, 0)
  s:SetMinMaxValues(min, max)
  s:SetValueStep(step or 0.01)
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  s.track = s:CreateTexture(nil, "BACKGROUND")
  s.track:SetTexture(WHITE)
  s.track:SetPoint("LEFT"); s.track:SetPoint("RIGHT")
  if W.IsBlizzard() then
    -- Spiel-Regler: dünne Linie, Daumen aus den Spieltexturen
    s.track:SetVertexColor(Theme.RGBA("border"))
    s.track:SetHeight(1)
    s:SetThumbTexture(W.GAME_TEX.sliderThumb)
    local thumb = s:GetThumbTexture()
    thumb:SetSize(32, 32)
  else
    s.track:SetVertexColor(Theme.RGBA("surface"))
    s.track:SetHeight(4)
    s:SetThumbTexture(Theme.TEX.circle)
    local thumb = s:GetThumbTexture()
    thumb:SetSize(14, 14)
    thumb:SetVertexColor(Theme.RGBA("gold"))
  end
  f.input = s
  bindTip(f, s)
  local fmt = format or function(v)
    local n = math.floor(v / (step or 1) + 0.5) * (step or 1)
    return (math.abs(n - math.floor(n)) < 1e-6) and tostring(math.floor(n)) or string.format("%.2f", n)
  end
  local updating = false
  function f:Refresh()
    local v = tonumber(get()) or min
    updating = true
    s:SetValue(v)
    updating = false
    self.valueText:SetText(fmt(v))
  end
  s:SetScript("OnValueChanged", function(_, v)
    if updating then return end
    if step and step > 0 then v = math.floor((v - min) / step + 0.5) * step + min end
    f.valueText:SetText(fmt(v))
    if f.enabled and live and v ~= f.lastLive then
      f.lastLive = v
      pcall(live, v)
    end
    f.pending = v
  end)
  s:SetScript("OnMouseDown", function() if f.enabled and live then pin(f) end end)
  s:SetScript("OnMouseUp", function()
    f.lastLive = nil
    if f.pending and f.enabled then
      local v = f.pending
      f.pending = nil
      set(v)
    end
    if live then unpin(f) end
  end)
  f:Refresh()
  return f
end

-- Auswahl: Knopf mit aktuellem Wert, Klick öffnet eine Liste. Sie schließt bei Klick daneben und wenn ihr Knopf
-- verschwindet (Spieltest: Zahnrad-Menü schloss, die Liste blieb stehen); Klick auf den Knopf schaltet selbst um
function C.ListShouldClose(list, anchor)
  if not (anchor and anchor:IsVisible()) then return true end
  return not list:IsMouseOver() and not anchor:IsMouseOver()
end

local listPopup
local function openList(anchor, entries, onPick)
  if not listPopup then
    listPopup = W.Panel(UIParent, Theme.RADIUS.card, "card", "border")
    W.Shadow(listPopup, 10)
    listPopup:SetFrameStrata("FULLSCREEN_DIALOG")
    listPopup:SetClampedToScreen(true)
    listPopup:EnableMouse(true)
    listPopup:EnableMouseWheel(true)
    listPopup.rows, listPopup.offset = {}, 0
    _G.RestedUIOptionList = listPopup
    tinsert(UISpecialFrames, "RestedUIOptionList")
    pcall(listPopup.RegisterEvent, listPopup, "GLOBAL_MOUSE_DOWN")
    listPopup:SetScript("OnEvent", function(self)
      if self:IsShown() and C.ListShouldClose(self, self.anchor) then self:Hide() end
    end)
    listPopup:SetScript("OnUpdate", function(self)
      if not (self.anchor and self.anchor:IsVisible()) then self:Hide() end
    end)
  end
  local p = listPopup
  if p:IsShown() and p.anchor == anchor then p:Hide(); return end
  p.anchor, p.entries, p.onPick, p.offset = anchor, entries, onPick, 0
  local maxRows = 14
  local function render()
    local count = math.min(#p.entries, maxRows)
    for i = 1, math.max(count, #p.rows) do
      local b = p.rows[i]
      if not b then
        b = CreateFrame("Button", nil, p)
        b:SetHeight(22)
        b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
        b:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 22) -- nicht „RIGHT“: das setzt auch die senkrechte Mitte
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetTexture(WHITE)
        b.hl:SetVertexColor(Theme.RGBA("gold", 0.10))
        b.text = W.Text(b, 12, "regular", "text")
        b.text:SetPoint("LEFT", 6, 0)
        b.text:SetPoint("RIGHT", -6, 0)
        b.text:SetWordWrap(false)
        b:SetScript("OnClick", function(self) p:Hide(); p.onPick(self.entry.value) end)
        p.rows[i] = b
      end
      local e = p.entries[i + p.offset]
      if i <= count and e then
        b.entry = e
        b.text:SetText(e.text)
        b:Show()
      else
        b:Hide()
      end
    end
    p:SetHeight(12 + math.max(1, count) * 22)
  end
  p:SetScript("OnMouseWheel", function(_, delta)
    p.offset = math.max(0, math.min(math.max(0, #p.entries - maxRows), p.offset - delta))
    render()
  end)
  p:SetWidth(math.max(160, anchor:GetWidth()))
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  render()
  p:Show()
end

-- entries() → { {value, text} } in Anzeige-Reihenfolge
function C.Select(parent, width, text, desc, entries, get, set)
  local f = base(parent, width)
  label(f, text, desc)
  local b = W.Button(f, "", "secondary", function(btn)
    if f.enabled then openList(btn, entries(), function(v) set(v) end) end
  end)
  b:SetSize(CW(), 24)
  b:SetPoint("RIGHT", 0, 0)
  f.input = b
  bindTip(f, b)
  function f:Refresh()
    local cur = get()
    local list = entries()
    -- Wert nicht (mehr) in der Liste (Schrift-Addon entfernt): wirkt wie der erste Eintrag
    local shown = list[1] and list[1].text or tostring(cur or "")
    for _, e in ipairs(list) do if e.value == cur then shown = e.text break end end
    b:SetLabel(shown)
  end
  f:Refresh()
  return f
end

-- Segmente: wenige Werte nebeneinander, aktiver Wert gold hinterlegt
-- Breite der Felder: alle gleich breit, so breit wie das längste Wort plus Luft (Spieltest: „Normal |
-- Kompakt | Fokus“ in festen 168 px wirkte zu knapp), mindestens minTotal, höchstens maxTotal
function C.SegmentWidth(textWidths, minTotal, pad, maxTotal)
  local n = math.max(1, #textWidths)
  local widest = 0
  for _, w in ipairs(textWidths) do widest = math.max(widest, w) end
  local total = math.max(minTotal, n * (widest + 2 * pad) + 4)
  if maxTotal then total = math.min(total, maxTotal) end
  return (total - 4) / n, total
end

function C.Segmented(parent, width, text, desc, entries, get, set, controlW)
  local f = base(parent, width)
  label(f, text, desc)
  local list = entries()
  -- Blizzard-Aussehen: nebeneinanderliegende Spielknöpfe, der aktive gedrückt mit goldenem Text
  local blizz = W.IsBlizzard()
  local track = blizz and CreateFrame("Frame", nil, f) or W.Panel(f, Theme.RADIUS.button, "surface", "border")
  f.segs = {}
  for i, e in ipairs(list) do
    local b = CreateFrame("Button", nil, track)
    -- goldene Fläche als Texturen auf dem Knopf selbst, Text darüber (eindeutige Ebenen)
    if blizz then W.SkinGameButton(b) else W.Decorate(b, Theme.RADIUS.button, "gold") end
    b.text = W.Text(b, 11, "semibold", "muted")
    if not blizz then -- Spielknöpfe leuchten selbst
      b.hl = b:CreateTexture(nil, "HIGHLIGHT")
      b.hl:SetAllPoints()
      b.hl:SetTexture(WHITE)
      b.hl:SetVertexColor(1, 1, 1, 0.06)
    end
    b.text:SetPoint("CENTER")
    b.text:SetJustifyH("CENTER")
    b.text:SetWordWrap(false)
    b.text:SetText(e.text)
    b.value = e.value
    b:SetScript("OnClick", function(self) if f.enabled then set(self.value) end end)
    f.segs[i] = b
  end
  local widths = {}
  -- Breiten wie in Friz Quadrata (W.StableWidth): ein Schriftwechsel verschiebt die Knöpfe nicht
  for i, b in ipairs(f.segs) do widths[i] = W.StableWidth(b.text) end
  -- höchstens so breit, dass die Beschriftung links daneben noch ganz passt
  local labelW = math.ceil(W.StableWidth(f.label))
  local room = (width or 0) > 0 and (width - labelW - S(16)) or nil
  local segW, cw = C.SegmentWidth(widths, math.min(S(controlW or 200), room or math.huge), S(10), room)
  track:SetSize(cw, 24)
  track:SetPoint("RIGHT", 0, 0)
  f.label:SetPoint("RIGHT", f, "RIGHT", -(cw + 12), 0)
  for i, b in ipairs(f.segs) do
    b:SetSize(segW, 20)
    b:SetPoint("LEFT", 2 + (i - 1) * segW, 0)
  end
  f.input = track
  bindTip(f, unpack(f.segs))
  function f:Refresh()
    local cur = get()
    for _, b in ipairs(self.segs) do
      local on = b.value == cur
      if blizz then
        b._down = on
        b:SetPressed(on)
        b.text:SetTextColor(Theme.RGBA(on and "gold" or "muted"))
      else
        b:SetFill("gold", on and 1 or 0)
        b.text:SetTextColor(Theme.RGBA(on and "onGold" or "muted"))
      end
    end
  end
  f:Refresh()
  return f
end

-- −/+: Wert in der Mitte, Knöpfe links/rechts; step(dir) liefert den neuen Wert
function C.Stepper(parent, width, text, desc, step, display, get, set, controlW)
  local f = base(parent, width)
  label(f, text, desc)
  local cw = S(controlW or 120)
  f.label:SetPoint("RIGHT", f, "RIGHT", -(cw + 12), 0)
  local plus = W.Button(f, "+", "icon", function() if f.enabled then set(step(get(), 1)) end end)
  plus:SetPoint("RIGHT", 0, 0)
  local minus = W.Button(f, "−", "icon", function() if f.enabled then set(step(get(), -1)) end end)
  minus:SetPoint("RIGHT", -(cw - 24), 0)
  f.valueText = W.Text(f, 12, "semibold", "text")
  f.valueText:SetPoint("LEFT", minus, "RIGHT", 0, 0)
  f.valueText:SetPoint("RIGHT", plus, "LEFT", 0, 0)
  f.valueText:SetJustifyH("CENTER")
  f.valueText:SetWordWrap(false)
  f.input = plus
  bindTip(f, plus, minus)
  function f:Refresh()
    local v = get()
    self.valueText:SetText(display and display(v) or tostring(v))
    local up, down = step(v, 1), step(v, -1)
    plus:SetAlpha(up ~= v and 1 or 0.35)
    minus:SetAlpha(down ~= v and 1 or 0.35)
  end
  f:Refresh()
  return f
end

-- Mehrfachauswahl: Überschrift + ein Schalter je Wert
function C.Multi(parent, width, text, desc, entries, get, set)
  local list = entries()
  local f = base(parent, width, 24 + #list * ROW())
  f.title = W.Text(f, 12, "semibold", "text")
  f.title:SetPoint("TOPLEFT", 0, -4)
  f.title:SetText(text or "")
  f.items = {}
  for i, e in ipairs(list) do
    local t = C.Toggle(f, width - 16, e.text, nil, function() return get(e.value) end,
      function(v) set(e.value, v) end)
    t:SetPoint("TOPLEFT", 16, -24 - (i - 1) * ROW())
    f.items[i] = t
  end
  function f:Refresh() for _, t in ipairs(self.items) do t:Refresh() end end
  local baseEnable = f.SetEnabled
  function f:SetEnabled(on)
    baseEnable(self, on)
    for _, t in ipairs(self.items) do t:SetEnabled(on) end
  end
  return f
end

-- Eingabefeld; Enter übernimmt
function C.Input(parent, width, text, desc, get, set, multiline)
  local h = multiline and 90 or ROW()
  local f = base(parent, width, h)
  label(f, text, desc)
  if multiline then
    f.label:ClearAllPoints()
    f.label:SetPoint("TOPLEFT", 0, -4)
  end
  local bg = W.Panel(f, Theme.RADIUS.button, "surface", "border")
  bg:SetSize(CW(), multiline and 64 or 24)
  bg:SetPoint(multiline and "BOTTOMRIGHT" or "RIGHT", 0, multiline and 2 or 0)
  local e = CreateFrame("EditBox", nil, bg)
  e:SetPoint("TOPLEFT", 6, -4)
  e:SetPoint("BOTTOMRIGHT", -6, 4)
  e:SetAutoFocus(false)
  e:EnableMouse(true)
  e:SetMultiLine(multiline and true or false)
  W.TrackFont(e, 12, "regular")
  e:SetTextColor(Theme.RGBA("text"))
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Refresh() end)
  e:SetScript("OnEnterPressed", function(self)
    if multiline and IsShiftKeyDown() then self:Insert("\n") return end
    self:ClearFocus()
    if f.enabled then set(self:GetText()) end
  end)
  f.input = e
  function f:Refresh() e:SetText(tostring(get() or "")) end
  f:Refresh()
  return f
end

function C.Button(parent, width, text, desc, onClick)
  local f = base(parent, width)
  local b = W.Button(f, text or "", "secondary", function() if f.enabled then onClick() end end)
  b:SetHeight(26)
  b:SetPoint("LEFT", 0, 0)
  b:SetWidth(math.min(width, math.max(160, (b.label:GetStringWidth() or 100) + 32)))
  if desc and desc ~= "" then b.tooltip = desc end
  f.input = b
  bindTip(f, b)
  return f
end

-- Aktionskacheln: Raster aus Karten mit Name und kurzer Beschreibung, zwei Spalten.
-- items: { name, desc, onClick }
function C.ActionGrid(parent, width, items)
  local GAP, CARD_H, COLS = 8, S(58), 2
  local rows = math.ceil(#items / COLS)
  local f = base(parent, width, rows * CARD_H + math.max(0, rows - 1) * GAP + 4)
  local cardW = (width - GAP * (COLS - 1)) / COLS
  f.cards = {}
  for i, it in ipairs(items) do
    local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
    local c = CreateFrame("Button", nil, f)
    c:SetSize(cardW, CARD_H)
    c:SetPoint("TOPLEFT", col * (cardW + GAP), -row * (CARD_H + GAP))
    -- Fläche als Texturen auf der Kachel selbst, Inhalt darüber (eindeutige Ebenen – Spieltest)
    W.Decorate(c, Theme.RADIUS.card, "surface", "border")
    c.bg = c
    local top = c
    -- Farbe der Kachel (Lichtschein, Kästchen, Symbol); volles Kästchen z. B. für Discord (Markenregeln)
    local tint = it.color or "gold"
    local tileA = it.solidTile and 1 or 0.18
    c.glow = top:CreateTexture(nil, "BORDER", nil, 0)
    c.glow:SetTexture(Theme.TEX.glow)
    c.glow:SetTexCoord(0, 0.62, 0.12, 0.88)
    c.glow:SetPoint("TOPRIGHT", top, "TOPRIGHT", -3, -3)
    c.glow:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", -3, 3)
    c.glow:SetWidth(cardW * 0.62)
    c.glow:SetVertexColor(Theme.RGBA(tint, 0.30))
    -- Wasserzeichen: dasselbe Symbol groß und blass, rechts am Kachelrand angeschnitten
    if it.icon then
      c.mark = top:CreateTexture(nil, "BORDER", nil, 1)
      c.mark:SetTexture(it.icon)
      c.mark:SetTexCoord(0, 0.7, 0, 1)
      c.mark:SetSize(CARD_H * 1.1 * 0.7, CARD_H * 1.1)
      c.mark:SetPoint("RIGHT", top, "RIGHT", -1, -6)
      c.mark:SetVertexColor(Theme.RGBA("white", 0.07))
    end
    -- Symbol in einem dezent getönten, abgerundeten Kästchen
    local TILE = 32
    c.tile = top:CreateTexture(nil, "BORDER", nil, 2)
    c.tile:SetTexture(W.IsBlizzard() and WHITE or Theme.TEX.r14) -- Blizzard: eckig
    c.tile:SetSize(TILE, TILE)
    c.tile:SetPoint("LEFT", 12, 0)
    c.tile:SetVertexColor(Theme.RGBA(tint, tileA))
    c.icon = top:CreateTexture(nil, "ARTWORK")
    ns.W.SetIcon(c.icon, it.icon or Theme.Icon("gear"), 18)
    c.icon:SetPoint("CENTER", c.tile, "CENTER")
    c.icon:SetVertexColor(Theme.RGBA(it.iconColor or tint))
    local TEXT_L = 12 + TILE + 12
    c.name = W.Text(top, 12, "semibold", "text")
    c.name:SetPoint("TOPLEFT", TEXT_L, -11)
    c.name:SetPoint("RIGHT", -12, 0)
    c.name:SetWordWrap(false)
    c.name:SetText(it.name or "")
    c.desc = W.Text(top, 11, "regular", "muted")
    c.desc:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
    c.desc:SetPoint("RIGHT", -12, 0)
    c.desc:SetJustifyV("TOP")
    if c.desc.SetMaxLines then pcall(c.desc.SetMaxLines, c.desc, 2) end
    c.desc:SetText(it.desc or "")
    if not it.desc or it.desc == "" then
      c.name:ClearAllPoints()
      c.name:SetPoint("LEFT", TEXT_L, 0)
      c.name:SetPoint("RIGHT", -12, 0)
    end
    -- gesperrte Aktion (RestedXP disabled): blass, kein Klick; Tooltip mit voller Beschreibung
    if it.disabled then c:SetAlpha(0.45) end
    c:SetScript("OnEnter", function(self)
      if it.disabled then return end
      self.bg:SetBorder("gold", 0.6); self.bg:SetFill("surface", 1)
      if self.mark then self.mark:SetVertexColor(Theme.RGBA("white", 0.12)) end
      self.tile:SetVertexColor(Theme.RGBA(tint, math.min(1, tileA + 0.1)))
      if self.glow then self.glow:SetVertexColor(Theme.RGBA(tint, 0.45)) end
      if it.desc and it.desc ~= "" then C.ShowTip(self, it.name, it.desc) end
    end)
    c:SetScript("OnLeave", function(self)
      self.bg:SetBorder("border"); self.bg:SetFill("surface")
      if self.mark then self.mark:SetVertexColor(Theme.RGBA("white", 0.07)) end
      self.tile:SetVertexColor(Theme.RGBA(tint, tileA))
      if self.glow then self.glow:SetVertexColor(Theme.RGBA(tint, 0.30)) end
      GameTooltip:Hide()
    end)
    c:SetScript("OnClick", function() if f.enabled and not it.disabled and it.onClick then it.onClick() end end)
    f.cards[i] = c
  end
  return f
end

-- Farbfeld → Blizzards Farbwähler. set wird beim Ziehen laufend aufgerufen (nur setzen,
-- nicht neu aufbauen); onDone einmal, wenn der Farbwähler schließt.
local pickerDone, pickerHooked
local function hookPicker()
  if pickerHooked or not (ColorPickerFrame and ColorPickerFrame.HookScript) then return end
  pickerHooked = true
  ColorPickerFrame:HookScript("OnHide", function()
    local fn = pickerDone
    pickerDone = nil
    if fn then pcall(fn) end
  end)
end

function C.Color(parent, width, text, desc, hasAlpha, get, set, onDone)
  local f = base(parent, width)
  label(f, text, desc)
  local sw = CreateFrame("Button", nil, f)
  sw:SetSize(36, 20)
  sw:SetPoint("RIGHT", 0, 0)
  sw.border = W.Panel(sw, Theme.RADIUS.button, "border")
  sw.border:SetAllPoints()
  sw.fill = sw.border:CreateTexture(nil, "OVERLAY") -- auf dem Panel, sonst liegt es darunter
  sw.fill:SetTexture(WHITE)
  sw.fill:SetPoint("TOPLEFT", 3, -3)
  sw.fill:SetPoint("BOTTOMRIGHT", -3, 3)
  f.input = sw
  bindTip(f, sw)
  function f:Refresh()
    local r, g, b, a = get()
    sw.fill:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
  end
  sw:SetScript("OnClick", function()
    if not f.enabled then return end
    local r, g, b, a = get()
    -- Modern: RestedUIs Farbwähler; Blizzard-Look: der des Spiels (Nutzerwunsch)
    if ns.ColorPicker and not Theme.IsBlizzard() then
      ns.ColorPicker.Open({ r = r, g = g, b = b, a = a, hasAlpha = hasAlpha, anchor = f,
        onChange = function(nr, ng, nb, na) set(nr, ng, nb, na) end, onDone = onDone })
      return
    end
    if not ColorPickerFrame then return end
    local function apply()
      local nr, ng, nb = ColorPickerFrame:GetColorRGB()
      local na = hasAlpha and (ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha()
        or (1 - (OpacitySliderFrame and OpacitySliderFrame:GetValue() or 0))) or nil
      set(nr, ng, nb, na)
    end
    local function cancel() set(r, g, b, a) end
    hookPicker()
    pickerDone = onDone
    if ColorPickerFrame.SetupColorPickerAndShow then
      ColorPickerFrame:SetupColorPickerAndShow({
        r = r or 1, g = g or 1, b = b or 1, opacity = a or 1, hasOpacity = hasAlpha,
        swatchFunc = apply, opacityFunc = apply, cancelFunc = cancel,
      })
    else
      ColorPickerFrame.func, ColorPickerFrame.opacityFunc, ColorPickerFrame.cancelFunc = apply, apply, cancel
      ColorPickerFrame.hasOpacity, ColorPickerFrame.opacity = hasAlpha, 1 - (a or 1)
      ColorPickerFrame:SetColorRGB(r or 1, g or 1, b or 1)
      ColorPickerFrame:Hide(); ColorPickerFrame:Show()
    end
  end)
  f:Refresh()
  return f
end

-- Tastenbelegung: Klick, dann Taste drücken (Esc bricht ab)
function C.Keybind(parent, width, text, desc, get, set)
  local f = base(parent, width)
  label(f, text, desc)
  local b = W.Button(f, "", "secondary", nil)
  b:SetSize(CW(), 24)
  b:SetPoint("RIGHT", 0, 0)
  f.input = b
  bindTip(f, b)
  function f:Refresh()
    local key = get()
    b:SetLabel((key and key ~= "") and key or ns.L.OPT_NONE)
  end
  b:SetScript("OnClick", function()
    if not f.enabled then return end
    b:SetLabel(ns.L.OPT_PRESS_KEY)
    b:EnableKeyboard(true)
    b:SetScript("OnKeyDown", function(self, key)
      -- reine Umschalttasten: weiter warten (sonst ließe sich SHIFT-X nie belegen)
      if key:find("SHIFT") or key:find("CTRL") or key:find("ALT") then return end
      self:EnableKeyboard(false)
      self:SetScript("OnKeyDown", nil)
      -- Esc löscht die Belegung (wie in AceConfig)
      if key == "ESCAPE" then set("") return end
      local mod = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
        .. (IsShiftKeyDown() and "SHIFT-" or "")
      set(mod .. key)
    end)
  end)
  f:Refresh()
  return f
end

-- Sicherheitsnetz für unbekannte Elementtypen
function C.Unsupported(parent, width, text)
  local f = base(parent, width)
  label(f, text)
  local b = W.Button(f, ns.L.OPT_OPEN_RXP, "secondary", function() ns.Adapter:OpenOptions() end)
  b:SetSize(CW(), 24)
  b:SetPoint("RIGHT", 0, 0)
  return f
end
