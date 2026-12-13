local ADDON, ns = ...

-- Welt- und Minimap: Zielring, Wegpunkte aktiver Schritte, Weg als Punkte („Ameisen“),
-- Pfadlinien des Guides und eingefärbte Fundgebiete (Questie).
local MO = { world = {}, mini = {}, areaWorld = {} }
ns.MapOverlay = MO

-- Schrittnummer im Wegpunkt (Nutzer-Kommentar, wie RestedXPs Kartenpins); höchstens dreistellig
function MO.PinNumber(stepIndex, enabled)
  if not (enabled and stepIndex) or stepIndex > 999 then return nil end
  return tostring(stepIndex)
end

MO.NEXT_BADGE = 20 -- Spieltest: bei 18 waren die Zahlen zu klein oder zu groß für die Scheibe

-- Punkte für die Schritte unter „Danach“ (Spieltest: fehlten auf der Karte, weil RestedXPs eigene Pins
-- ausgeblendet sind). steps: Schritte mit location {mapID, x, y in 0–100}; toWorld(mapID, x, y) → wx, wy, inst
function MO.UpcomingPins(steps, toWorld, enabled, numbers)
  local out = {}
  if not enabled then return out end
  for _, s in ipairs(steps or {}) do
    local loc = s.location
    if loc and loc.mapID and loc.x and loc.y then
      local ok, wx, wy, inst = pcall(toWorld, loc.mapID, loc.x / 100, loc.y / 100)
      -- jeder Schritt ein eigener Punkt, auch am selben Ort (Nutzer: Klick öffnet genau diesen Schritt);
      -- MO.Layout stellt berührende nebeneinander
      if ok and wx and wy then
        out[#out + 1] = { wx = wx, wy = wy, instance = inst, step = s.index, stepData = s,
                          label = MO.PinNumber(s.index, numbers) }
      end
    end
  end
  return out
end

local Theme = ns.Theme
local HBD, Pins
local MINI_RADIUS = 400     -- yd: Minimap-Punkte nur im Umkreis
local MINI_SPACING = 15     -- yd
local WORLD_MAX_DOTS = 60   -- je Abschnitt auf der Weltkarte
local MOVE_REFRESH = 10     -- yd Bewegung bis zur Minimap-Neuberechnung

-- Rahmen-Pools je Karte (world/mini), damit Entfernen und Neuanlegen billig bleibt
local pools = { world = { items = {}, used = 0 }, mini = { items = {}, used = 0 } }

-- Fremdes Kartensymbol (Questie-„?“, Flugmeister …) unter der Maus, das unser Punkt verdeckt?
-- Spieltest: der Zielring liegt oben und verdeckte die Quest darunter. Eigene Punkte/Flecken, reine
-- Grafiken und großflächige Kartenrahmen (Hervorhebung, Erkundung) zählen nicht.
local MAX_ICON = 64
local function mouseOn(f)
  return (f.IsMouseMotionEnabled and f:IsMouseMotionEnabled()) or (f.IsMouseEnabled and f:IsMouseEnabled())
end
local function foreignIcon(f, self)
  if f == self or f.mapKind or not (f.IsVisible and f:IsVisible()) then return false end
  if not mouseOn(f) or not f:IsMouseOver() then return false end
  return (f:GetWidth() or 0) <= MAX_ICON and (f:GetHeight() or 0) <= MAX_ICON
end
function MO.CoveredBy(self, container)
  if not (container and container.GetChildren) then return nil end
  for _, c in ipairs({ container:GetChildren() }) do
    if foreignIcon(c, self) then return c end
    if c ~= self and not c.mapKind and c.GetChildren and c:IsVisible() then
      local kids = { c:GetChildren() }
      local ours = false
      for _, k in ipairs(kids) do if k == self then ours = true end end
      if not ours then
        for _, k in ipairs(kids) do
          if foreignIcon(k, self) then return k end
        end
      end
    end
  end
  return nil
end

-- Maus an das Symbol darunter abgeben, bis der Zeiger unseren Punkt verlässt
local function yieldMouse(self)
  self:EnableMouse(false)
  self:SetScript("OnUpdate", function(f)
    if not f:IsMouseOver() then
      f:SetScript("OnUpdate", nil)
      f:EnableMouse(f.tip ~= nil)
    end
  end)
end

local function container(kind)
  if kind == "mini" then return _G.Minimap end
  local wm = _G.WorldMapFrame
  return wm and ((wm.ScrollContainer and wm.ScrollContainer.Child) or (wm.GetCanvas and wm:GetCanvas()))
end

-- Tooltip-Karte (ns.MapTip) statt GameTooltip; Inhalt aus ViewModel.PinTip
local function showTip(self)
  local tip = self.tip
  if not (tip and ns.MapTip) then return end
  local okC, under = pcall(MO.CoveredBy, self, container(self.mapKind))
  if okC and under then return yieldMouse(self) end
  local click = ns.GuideWindow ~= nil and not self.tip.mapId
  -- zusammengelegter Punkt (wie RestedXP): Liste aller Schritte, Klick → Auswahl
  local group = rawget(self, "group")
  if group then
    tip = { kind = "group", data = { steps = MO.GroupSteps(group, ns.Navigator and ns.Navigator:GetState()) } }
    if click then click = ns.L.MAP_TIP_CLICK_CHOOSE end
  -- aktuelles Ziel: erst beim Darüberfahren berechnen (Entfernung/Zeit aktuell)
  elseif tip.fn then
    local okT, t = pcall(tip.fn, ns.Navigator and ns.Navigator:GetState())
    if not okT or not t then return end
    tip = t
  end
  local ok, title, lines, footer = pcall(ns.ViewModel.PinTip, tip.kind, tip.data)
  if not ok then return end
  -- „Klicken: Schritt öffnen“ nur, wenn der Klick das auch tut (Anlegestellen öffnen die Karte drüben)
  pcall(ns.MapTip.Show, ns.MapTip, self, title, lines, footer, click)
end

local function hideTip()
  if ns.MapTip then ns.MapTip:Hide() end
end

-- Klick auf einen Punkt: Leitfenster bei diesem Schritt öffnen (Wegpunkte: ihr Schritt,
-- sonst der aktuelle). RestedXP springt nicht ungefragt – andere Schritte als Vorschau.
-- Spieltest: das Fenster liegt unter der offenen Weltkarte → Klick auf der Weltkarte schließt
-- sie, damit man den Schritt sieht; das Fenster leuchtet kurz auf (auch beim aktuellen Schritt).
-- Anlegestelle zu einem anderen Kontinent (tip.mapId): Klick auf der Weltkarte zeigt die Karte dort.
-- Rückgabe: "map", "step" oder nil (nichts getan)
function MO.OnPinClick(tip, mapKind, button)
  if button ~= "LeftButton" or not tip then return nil end
  local wm = _G.WorldMapFrame
  if tip.mapId and mapKind == "world" and wm and wm.SetMapID then
    hideTip()
    wm:SetMapID(tip.mapId)
    return "map"
  end
  if not ns.GuideWindow then return nil end
  hideTip()
  if mapKind == "world" and wm and wm:IsShown() then
    if HideUIPanel then HideUIPanel(wm) else wm:Hide() end
  end
  ns.GuideWindow:FocusStep(tip.step)
  return "step"
end

-- Schritte eines zusammengelegten Punkts für Tooltip und Auswahl: { { step, data } } in Listenreihenfolge
-- je Schritt ein Punkt (Spieltest: Ziel und Wegpunkt von Schritt 40 an einer Stelle → „2 Schritte hier“
-- mit zweimal Schritt 40); Punkte ohne Schrittnummer bleiben einzeln
function MO.DistinctSteps(frames)
  local out, seen = {}, {}
  for _, m in ipairs(frames or {}) do
    local step = m.tip and m.tip.step
    if step == nil or not seen[step] then
      if step ~= nil then seen[step] = true end
      out[#out + 1] = m
    end
  end
  return out
end

function MO.GroupSteps(frames, state)
  local out = {}
  for _, m in ipairs(frames or {}) do
    local tip = m.tip or {}
    local t = tip
    if tip.fn then
      local ok, r = pcall(tip.fn, state)
      t = ok and r or {}
    end
    out[#out + 1] = { step = tip.step, data = t.data or {} }
  end
  return out
end

-- Klick auf einen zusammengelegten Punkt: Auswahlliste, ein Eintrag öffnet genau seinen Schritt (wie ein
-- einzelner Punkt). Rückgabe "menu" oder nil
function MO.OnGroupClick(frames, mapKind, button)
  if button ~= "LeftButton" or not (frames and frames[1] and ns.ContextMenu) then return nil end
  local steps = MO.GroupSteps(frames, ns.Navigator and ns.Navigator:GetState())
  local _, lines = ns.ViewModel.PinTip("group", { steps = steps })
  local heads = {}
  for _, l in ipairs(lines or {}) do if l.header then heads[#heads + 1] = l end end
  local choices = {}
  for k, m in ipairs(frames) do
    choices[k] = { text = heads[k] and heads[k].choice or tostring(m.tip and m.tip.step or "?"),
                   fn = function() MO.OnPinClick(m.tip, mapKind, "LeftButton") end }
  end
  hideTip()
  ns.ContextMenu:OpenChoices(choices)
  return "menu"
end

local function clickTip(self, button)
  local group = rawget(self, "group")
  local ok, res
  if group then
    ok, res = pcall(MO.OnGroupClick, group, self.mapKind, button)
  else
    ok, res = pcall(MO.OnPinClick, self.tip, self.mapKind, button)
  end
  -- für /rui debug: kam der Klick an und was ist passiert
  MO.lastClick = { button = tostring(button), map = self.mapKind, step = self.tip and self.tip.step,
                   ok = ok, did = ok and res or nil, err = (not ok) and tostring(res) or nil }
end

-- Kreise der Weltkarten-Nadeln in der passenden vorgerasterten Größe (Spieltest: der auf ~18 Punkte
-- verkleinerte 64er-Kreis war pixelig). Erst sicher, wenn die Nadel auf der Karte hängt: beim Zeigen erneut.
-- Schriftgröße der Schrittnummer in ganzen Bildschirmpixeln (Spieltest: Zahlen unscharf und zu groß für
-- die Scheibe); discPx = Scheibe in Pixeln, mehr Stellen → kleiner
local BADGE_K = { 0.62, 0.56, 0.47 }
function MO.BadgeFontPx(label, discPx)
  local digits = 1
  for d in tostring(label or ""):gmatch("%d+") do digits = math.max(digits, #d) end
  local k = BADGE_K[math.min(digits, 3)]
  return math.max(8, math.floor((discPx or 17) * k + 0.5))
end

-- Punkt als Ganzes aufs Pixelraster (Spieltest: Zahlen nicht immer mittig – Zahl und Scheibe wurden getrennt
-- gerundet): Scheibe in ganzen Pixeln, Kanten auf dem Raster, Rand in ganzen Pixeln, Zahl in der Mitte mit
-- ihrer Kante auf dem Raster (≤ ½ Pixel daneben). Mitte cx, cy und Größe in Einheiten, per = Pixel je Einheit,
-- textW/textH in Einheiten → Versatz der Scheibe (ox, oy), Größen (size, inner), Versatz der Zahl (tox, toy)
function MO.DotGeometry(cx, cy, size, per, textW, textH)
  local D = math.max(1, math.floor(size * per + 0.5))
  local su = D / per
  local left, bottom = (cx - su / 2) * per, (cy - su / 2) * per
  local L, B = math.floor(left + 0.5), math.floor(bottom + 0.5)
  local inset = math.max(1, math.floor(1.5 * per + 0.5))
  local tl = L + D / 2 - (textW or 0) * per / 2
  local tb = B + D / 2 - (textH or 0) * per / 2
  return { size = su, inner = (D - 2 * inset) / per, ox = (L - left) / per, oy = (B - bottom) / per,
           tox = (math.floor(tl + 0.5) - tl) / per, toy = (math.floor(tb + 0.5) - tb) / per,
           stack = math.max(2, math.floor(D * 0.18 + 0.5)) / per } -- Versatz der Stapel-Scheibe
end

local function snapDot(f, ph)
  local size = rawget(f, "crispSize")
  if not size then return end
  local cx, cy = f:GetCenter()
  local s = f:GetEffectiveScale()
  if not (cx and s and s > 0 and ph) then return end
  local per = s * ph / 768
  local dx, dy = rawget(f, "shiftX") or 0, rawget(f, "shiftY") or 0
  local t = rawget(f, "badgeLabel") and rawget(f, "badgeText")
  local g = MO.DotGeometry(cx + dx, cy + dy, size, per, t and t:GetStringWidth() or 0, t and t:GetStringHeight() or 0)
  local x, y = dx + g.ox, dy + g.oy
  local stacked = rawget(f, "stacked")
  local key = string.format("%.3f|%.3f|%.3f|%.3f|%.3f|%s", x, y, g.size, g.tox, g.toy, tostring(stacked))
  if rawget(f, "snapKey") == key then return end
  f.snapKey = key
  f.tex:ClearAllPoints()
  f.tex:SetPoint("CENTER", f, "CENTER", x, y)
  f.tex:SetSize(g.size, g.size)
  local disc = rawget(f, "badgeDisc")
  if disc then
    disc:ClearAllPoints()
    disc:SetPoint("CENTER", f, "CENTER", x, y)
    disc:SetSize(g.inner, g.inner)
  end
  if t then
    t:ClearAllPoints()
    t:SetPoint("CENTER", f, "CENTER", x + g.tox, y + g.toy)
  end
  local rim, back = rawget(f, "stackRim"), rawget(f, "stackDisc")
  if rim and stacked then
    rim:ClearAllPoints(); rim:SetPoint("CENTER", f, "CENTER", x + g.stack, y + g.stack); rim:SetSize(g.size, g.size)
    back:ClearAllPoints(); back:SetPoint("CENTER", f, "CENTER", x + g.stack, y + g.stack); back:SetSize(g.inner, g.inner)
  end
end

local function crispCircles(f)
  local size = rawget(f, "crispSize")
  if not (size and ns.W and ns.W.IconVariant) then return end
  local okS, scale = pcall(f.GetEffectiveScale, f)
  scale = okS and tonumber(scale) or nil
  local ph
  if GetPhysicalScreenSize then _, ph = GetPhysicalScreenSize() end
  local disc = Theme.Icon("disc")
  f.tex:SetTexture((ns.W.IconVariant(disc, size, scale, ph)))
  local badge = rawget(f, "badgeDisc")
  if badge then badge:SetTexture((ns.W.IconVariant(disc, size - 3, scale, ph))) end
  local rim, back = rawget(f, "stackRim"), rawget(f, "stackDisc")
  if rim then
    rim:SetTexture((ns.W.IconVariant(disc, size, scale, ph)))
    back:SetTexture((ns.W.IconVariant(disc, size - 3, scale, ph)))
  end
  local t, label = rawget(f, "badgeText"), rawget(f, "badgeLabel")
  if t and label then
    -- Einheiten ↔ Pixel: px = Einheiten · Skala · Bildschirmhöhe / 768
    local perUnit = (scale and scale > 0 and ph and ph > 0) and scale * ph / 768 or 1
    local px = MO.BadgeFontPx(label, (size - 3) * perUnit)
    t:SetFont(Theme.FONT.bold, px / perUnit, "")
    f.snapKey = nil
  end
end

-- Karte verschoben/gezoomt: berührende Punkte nebeneinander (MO.Layout), überdeckte Ringe ausblenden; jedes
-- Bild neu aus den echten Lagen
local setBadgeLabel, setStack -- unten (bei den Schrittpunkten)
function MO.DeclutterWorld()
  local p, frames, items = pools.world, {}, {}
  for i = 1, p.used do
    local f = p.items[i]
    local prio = f and rawget(f, "dotPrio")
    if prio and f:IsVisible() then
      local cx, cy = f:GetCenter()
      local s = f:GetEffectiveScale()
      if cx and s and s > 0 then
        local nums = rawget(f, "badgeNums")
        frames[#frames + 1] = f
        items[#items + 1] = { x = cx * s, y = cy * s, s = s, prio = prio,
                              h = (rawget(f, "crispSize") or f:GetHeight()) * s,
                              num = nums and nums[1], ring = rawget(f, "crispSize") == nil }
      end
    end
  end
  if items[1] and MO.PlayerSpot then
    local ok, spot = pcall(MO.PlayerSpot)
    if ok and spot then
      items[#items + 1] = { x = spot.x, y = spot.y, h = MO.NEXT_BADGE * 1.3 * items[1].s, prio = -1, player = true }
    end
  end
  local hidden, offsets, groups = MO.Layout(items)
  for i, f in ipairs(frames) do
    local o = offsets[i] or { 0, 0 }
    local dx, dy = o[1] / items[i].s, o[2] / items[i].s
    if math.abs(dx - (rawget(f, "shiftX") or 0)) > 0.01 or math.abs(dy - (rawget(f, "shiftY") or 0)) > 0.01 then
      MO.ShiftPin(f, dx, dy)
    end
    -- zusammengelegt: „86+“, Tooltip-Liste und Auswahl beim Klick (nur bei Änderung neu beschriften)
    local g, members = groups[i], nil
    if g and #g > 1 then
      local all = {}
      for k, m in ipairs(g) do all[k] = frames[m] end
      members = MO.DistinctSteps(all)
      if #members < 2 then members = nil end
    end
    local key = members and table.concat(g, ",") or nil
    if key ~= rawget(f, "groupKey") and rawget(f, "badgeNums") then
      f.groupKey = key
      if key then
        f.group = members
        -- kleine Wegpunkte tragen keine Zahl: die erste, die einer zeigt (sonst stand der Stapel leer da)
        local label
        for _, m in ipairs(members) do
          label = rawget(m, "baseLabel")
          if label then break end
        end
        setBadgeLabel(f, label)
      else
        f.group = nil
        setBadgeLabel(f, rawget(f, "baseLabel"))
      end
      setStack(f, key ~= nil)
    end
    local hide = hidden[i] or false
    if (rawget(f, "cluttered") or false) ~= hide then
      f.cluttered = hide
      f:SetAlpha(hide and 0 or (rawget(f, "baseAlpha") or 1))
      f:EnableMouse(not hide and f.tip ~= nil)
    end
  end
end

-- Karte verschoben/gezoomt: Punkte wieder auf ganze Pixel (jedes Bild, nur bei offener Karte)
function MO.SnapBadges()
  if not GetPhysicalScreenSize then return end
  local _, ph = GetPhysicalScreenSize()
  local p = pools.world
  for i = 1, p.used do
    local f = p.items[i]
    if f and rawget(f, "crispSize") and f:IsVisible() then pcall(snapDot, f, ph) end
  end
end

-- Karte gezoomt: Nadeln haben eine neue Skala → Scheiben und Zahlen neu einpassen
function MO.RecrispWorld()
  local p = pools.world
  for i = 1, p.used do
    local f = p.items[i]
    if f and f:IsShown() then crispCircles(f) end
  end
end

local function acquire(kind, texPath, size, r, g, b, a, tip)
  local p = pools[kind]
  p.used = p.used + 1
  local f = p.items[p.used]
  if not f then
    f = CreateFrame("Frame")
    f.tex = f:CreateTexture(nil, "OVERLAY")
    f.tex:SetAllPoints()
    f:SetScript("OnEnter", showTip)
    f:SetScript("OnLeave", hideTip)
    f:SetScript("OnMouseUp", clickTip)
    f:HookScript("OnShow", crispCircles)
    f.mapKind = kind
    p.items[p.used] = f
  end
  f:SetSize(size, size)
  f.crispSize = nil
  f.tex:SetTexture(texPath)
  f.tex:SetVertexColor(r, g, b, a)
  -- nur Punkte mit Tooltip fangen die Maus (Linien-Anker und Punktlinien nicht)
  f.tip = tip
  if (rawget(f, "shiftX") or 0) ~= 0 or (rawget(f, "shiftY") or 0) ~= 0 then MO.ShiftPin(f, 0, 0) end -- wiederverwendet
  if rawget(f, "snapKey") then -- eingerastete Größe abgeben (Pins werden für Ringe usw. wiederverwendet)
    f.snapKey = nil
    f.tex:ClearAllPoints()
    f.tex:SetAllPoints()
  end
  for _, key in ipairs({ "badgeDisc", "badgeText" }) do
    local x = rawget(f, key)
    if x then x:Hide() end
  end
  f.badgeLabel = nil -- Schrittnummer nur, wo sie gesetzt wird (Pins werden wiederverwendet)
  f:SetScript("OnUpdate", nil) -- ggf. abgegebene Maus (yieldMouse) zurücksetzen
  f.dotPrio = nil -- nimmt an „nie übereinander“ teil (MO.DeclutterWorld), setzt worldPin
  f.badgeNums, f.baseLabel, f.group, f.groupKey, f.src = nil, nil, nil, nil, nil
  if rawget(f, "stacked") then setStack(f, false) end
  f.cluttered, f.baseAlpha = nil, nil
  f:SetAlpha(1) -- auch „Danach“-Punkte sind blasser (MO.FadeAlpha)
  f:EnableMouse(tip ~= nil)
  f:Show()
  return f
end

-- Linien: dünne durchgehende Linien, selbst projiziert. Abschnitte werden in
-- Weltkoordinaten gemerkt und je Karte neu gezeichnet:
--  * Weltkarte: auf die gerade gezeigte Karte umgerechnet (auch über den Zonenrand hinaus – der
--    Kartenausschnitt schneidet ab), Breite unabhängig vom Kartenzoom.
--  * Minimap: laufend (≈30×/s) auf den sichtbaren Kreis gekürzt und wie HereBeDragons-Pins
--    projiziert (auch drehende Minimap). Keine Anker-Pins, die ausgeblendet werden können.
local lineHosts = {}
local linePools = { world = { items = {}, used = 0 }, mini = { items = {}, used = 0 } }
local segs = { world = {}, mini = {} }

local function lineHost(kind)
  if lineHosts[kind] ~= nil then return lineHosts[kind] or nil end
  local parent
  if kind == "world" then
    local wm = _G.WorldMapFrame
    parent = wm and ((wm.ScrollContainer and wm.ScrollContainer.Child) or (wm.GetCanvas and wm:GetCanvas()))
  else
    parent = _G.Minimap
  end
  if not (parent and CreateFrame) then return nil end
  local h = CreateFrame("Frame", nil, parent)
  if not h.CreateLine then lineHosts[kind] = false; return nil end
  h:SetAllPoints(parent)
  h:SetFrameLevel(parent:GetFrameLevel() + (kind == "mini" and 2 or 1))
  lineHosts[kind] = h
  return h
end

-- Ist Blizzards Kartenfläche durchsichtig? OpenMap legt im Kampf eine eigene Ansicht darüber, macht die
-- Fläche unsichtbar und nimmt nur HereBeDragons-Punkte mit. Dann zeichnen wir Linien und Flecken als
-- Kartenpunkte statt auf der Fläche. (Blizzards Ausblenden beim Laufen geht nie bis fast 0.)
function MO.CanvasHidden(canvas)
  if not (canvas and canvas.GetEffectiveAlpha) then return false end
  local a = canvas:GetEffectiveAlpha()
  return a ~= nil and a < 0.05
end

local function releaseLines(kind)
  local p = linePools[kind]
  for i = 1, p.used do p.items[i]:Hide() end
  p.used = 0
end

-- Spielerposition; im Kampf (geheime Werte) die letzte lesbare, siehe Geo.PlayerPoint
local function player() return ns.Geo.PlayerPoint(HBD) end

-- Linien enden am Rand eines Rings statt in seiner Mitte (Außenradius der Ringtextur: 30 von 64)
local RING_OUTER = 30 / 64
local MINI_PLAYER_GAP = 8 -- px: halbe Größe des Spielerpfeils auf der Minimap
function MO.RingRadius(size) return size * RING_OUTER end

-- Den Spielerpfeil zeichnet die Minimap selbst, Addon-Punkte liegen immer darüber (Spieltest: Gebietsflecken
-- verdeckten ihn). Der Spieler steht immer in der Mitte → Punkte, die ihn berühren, fast durchsichtig.
-- In Bildschirmpunkten gerechnet (Pins und Minimap können unterschiedlich skaliert sein).
local PLAYER_SPOT_ALPHA = 0.15
function MO.FadePlayerSpot(frames, mm)
  if not (mm and frames) then return end
  local cx, cy = mm:GetCenter()
  if not cx then return end
  local ms = mm:GetEffectiveScale()
  cx, cy = cx * ms, cy * ms
  for _, f in ipairs(frames) do
    if f:IsShown() then
      local x, y = f:GetCenter()
      local a = 1
      if x then
        local fs = f:GetEffectiveScale()
        local dx, dy = x * fs - cx, y * fs - cy
        local d = math.sqrt(dx * dx + dy * dy)
        if d < f:GetWidth() * fs / 2 + MINI_PLAYER_GAP * ms then a = PLAYER_SPOT_ALPHA end
      end
      f:SetAlpha(a)
    end
  end
end

-- Punkte liegen nie übereinander. Berühren sie sich auf dem Bildschirm (auch über Nachbarn), werden sie EIN Punkt
-- wie bei RestedXP („86+“; Reihen rutschten vom Ort weg). Er steht am Linienziel (prio 0),
-- sonst am aktuellen Schritt (prio 1), sonst am frühesten; die anderen sind darin (Tooltip-Liste, Klick → Auswahl).
-- Kein Punkt verlässt seinen Ort – außer unter den eigenen Spielerpfeil (der liegt obenauf): dann direkt darunter.
-- Jedes Bild ein Durchgang aus den echten Lagen (kein Nachlaufen beim Zoomen). Ringe weichen Punkten und Ringen.
-- items { x, y, h, prio, num?, ring?, player? } in Bildschirmeinheiten → hidden { [i] = true } (Ringe und
-- zusammengelegte Punkte), offsets { [i] = { dx, dy } } (nur unter dem Spielerpfeil),
-- groups { [rep] = { Mitglieder nach Schrittnummer } }
MO.DOT_GAP = 3 -- Mindestabstand (Spieltest: mit 1 Pixel klebten 86 und 89 aneinander)
function MO.Layout(items)
  local gap = MO.DOT_GAP
  local function touch(a, b)
    local dx, dy, min = a.x - b.x, a.y - b.y, a.h / 2 + b.h / 2 + gap
    return dx * dx + dy * dy < min * min
  end
  local function byNum(a, b)
    local na, nb = items[a].num or math.huge, items[b].num or math.huge
    if na ~= nb then return na < nb end
    return a < b
  end
  local dots = {}
  for i, it in ipairs(items) do
    if not (it.ring or it.player) then dots[#dots + 1] = i end
  end
  local hidden, offsets, groups, reps, seen = {}, {}, {}, {}, {}
  for _, i in ipairs(dots) do
    if not seen[i] then
      local g = { i }
      seen[i] = true
      local k = 1
      while k <= #g do
        for _, j in ipairs(dots) do
          if not seen[j] and touch(items[g[k]], items[j]) then seen[j] = true; g[#g + 1] = j end
        end
        k = k + 1
      end
      local rep = g[1]
      for _, m in ipairs(g) do
        local pm, pr = items[m].prio or 9, items[rep].prio or 9
        if pm < pr or (pm == pr and byNum(m, rep)) then rep = m end
      end
      table.sort(g, byNum)
      for _, m in ipairs(g) do if m ~= rep then hidden[m] = true end end
      groups[rep] = g
      reps[#reps + 1] = rep
    end
  end
  for _, p in ipairs(items) do
    if p.player then
      for _, r in ipairs(reps) do
        local it = items[r]
        if touch(p, it) then offsets[r] = { 0, p.y - (p.h / 2 + it.h / 2 + gap) - it.y } end
      end
    end
  end
  local kept = {}
  for _, r in ipairs(reps) do
    local it, o = items[r], offsets[r]
    kept[#kept + 1] = { x = it.x + (o and o[1] or 0), y = it.y + (o and o[2] or 0), h = it.h }
  end
  for i, it in ipairs(items) do
    if it.ring then
      local clash = false
      for _, k in ipairs(kept) do
        if touch(it, k) then clash = true break end
      end
      if clash then hidden[i] = true else kept[#kept + 1] = it end
    end
  end
  return hidden, offsets, groups
end

-- nummerierter Punkt am Ort p (wenige Yards)? Dann markiert er das Ziel schon (Spieltest: der Zielring lag
-- fast deckungsgleich auf dem Punktrand und sah unsauber aus)
function MO.BadgeAt(badges, p)
  if not (p and p.wx and p.wy) then return nil end
  for _, b in ipairs(badges or {}) do
    if b.instance == p.instance and math.abs(b.wx - p.wx) <= 2 and math.abs(b.wy - p.wy) <= 2 then return b end
  end
  return nil
end

-- Strecke A→B an beiden Enden um ra bzw. rb kürzen; nil, wenn nichts übrig bleibt
function MO.Shorten(ax, ay, bx, by, ra, rb)
  local dx, dy = bx - ax, by - ay
  local len = math.sqrt(dx * dx + dy * dy)
  if len <= ra + rb + 0.5 then return nil end
  local ux, uy = dx / len, dy / len
  return ax + ux * ra, ay + uy * ra, bx - ux * rb, by - uy * rb
end

-- Linie vom Spieler: beginnt erst hinter dem eigenen Pfeil (wie Zygor; der Pfeil liegt obenauf, Punkte weichen
-- ihm nicht mehr aus). PLAYER_GAP in Bildschirmpunkten, scale = Kartenskala
MO.PLAYER_GAP = 10
function MO.LiveShorten(x, y, bx, by, rb, scale)
  return MO.Shorten(x, y, bx, by, MO.PLAYER_GAP / (scale or 1), rb)
end

-- wie RestedXP: spätere „Danach“-Punkte blasser (i = 1 ist der nächste Schritt)
function MO.FadeAlpha(i)
  return math.max(0.55, math.floor((1 - 0.1 * i) * 100 + 0.5) / 100)
end

-- gezeichnete Ringe je Karte (Weltpunkt + Radius in Pin-Pixeln), damit Linien davor enden
local rings = { world = {}, mini = {} }
local function ringAt(kind, inst, wx, wy)
  local best = 0
  for _, r in ipairs(rings[kind]) do
    if r.inst == inst and math.abs(r.wx - wx) < 1 and math.abs(r.wy - wy) < 1 and r.r > best then best = r.r end
  end
  return best
end

-- Weltkarten-Pins wachsen beim Hineinzoomen (HereBeDragons: 1,0 bis 1,2) und gleichen den Kartenmaßstab aus
local function worldPinScale(wm, canvasScale)
  local zoom = 0
  if wm.GetCanvasZoomPercent then
    local ok, z = pcall(wm.GetCanvasZoomPercent, wm)
    if ok and z then zoom = math.max(0, math.min(1, z)) end
  end
  return (1 + 0.2 * zoom) / canvasScale
end

local LINE_SOFT = 1.6 -- Verhältnis Texturbreite zu deckendem Kern (tools/gen_textures.lua, line.tga)

-- ein Linienstück: dunkle Kante (Unterebene 0) + Farblinie (Unterebene 1); gibt beide Linien zurück
local function drawSeg(kind, anchor, rel, x1, y1, x2, y2, s, thickMul)
  local host = lineHosts[kind]
  local p = linePools[kind]
  for layer = 0, 1 do
    p.used = p.used + 1
    local l = p.items[p.used]
    if not l then
      l = host:CreateLine(nil, "ARTWORK", nil, layer)
      p.items[p.used] = l
    end
    if not l.soft then l:SetTexture(Theme.TEX.line); l.soft = true end
    -- die Textur ist nur in der Mitte deckend (weiche Kanten) → etwas dicker zeichnen
    if layer == 0 then
      l:SetVertexColor(0, 0, 0, 0.28 * s.a)
      l:SetThickness((s.thick + 2) * LINE_SOFT * thickMul)
    else
      l:SetVertexColor(s.r, s.g, s.b, s.a)
      l:SetThickness(s.thick * LINE_SOFT * thickMul)
    end
    l:ClearAllPoints()
    l:SetStartPoint(anchor, rel, x1, y1)
    l:SetEndPoint(anchor, rel, x2, y2)
    l:Show()
  end
  return p.items[p.used - 1], p.items[p.used]
end

-- Fundflecken der Weltkarte: selbst gezeichnet (wie die Linien), damit sie UNTER der Linie liegen
-- (Spieltest: als Karten-Pins lagen sie über der Linie). Ringe/Wegpunkte bleiben Pins darüber.
local blobs = {}
local blobPool = { items = {}, used = 0 }
local function releaseBlobs()
  for i = 1, blobPool.used do blobPool.items[i]:Hide() end
  blobPool.used = 0
end

local function drawBlob(canvas, level, b, x, y, scale)
  blobPool.used = blobPool.used + 1
  local f = blobPool.items[blobPool.used]
  if not f then
    f = CreateFrame("Frame", nil, canvas)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexture(Theme.TEX.dot)
    f:SetScript("OnEnter", showTip)
    f:SetScript("OnLeave", hideTip)
    f:SetScript("OnMouseUp", clickTip)
    f.mapKind = "world"
    blobPool.items[blobPool.used] = f
  end
  f:SetFrameLevel(level)
  f:SetSize(b.size / scale, b.size / scale)
  f.tex:SetVertexColor(b.r, b.g, b.b, b.a)
  f.tip = b.tip
  f:EnableMouse(b.tip ~= nil)
  f:ClearAllPoints()
  f:SetPoint("CENTER", canvas, "TOPLEFT", x, y)
  f:Show()
end

-- Karten: Azeroth-Übersicht (alle Kontinente) und die Kontinentkarten je Instanz (HereBeDragons-IDs)
MO.AZEROTH_MAP = 947
MO.CONTINENT_MAP = { [0] = 1415, [1] = 1414 }

-- Striche entlang einer Linie (Bildschirmkoordinaten): je dash lang, gap Abstand, letztes Stück gekürzt
local MAX_DASHES = 600
function MO.Dashes(x1, y1, x2, y2, dash, gap)
  local out = {}
  local dx, dy = x2 - x1, y2 - y1
  local len = math.sqrt(dx * dx + dy * dy)
  if len <= 0 or dash <= 0 then return out end
  local ux, uy = dx / len, dy / len
  local t = 0
  while t < len and #out < MAX_DASHES do
    local e = math.min(t + dash, len)
    out[#out + 1] = { x1 + ux * t, y1 + uy * t, x1 + ux * e, y1 + uy * e }
    t = t + dash + gap
  end
  return out
end

-- Abschnitt auf dieser Karte zeichnen? Übersicht: alles; Kontinentkarte: ein Ende auf ihr (Spieltest mit
-- OpenMap: beim Zoomen wechselt die Karte zwischen Kalimdor und Azeroth, die Überfahrt nach Booty Bay kam und
-- ging); Zonenkarte: nur, was ganz auf ihrem Kontinent liegt
function MO.VisibleOn(seg, mapInst, azeroth, continent)
  if azeroth then return true end
  local b = seg.instB or seg.inst
  if continent then return seg.inst == mapInst or b == mapInst end
  return seg.inst == mapInst and b == mapInst
end

-- Azeroth-Koordinaten (ax, ay) → Kontinentkarte, deren Rechteck auf der Azeroth-Karte l..r × t..b ist
-- (darf weit außerhalb liegen: der andere Kontinent)
function MO.RectPoint(ax, ay, l, r, t, b)
  if not (ax and ay and l and r and t and b) or r - l <= 0 or b - t <= 0 then return nil end
  return (ax - l) / (r - l), (ay - t) / (b - t)
end

local mapRects = {}
local function rectOnAzeroth(mapID)
  local c = mapRects[mapID]
  if c == nil then
    c = false
    if C_Map and C_Map.GetMapRectOnMap then
      local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, mapID, MO.AZEROTH_MAP)
      if ok and l then c = { l, r, t, b } end
    end
    mapRects[mapID] = c
  end
  return c or nil
end

-- Weltpunkt → Kartenkoordinaten (0–1, darf über den Rand hinaus). mapInst: Kontinent der Karte; liegt der Punkt
-- auf einem anderen (Überfahrt), über die Azeroth-Karte umrechnen
local function toMap(mapID, azeroth, wx, wy, inst, mapInst)
  if azeroth then return HBD:GetAzerothWorldMapCoordinatesFromWorld(wx, wy, inst, true) end
  if mapInst and inst and inst ~= mapInst then
    local rc = rectOnAzeroth(mapID)
    if not rc then return nil end
    local ax, ay = HBD:GetAzerothWorldMapCoordinatesFromWorld(wx, wy, inst, true)
    return MO.RectPoint(ax, ay, rc[1], rc[2], rc[3], rc[4])
  end
  return HBD:GetZoneCoordinatesFromWorld(wx, wy, mapID, true)
end

-- Spielerpfeil auf der offenen Weltkarte in Bildschirmeinheiten { x, y } oder nil (nicht auf dieser Karte)
function MO.PlayerSpot()
  local wm, host = _G.WorldMapFrame, lineHosts.world
  local pl = player()
  if not (wm and wm.GetMapID and host and pl and pl.wx) then return nil end
  local mapID = wm:GetMapID()
  local x, y = toMap(mapID, mapID == MO.AZEROTH_MAP, pl.wx, pl.wy, pl.instance)
  if not (x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return nil end
  local canvas = host:GetParent()
  local es = canvas:GetEffectiveScale()
  return { x = (canvas:GetLeft() + x * canvas:GetWidth()) * es, y = (canvas:GetTop() - y * canvas:GetHeight()) * es }
end

-- Weltkarte: alle Abschnitte auf die gezeigte Karte. Ebenen: Flecken < Linien < Pins (AREA_POI)
local function renderWorld()
  local h = lineHosts.world
  local wm = _G.WorldMapFrame
  releaseLines("world")
  releaseBlobs()
  if not (h and wm and wm:IsShown() and wm.GetMapID and HBD) then return end
  local mapID = wm:GetMapID()
  if not mapID then return end
  local azeroth = mapID == MO.AZEROTH_MAP
  local continent = mapID == MO.CONTINENT_MAP[0] or mapID == MO.CONTINENT_MAP[1]
  local mapInst
  if not azeroth then
    local okI, _, _, inst = pcall(HBD.GetWorldCoordinatesFromZone, HBD, 0.5, 0.5, mapID)
    if not (okI and inst) then return end
    mapInst = inst
  end
  local canvas = h:GetParent()
  local W, H = canvas:GetWidth(), canvas:GetHeight()
  local scale = canvas:GetScale() or 1
  h.lastScale = scale
  local base = canvas:GetFrameLevel() + 1
  local blobLevel = base
  if wm.GetPinFrameLevelsManager then
    local ok, lvl = pcall(function()
      return wm:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_AREA_POI")
    end)
    if ok and lvl then blobLevel = math.max(base, lvl - 2) end
  end
  h:SetFrameLevel(blobLevel + 1)
  for _, b in ipairs(blobs) do
    if not azeroth and b.inst == mapInst then
      local x, y = HBD:GetZoneCoordinatesFromWorld(b.wx, b.wy, mapID, true)
      if x and y and x > -0.05 and x < 1.05 and y > -0.05 and y < 1.05 then
        drawBlob(canvas, blobLevel, b, x * W, -y * H, scale)
      end
    end
  end
  h.live = {}
  local pinScale = worldPinScale(wm, scale)
  local pl = player()
  for _, s in ipairs(segs.world) do
    if MO.VisibleOn(s, mapInst, azeroth, continent) then
      local instB = s.instB or s.inst
      local sx, sy = s.ax, s.ay
      if s.live and pl and pl.instance == s.inst then sx, sy = pl.wx, pl.wy end
      local ax, ay = toMap(mapID, azeroth, sx, sy, s.inst, mapInst)
      local bx, by = toMap(mapID, azeroth, s.bx, s.by, instB, mapInst)
      if ax and ay and bx and by then
        local rb = ringAt("world", instB, s.bx, s.by) * pinScale
        local x1, y1, x2, y2
        if s.live then
          x1, y1, x2, y2 = MO.LiveShorten(ax * W, -ay * H, bx * W, -by * H, rb, scale)
        else
          x1, y1, x2, y2 = MO.Shorten(ax * W, -ay * H, bx * W, -by * H, ringAt("world", s.inst, s.ax, s.ay) * pinScale, rb)
        end
        local edge, line
        if x1 and s.dash then
          -- Schiff, Zeppelin, Tram: gestrichelt (Striche in Bildschirmpunkten, unabhängig vom Zoom)
          for _, d in ipairs(MO.Dashes(x1, y1, x2, y2, 8 / scale, 6 / scale)) do
            drawSeg("world", "TOPLEFT", canvas, d[1], d[2], d[3], d[4], s, 1 / scale)
          end
        elseif x1 then
          edge, line = drawSeg("world", "TOPLEFT", canvas, x1, y1, x2, y2, s, 1 / scale)
        elseif s.live then
          -- noch im Ring: Linie anlegen, aber verstecken; followWorld zeigt sie, sobald man herausläuft
          edge, line = drawSeg("world", "TOPLEFT", canvas, ax * W, -ay * H, bx * W, -by * H, s, 1 / scale)
          edge:Hide(); line:Hide()
        end
        if s.live then
          h.live[#h.live + 1] = { edge, line, mapID = mapID, az = azeroth, inst = s.inst, W = W, H = H,
                                  bx = bx * W, by = -by * H, rb = rb, scale = scale }
        end
      end
    end
  end
  -- für /rui debug: was zuletzt auf welche Karte gezeichnet wurde
  MO.lastRender = { map = mapID, inst = mapInst, W = W, H = H, scale = scale, blobs = blobPool.used,
                    lines = linePools.world.used, level = blobLevel }
end

-- Anfang der Linie ab dem Spieler; nil im Kampf (Position geheim, Geo.PlayerPoint gibt die letzte lesbare):
-- dann fehlt dieses Stück, statt an der Stelle vor dem Kampf festzuhängen (Spieltest, auch ohne OpenMap)
function MO.LiveStart(pl)
  if not pl or pl.stale then return nil end
  return pl
end

-- Weltkarte offen: Anfang der Live-Abschnitte jedes Bild an die Spielerposition setzen
local function followWorld()
  local h = lineHosts.world
  if not (h and h.live and h.live[1]) then return end
  local raw = player()
  if not raw then return end
  local pl = MO.LiveStart(raw)
  local canvas = h:GetParent()
  for _, e in ipairs(h.live) do
    if not pl then
      for k = 1, 2 do if e[k] then e[k]:Hide() end end
    elseif pl.instance == e.inst then
      local x, y = toMap(e.mapID, e.az, pl.wx, pl.wy, pl.instance)
      local x1, y1, x2, y2
      if x and y then x1, y1, x2, y2 = MO.LiveShorten(x * e.W, -y * e.H, e.bx, e.by, e.rb, e.scale) end
      if e[1] then
        for k = 1, 2 do
          e[k]:SetShown(x1 ~= nil)
          if x1 then
            e[k]:SetStartPoint("TOPLEFT", canvas, x1, y1)
            e[k]:SetEndPoint("TOPLEFT", canvas, x2, y2)
          end
        end
      end
    end
  end
end

-- sichtbarer Radius der Minimap in Yards (Werte wie HereBeDragons-Pins)
local MINI_SIZE = {
  indoor = { [0] = 300, 240, 180, 120, 80, 50 },
  outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 6, 200, 133 + 1 / 3 },
}
local function miniRadius()
  if C_Minimap and C_Minimap.GetViewRadius then
    local ok, r = pcall(C_Minimap.GetViewRadius)
    if ok and r then return r end
  end
  local mm = _G.Minimap
  local zoom = mm and mm:GetZoom() or 0
  local indoors = (GetCVar and tonumber(GetCVar("minimapZoom")) == zoom) and "outdoor" or "indoor"
  return (MINI_SIZE[indoors][zoom] or 400) / 2
end

local function targetTip(state)
  local data = { hint = state and state.hint, dist = state and state.dist, eta = state and state.eta,
                 unit = ns.Geo.Unit() }
  -- gleiche Quelle wie der Pfeil: hingeführter Vorschritt, sonst aktiver Schritt
  local QS = ns.QuestService
  local ok, steps = pcall(ns.Adapter.GetActiveSteps, ns.Adapter)
  local nav = ns.Navigator and ns.Navigator:GetState()
  local step = ok and ns.ViewModel.TargetStep(steps, ns.NavGoalStep(nav),
    ns.Adapter:GetCurrentIndex()) or nil
  data.title, data.tasks = ns.ViewModel.TargetInfo(QS and QS.presteps, step)
  local p = state and state.point or {}
  data.text = p.text or p.name
  -- ganzer Weg Etappe für Etappe (ab zwei Abschnitten)
  local deps = ns.Navigator and ns.Navigator.deps
  local okS, speed = pcall(function() return deps and deps.speed and deps.speed() end)
  data.plan = ns.ViewModel.RoutePlan(state and state.route and state.route.legs, ns.Navigator and ns.Navigator.leg or 1,
    okS and speed or nil)
  return { kind = "target", data = data }
end

-- Minimap: auf den Kreis kürzen und projizieren (läuft im OnUpdate, solange es Abschnitte gibt)
local function renderMini()
  releaseLines("mini")
  local mm = _G.Minimap
  if not (lineHosts.mini and mm and segs.mini[1]) then return end
  local pl = player()
  if not pl or pl.stale then return end -- Instanz o. Ä. oder Kampf (Position geheim): keine Linien
  local R = miniRadius()
  local hw, hh = mm:GetWidth() / 2, mm:GetHeight() / 2
  local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
  local facing = rotate and ns.Geo.PlayerFacing() or 0
  for _, s in ipairs(segs.mini) do
    if s.inst == pl.instance then
      local ax, ay = s.ax, s.ay
      if s.live then ax, ay = pl.wx, pl.wy end
      local x1, y1, x2, y2 = ns.Geo.ClipSegment(ax, ay, s.bx, s.by, pl.wx, pl.wy, R * 0.96)
      if x1 then
        local ox1, oy1 = ns.Geo.MinimapOffset(pl.wx, pl.wy, x1, y1, R, hw, hh, rotate, facing)
        local ox2, oy2 = ns.Geo.MinimapOffset(pl.wx, pl.wy, x2, y2, R, hw, hh, rotate, facing)
        -- Live-Abschnitt: erst neben dem Spielerpfeil beginnen (der gehört zur Minimap selbst, Addon-Linien
        -- liegen immer darüber) – wirkt, als liefe die Linie unter dem Pfeil durch
        local ra = s.live and MINI_PLAYER_GAP
          or ((x1 == ax and y1 == ay) and ringAt("mini", s.inst, ax, ay) or 0)
        local rb = (x2 == s.bx and y2 == s.by) and ringAt("mini", s.inst, s.bx, s.by) or 0
        ox1, oy1, ox2, oy2 = MO.Shorten(ox1, oy1, ox2, oy2, ra, rb)
        if ox1 then drawSeg("mini", "CENTER", mm, ox1, oy1, ox2, oy2, s, 1) end
      end
    end
  end
end

-- Karte (Minimap, Weltkarte) wie im letzten Bild? key: Werte, von denen das Bild abhängt (Position, Zoom …).
-- true erst nach zwei gleichen Bildern: HereBeDragons rückt die Punkte im selben Bild noch nach
function MO.SameView(memo, key)
  local last = memo.last
  local same = last ~= nil and #last == #key
  if same then
    for i = 1, #key do
      if last[i] ~= key[i] then same = false break end
    end
  end
  if same then
    memo.stable = memo.stable + 1
  else
    memo.last, memo.stable = { unpack(key) }, 0
  end
  return memo.stable >= 2
end

local miniMemo, miniKey = {}, {}
-- im Stand nichts neu zeichnen (Spieltest Performance: Linien und Punkt-Abblenden liefen jedes Bild)
local function miniViewUnchanged()
  local mm, pl = _G.Minimap, player()
  local k = miniKey
  k[1], k[2], k[3], k[4] = pl and pl.wx or 0, pl and pl.wy or 0, pl and pl.instance or 0, pl and pl.stale or false
  k[5], k[6], k[7] = mm and mm:GetZoom() or 0, mm and mm:GetWidth() or 0, ns.Geo.PlayerFacing() or 0
  k[8], k[9], k[10], k[11] = segs.mini, #segs.mini, #rings.mini, pools.mini.used
  k[12] = GetCVar and GetCVar("rotateMinimap") or "0"
  return MO.SameView(miniMemo, k)
end

local worldMemo, worldKey = {}, {}
-- offene Weltkarte: Entzerren und Live-Linie nur, wenn Ausschnitt, Zoom, Karte, Punkte oder Spieler sich ändern
local function worldViewUnchanged(canvas)
  local pl, wm = player(), _G.WorldMapFrame
  local k = worldKey
  k[1], k[2], k[3] = pl and pl.wx or 0, pl and pl.wy or 0, pl and pl.instance or 0
  k[4], k[5], k[6], k[7] = canvas:GetScale(), canvas:GetLeft() or 0, canvas:GetTop() or 0, canvas:GetWidth()
  k[8], k[9], k[10] = pools.world.used, segs.world, #segs.world
  k[11] = wm and wm.GetMapID and wm:GetMapID() or 0
  return MO.SameView(worldMemo, k)
end

local function release(kind)
  local p = pools[kind]
  for i = 1, p.used do p.items[i]:Hide() end
  p.used = 0
  segs[kind] = {}
  rings[kind] = {}
  releaseLines(kind)
  if kind == "world" then blobs = {}; releaseBlobs() end
  if kind == "world" then Pins:RemoveAllWorldMapIcons(MO.world) else Pins:RemoveAllMinimapIcons(MO.mini) end
end

local function color(token, alpha)
  local r, g, b = Theme.RGBA(token)
  return r, g, b, alpha
end

local SHOW = function() return _G.HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2 end
-- Route-Ringe (Umstiege, Ziel) auch auf der Azeroth-Übersicht
local continentName = ns.Text.MapName
local SHOW_WORLD = function() return _G.HBD_PINS_WORLDMAP_SHOW_WORLD or 3 end

local function worldPin(texPath, size, token, alpha, instance, wx, wy, tip, show)
  local r, g, b, a = color(token, alpha)
  local f = acquire("world", texPath, size, r, g, b, a, tip)
  Pins:AddWorldMapIconWorld(MO.world, f, instance, wx, wy, show or SHOW())
  if texPath == Theme.TEX.circle then
    f.crispSize = size
    f.dotPrio = 2
    crispCircles(f)
  elseif texPath == Theme.TEX.ring then
    f.dotPrio = 3 -- Ringe weichen nummerierten Punkten (deren Nummern dürfen nie verschwinden)
  end
  if texPath == Theme.TEX.ring then
    MO.ringFrame = f
    local list = rings.world
    list[#list + 1] = { inst = instance, wx = wx, wy = wy, r = MO.RingRadius(size) }
  end
  return f
end

-- Schritt unter „Danach“ als eigener Kreis (Spieltest: der blasse Punkt war kaum zu sehen und zu treffen;
-- dunkle Münze mit Ring wirkte unruhig): goldene Scheibe mit dunkler Nummer wie der „Weiter“-Knopf,
-- schmaler dunkler Rand (der Pin selbst) hebt sie von der Karte ab
-- Nummer setzen (nil: Punkt ohne Zahl)
-- zusammengelegter Punkt (Spieltest: „86+“ sah in der Scheibe nicht gut aus): Nummer allein, dahinter schaut
-- oben rechts eine zweite Scheibe hervor wie ein Münzstapel; snapDot setzt sie auf ganze Pixel
function setStack(f, on)
  local rim, back = rawget(f, "stackRim"), rawget(f, "stackDisc")
  if on and not rim then
    rim = f:CreateTexture(nil, "ARTWORK", nil, 1)
    back = f:CreateTexture(nil, "ARTWORK", nil, 2)
    f.stackRim, f.stackDisc = rim, back
  end
  f.stacked = on or nil
  f.snapKey = nil
  if not rim then return end
  if on then
    rim:SetTexture(Theme.TEX.circle); back:SetTexture(Theme.TEX.circle)
    rim:SetVertexColor(color("bg", 0.75))
    back:SetVertexColor(Theme.RGBA("gold", 0.6))
    local n, size = 3, rawget(f, "crispSize") or MO.NEXT_BADGE
    local dx, dy = (rawget(f, "shiftX") or 0) + n, (rawget(f, "shiftY") or 0) + n
    rim:ClearAllPoints(); rim:SetPoint("CENTER", f, "CENTER", dx, dy); rim:SetSize(size, size)
    back:ClearAllPoints(); back:SetPoint("CENTER", f, "CENTER", dx, dy); back:SetSize(size - 3, size - 3)
    crispCircles(f)
  end
  rim:SetShown(on); back:SetShown(on)
end

function setBadgeLabel(f, label)
  local t = rawget(f, "badgeText")
  if not label then
    if t then t:Hide() end
    f.badgeLabel = nil
    return
  end
  if not t then
    t = f:CreateFontString(nil, "OVERLAY", nil, 3)
    t:SetPoint("CENTER", f, "CENTER", rawget(f, "shiftX") or 0, rawget(f, "shiftY") or 0)
    f.badgeText = t
  end
  -- Größe passend zur Scheibe in ganzen Pixeln (crispCircles); Rückfall ohne Skala
  f.badgeLabel = label
  t:SetFont(Theme.FONT.bold, MO.BadgeFontPx(label, MO.NEXT_BADGE - 3), "")
  t:SetTextColor(Theme.RGBA("onGold"))
  t:SetText(label)
  t:Show()
  crispCircles(f)
  f.snapKey = nil
end

local function stepBadge(f, nums, numbers)
  local disc = rawget(f, "badgeDisc")
  if not disc then
    disc = f:CreateTexture(nil, "OVERLAY", nil, 2)
    disc:SetPoint("TOPLEFT", f, "TOPLEFT", 1.5, -1.5)
    disc:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1.5, 1.5)
    disc:SetTexture(Theme.TEX.circle) -- Rückfall; crispCircles setzt die passende Größe
    f.badgeDisc = disc
  end
  crispCircles(f)
  disc:SetVertexColor(Theme.RGBA("gold", 0.9))
  disc:Show()
  -- Schritt dieses Punkts (Reihenfolge, wenn MO.Layout berührende Punkte nebeneinander stellt)
  f.badgeNums = nums
  f.baseLabel = MO.PinNumber(nums and nums[1], numbers)
  setBadgeLabel(f, f.baseLabel)
end

-- Kreis samt Nummer und Mausfläche um dx, dy Einheiten versetzen (nebeneinander, MO.Layout); der Pin selbst bleibt
-- am Weltpunkt
function MO.ShiftPin(f, dx, dy)
  dy = dy or 0
  f.shiftX, f.shiftY = dx, dy
  f.tex:ClearAllPoints()
  f.tex:SetPoint("TOPLEFT", f, "TOPLEFT", dx, dy)
  f.tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", dx, dy)
  local disc, t = rawget(f, "badgeDisc"), rawget(f, "badgeText")
  if disc then
    disc:ClearAllPoints()
    disc:SetPoint("TOPLEFT", f, "TOPLEFT", 1.5 + dx, -1.5 + dy)
    disc:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1.5 + dx, 1.5 + dy)
  end
  if t then
    t:ClearAllPoints()
    t:SetPoint("CENTER", f, "CENTER", dx, dy)
  end
  if rawget(f, "stacked") then setStack(f, true) end
  f.snapKey = nil
  -- Mausfläche mitnehmen (Abstände: links, rechts, oben, unten)
  if f.SetHitRectInsets then f:SetHitRectInsets(dx, -dx, -dy, dy) end
end

-- Ebenen auf der Minimap: Flecken (+1) < Linien (+2) < Ringe/Punkte (+5)
local function miniPin(texPath, size, token, alpha, instance, wx, wy, floatOnEdge, tip, under)
  local r, g, b, a = color(token, alpha)
  local f = acquire("mini", texPath, size, r, g, b, a, tip)
  Pins:AddMinimapIconWorld(MO.mini, f, instance, wx, wy, floatOnEdge and true or false)
  if texPath == Theme.TEX.ring then
    local list = rings.mini
    list[#list + 1] = { inst = instance, wx = wx, wy = wy, r = MO.RingRadius(size) }
  end
  if _G.Minimap then f:SetFrameLevel(_G.Minimap:GetFrameLevel() + (under and 1 or 5)) end
end

-- Linienstück A→B (Weltkoordinaten) für Welt- oder Minimap merken; false ohne Linien-API
-- live: beginnt beim Spieler und folgt ihm beim Zeichnen (nicht erst beim nächsten Neuaufbau)
-- dash: gestrichelt (Schiff, Zeppelin, Tram); instB: Instanz des Endpunkts (über Kontinente → nur Übersicht)
local function routeLine(kind, inst, ax, ay, bx, by, token, alpha, thick, live, dash, instB)
  if not lineHost(kind) or (kind == "world" and MO.worldPinsOnly) then return false end
  local r, g, b = Theme.RGBA(token)
  local list = segs[kind]
  list[#list + 1] = { inst = inst, ax = ax, ay = ay, bx = bx, by = by, r = r, g = g, b = b, a = alpha, thick = thick,
                      live = live, dash = dash, instB = instB, token = token }
  return true
end

-- Portal = Sprung: keine Linie dazwischen, nur Ein- und Ausgang als Ringe
local NO_LINE = { portal = true, hearth = true }

-- noch offene Abschnitte der Route als Liste {from, to, kind}; der erste beginnt beim Spieler (from)
local function routeLegs(state, from)
  local legs = {}
  -- im Flug: Flugstrecke bis zum Landeplatz (ohne Ring am Spieler), von dort zu Fuß zum Ziel
  local t = state and state.status == "taxi" and state.point
  if t and t.wx and from then
    local land = state.landing
    if land and land.wx then
      legs[1] = { from = from, to = land, kind = "fly", fromPlayer = true, live = true }
      -- ab dem Landeplatz der geplante Weg (Schiff, Portal, weiterer Flug …), sonst zu Fuß zum Ziel
      local cur = land
      for _, leg in ipairs(state.after or { { from = land, to = t, kind = "walk" } }) do
        if leg.to and leg.to.wx then
          legs[#legs + 1] = { from = (leg.kind == "walk") and cur or (leg.from or cur), to = leg.to, kind = leg.kind }
          cur = leg.to
        end
      end
    end
    -- Landeplatz unbekannt (Reload im Flug): keine Linie – gerade vom Flugzeug zum Ziel fliegt man nicht
    return legs
  end
  local r = state and state.route
  if not (r and from) then return legs end
  local first = ns.Navigator.leg or 1
  -- Ruhestein statt Boot: die Linie zeigt den normalen Weg (Spieltest: falls man den Ruhestein nicht nutzt);
  -- er wird bei jeder Neuplanung ab der aktuellen Position neu bestimmt
  if r.alt and r.alt.legs then r, first = r.alt, 1 end
  local cur = from
  for i = first, #(r.legs or {}) do
    local leg = r.legs[i]
    local to = leg.to
    if to and to.wx then
      local start = (leg.kind == "walk") and cur or (leg.from or cur)
      legs[#legs + 1] = { from = start, to = to, kind = leg.kind, live = (start == from) or nil }
      cur = to
    end
  end
  return legs
end

MO.RouteLegs = routeLegs

-- Tooltips der Ringe an einem Umstieg: Abfahrt (über Kontinente mit Kartenwechsel per Klick) und Ankunft.
-- Ruhestein: keine Ankunft „aus …“ (Start ist der Spieler, kein Ort) und kein Kartenwechsel.
function MO.StopTips(leg, fromInst, toInst)
  local tip = { kind = leg.kind, data = { from = leg.from, to = leg.to } }
  if toInst == fromInst or leg.kind == "hearth" then return tip, nil end
  tip.mapId = MO.CONTINENT_MAP[toInst]
  tip.data.next = continentName(tip.mapId)
  return tip, { kind = "arrival", data = { by = leg.kind, from = leg.from } }
end

-- Linienstücke der Route: je Abschnitt mit Linie (nicht Portal/Ruhestein) Start, Ende, beide Instanzen,
-- Reiseart; Schiff/Zeppelin/Tram gestrichelt
local DASHED = { ship = true, zeppelin = true, tram = true }
function MO.LegSegments(legs)
  local out = {}
  for _, leg in ipairs(legs or {}) do
    local a, b = leg.from, leg.to
    if not NO_LINE[leg.kind] and a and b and a.wx and b.wx then
      out[#out + 1] = { ax = a.wx, ay = a.wy, bx = b.wx, by = b.wy, inst = a.instance, instB = b.instance or a.instance,
                        kind = leg.kind, dash = DASHED[leg.kind] or nil, live = leg.live }
    end
  end
  return out
end

-- Punkte von a nach b im Abstand spacing, höchstens maxDots (dann weiter auseinander)
local function dotsBetween(a, b, spacing, maxDots)
  local len = ns.Geo.Distance(a.wx, a.wy, b.wx, b.wy)
  if maxDots and len / spacing > maxDots then spacing = len / maxDots end
  return ns.Geo.Dots(a.wx, a.wy, b.wx, b.wy, spacing)
end

-- Welche Wegpunkte tragen die Schrittnummer? Wie bei RestedXP jeder Fundort eines Schritts (Nutzer: „kann an X
-- Orten erscheinen, sie sind auf deiner Karte markiert“). Ein Rundgang (RestedXP `#loop`) nur einmal (Spieltest:
-- eine Runde mit vielen Wegpunkten zeigte zweimal „40“); trägt das Linienziel sie dort schon (targetStep), keiner.
-- Die übrigen: kleine Punkte ohne Zahl. wps wie Adapter:GetMapWaypoints → { [i] = true }
function MO.NumberedWaypoints(wps, targetStep)
  local out, done = {}, {}
  if targetStep then done[targetStep] = true end
  for i, w in ipairs(wps or {}) do
    local si = w.stepIndex
    if si and w.active and not w.isTarget and not (w.loop and done[si]) then
      done[si] = true
      out[i] = true
    end
  end
  return out
end

-- Linie als Kartenpunkte (OpenMap im Kampf, keine Linien-API): der Weg ab dem Spieler beginnt an seiner
-- Position. Im Kampf ist sie geheim (Geo.PlayerPoint: letzte lesbare) – dann fehlt dieser Abschnitt, bis
-- der Kampf endet (Spieltest: die Punkte begannen an der Stelle vor dem Kampf und lagen über dem Spieler)
function MO.FallbackDots(sg, pl, spacing, maxDots)
  local ax, ay = sg.ax, sg.ay
  if sg.live then
    if pl and pl.stale then return {} end
    if pl and pl.wx and pl.instance == sg.inst then ax, ay = pl.wx, pl.wy end
  end
  return dotsBetween({ wx = ax, wy = ay }, { wx = sg.bx, wy = sg.by }, spacing or 25, maxDots or WORLD_MAX_DOTS)
end

-- Fundgebiete der aktiven Aufgaben (Weltkoordinaten), gecacht bis zum nächsten Refresh
function MO:CollectAreas()
  local out = {}
  if not (ns.db.nav.areas and ns.QuestieData and ns.QuestieData:IsAvailable()) then return out end
  -- Fundorte kommen je Quest (Questie): je Quest eine Farbe und jeder Fleck nur einmal; das Tooltip
  -- nennt alle offenen Aufgaben dieser Quest (Spieltest: zwei Ziele unterscheiden)
  local byQuest, count = {}, 0
  local steps = ns.Adapter:GetActiveSteps()
  local colors = ns.ViewModel.QuestColors(steps) -- dieselben Farben wie im Fenster („Nebenbei“)
  -- nicht nur die Zone des Spielers: auch die Zonen der aktiven Schritte (Spieltest: Alterac-Quests
  -- fehlten auf der Karte, solange man in Hillsbrad stand)
  local maps = ns.ViewModel.AreaMaps(HBD:GetPlayerZone(), steps)
  for _, step in ipairs(steps) do
    for _, task in ipairs(step.tasks) do
      if not (task.completed or task.skipped) and task.questId then
        local q = byQuest[task.questId]
        if not q then
          local found = {}
          for _, mapID in ipairs(maps) do
            for _, p in ipairs(ns.QuestieData:GetAreaPoints(task, mapID)) do
              local wx, wy, inst = HBD:GetWorldCoordinatesFromZone(p.x, p.y, mapID)
              if wx then found[#found + 1] = { wx = wx, wy = wy, instance = inst } end
            end
          end
          if #found > 0 then
            count = count + 1
            q = { color = colors[task.questId] or ns.ViewModel.AreaColor(count), tasks = {}, step = step.index,
                  questId = task.questId }
            byQuest[task.questId] = q
            for _, w in ipairs(found) do
              out[#out + 1] = { wx = w.wx, wy = w.wy, instance = w.instance, x = w.wx, y = w.wy, color = q.color,
                                tasks = q.tasks, step = q.step, questId = q.questId }
            end
          end
        end
        if q and ns.QuestieData:IsAreaTask(task) then
          q.tasks[#q.tasks + 1] = { text = task.text, kind = task.icon or task.kind, color = q.color }
        end
      end
    end
  end
  return out
end

-- Pfeilziel ohne RestedXP-Ziel: nächster Fundort
function MO:GetAreaTarget()
  local pl = HBD and player()
  if not (pl and self.areas and #self.areas > 0) then return nil end
  local best = ns.Geo.Nearest(self.areas, pl.wx, pl.wy)
  if best and best.instance == pl.instance then
    return { wx = best.wx, wy = best.wy, instance = best.instance, radius = 30 }
  end
end

-- Steht der Spieler im Questgebiet des Pfeilziel-Schritts? Dann gilt das Ziel als erreicht
-- (Spieltest: zwischen den Gegnern zeigte die Linie zum festen Guide-Punkt). Nur Fundorte der
-- offenen Töte-/Sammel-Aufgaben genau dieses Schritts zählen.
local AREA_ARRIVE = 70 -- Yards
function MO:InTargetArea(pl, target)
  if not (target and target.stepIndex and self.areas and #self.areas > 0) then return false end
  if self.qsStep ~= target.stepIndex or self.qsAreas ~= self.areas then
    local set = {}
    local step = ns.Adapter:GetStepAt(target.stepIndex)
    for _, t in ipairs(step and step.tasks or {}) do
      if t.questId and not (t.completed or t.skipped) and ns.QuestieData:IsAreaTask(t) then set[t.questId] = true end
    end
    self.qsStep, self.qsAreas, self.questSet = target.stepIndex, self.areas, set
  end
  return ns.ViewModel.InQuestArea(self.areas, self.questSet, pl, AREA_ARRIVE)
end

-- Anfang der Guide-Kette: das Ziel des Schritts (Spieltest Booty Bay → Nesingwary: mit Flug zeigt der Pfeil auf
-- den Flugmeister, die Kette begann dort und zog eine Linie quer übers Schlingendorntal)
function MO.ChainStart(state)
  return state and (state.goal or state.point) or nil
end

-- Guide-Kette (.goto-Zwischenpunkte nach dem Ziel): Linie vom Ziel durch alle Punkte, Farbe „zu Fuß“
local function chainLines(kind, state)
  local chain = state and state.chain
  local prev = MO.ChainStart(state)
  if not (chain and prev and prev.wx) then return end
  local token = Theme.TravelColor("walk")
  for _, p in ipairs(chain) do
    if not routeLine(kind, p.instance, prev.wx, prev.wy, p.wx, p.wy, token, 0.8, kind == "mini" and 2 or 2.5) then
      for _, d in ipairs(dotsBetween(prev, p, kind == "mini" and MINI_SPACING or 25, kind == "mini" and 200 or WORLD_MAX_DOTS)) do
        if kind == "mini" then miniPin(Theme.TEX.dot, 6, token, 0.8, p.instance, d.x, d.y)
        else worldPin(Theme.TEX.dot, 9, token, 0.8, p.instance, d.x, d.y) end
      end
    end
    prev = p
  end
end

-- Signatur dessen, was die Weltkarte zeigt: nur bei Änderung neu aufbauen
-- (TASKS_UPDATED kommt von RestedXP etwa alle 2 s, Anti-Ziel Ruckler).
local function worldSignature(state)
  local parts = { tostring(ns.NavShown()), tostring(ns.AreasShown()), tostring(ns.db.nav.mapLine), tostring(ns.db.nav.areas),
    state and state.status or "", tostring(HBD:GetPlayerZone()),
    tostring(ns.db.window and ns.db.window.stepNumbers ~= false), tostring(ns.db.nav.nextPins ~= false),
    tostring(ns.db.window and ns.db.window.nextCount), tostring(ns.Adapter:GetCurrentIndex()),
    tostring(ns.GuideWindow and ns.GuideWindow.previewIndex) }
  local p = state and state.point
  if p and p.wx then parts[#parts + 1] = string.format("%.0f:%.0f", p.wx, p.wy) end
  local r = state and state.route
  if r then parts[#parts + 1] = r.mode .. #(r.legs or {}) .. ":" .. tostring(ns.Navigator.leg or 1) end
  if r and r.alt then -- Ruhestein statt Boot: neu zeichnen, wenn sich der Weg zum Boot ändert
    for _, l in ipairs(r.alt.legs or {}) do
      local t = l.to
      parts[#parts + 1] = (l.kind or "") .. (t and t.wx and string.format("%.0f:%.0f", t.wx, t.wy) or "")
    end
  end
  local land = state and state.landing
  if land and land.wx then parts[#parts + 1] = string.format("l%.0f:%.0f", land.wx, land.wy) end
  -- im Flug beginnt die Linie beim Spieler: bei offener Karte alle 100 yd nachziehen; als Kartenpunkte
  -- (MO.FallbackDots) alle 20 yd. Kampfbeginn/-ende (Position geheim/lesbar) zeichnet neu.
  local pl = player()
  if pl and pl.stale then
    parts[#parts + 1] = "stale"
  elseif pl and state and state.status == "taxi" then
    parts[#parts + 1] = string.format("t%.0f:%.0f", pl.wx / 100, pl.wy / 100)
  elseif pl and MO.worldPinsOnly then
    parts[#parts + 1] = string.format("p%.0f:%.0f", pl.wx / 20, pl.wy / 20)
  end
  for _, c in ipairs(state and state.chain or {}) do parts[#parts + 1] = string.format("c%.0f:%.0f", c.wx, c.wy) end
  for _, step in ipairs(ns.Adapter:GetActiveSteps()) do
    parts[#parts + 1] = tostring(step.index)
    for _, t in ipairs(step.tasks) do parts[#parts + 1] = (t.completed or t.skipped) and "1" or "0" end
  end
  for _, w in ipairs(ns.Adapter:GetMapWaypoints()) do
    parts[#parts + 1] = string.format("%.0f:%.0f", w.wx, w.wy)
  end
  if ns.Patrol then parts[#parts + 1] = "p" .. ns.Patrol:Signature() end
  return table.concat(parts, "|")
end

-- Zeichnen im Takt: Fehler nicht still schlucken, sondern für /rui debug merken (einmal je Text)
function MO.Draw(fn)
  local ok, err = pcall(fn)
  if not ok then MO.drawError, MO.drawErrorAt = tostring(err), GetTime and GetTime() or 0 end
  return ok
end

-- /rui debug: was die Karten gerade zeichnen (Fehlersuche „im Kampf nichts auf der Karte“)
function MO:DebugInfo()
  local now = GetTime and GetTime() or 0
  local function ago(t) return t and string.format("%.0fs", now - t) or "-" end
  local wm = _G.WorldMapFrame
  local inCombat = InCombatLockdown and InCombatLockdown() or false
  return string.format("overlay combat=%s shown=%s disabled=%s pinsOnly=%s map=%s segs=%d/%d lines=%d/%d pins=%d/%d "
    .. "rings=%d/%d world=%s mini=%s drawErr=%s (%s)",
    tostring(inCombat), tostring(ns.NavShown()), tostring(self.disabled or false), tostring(self.worldPinsOnly or false),
    tostring(wm and wm:IsShown() or false), #segs.world, #segs.mini, linePools.world.used, linePools.mini.used,
    pools.world.used, pools.mini.used, #rings.world, #rings.mini, ago(self.worldAt), ago(self.miniAt),
    tostring(self.drawError or "none"), ago(self.drawErrorAt))
end

-- /rui debug: jede Linie der Weltkarte als Farbe(* ab Spieler, ~ gestrichelt)(Anfang>Ende)
function MO.SegsText(list)
  local parts = {}
  for _, s in ipairs(list or {}) do
    parts[#parts + 1] = string.format("%s%s(%.0f,%.0f>%.0f,%.0f)", tostring(s.token), s.live and "*" or (s.dash and "~" or ""),
      s.ax or 0, s.ay or 0, s.bx or 0, s.by or 0)
  end
  return "segs world " .. (#parts > 0 and table.concat(parts, " ") or "-")
end
function MO:DebugSegs() return MO.SegsText(segs.world) end

-- /rui debug, zweite Zeile: sind die gezeichneten Teile sichtbar und wo liegen sie?
local function vis(f)
  if not f then return "nil" end
  local a = f.GetEffectiveAlpha and f:GetEffectiveAlpha()
  return string.format("%s/%s a=%s lvl=%s", tostring(f:IsShown()), tostring(f:IsVisible()),
    a and string.format("%.2f", a) or "-", tostring(f.GetFrameLevel and f:GetFrameLevel() or "-"))
end
local function pos(f)
  if not (f and f.GetCenter) then return "-" end
  local x, y = f:GetCenter()
  return x and string.format("%.0f,%.0f", x, y) or "none"
end
-- /rui debug, dritte Zeile: jeder nummerierte Punkt (Herkunft, Nummer, Vorrang) und woraus er entstand
function MO:DebugPins()
  local parts = {}
  local p = pools.world
  for i = 1, p.used do
    local f = p.items[i]
    local nums = f and rawget(f, "badgeNums")
    if nums then
      parts[#parts + 1] = string.format("%s:%s/%s%s", tostring(rawget(f, "src")), tostring(nums[1]),
        tostring(rawget(f, "dotPrio")), rawget(f, "cluttered") and "(versteckt)" or "")
    end
  end
  local wps = {}
  for _, w in ipairs(ns.Adapter:GetMapWaypoints()) do
    wps[#wps + 1] = string.format("%s%s%s%s", tostring(w.stepIndex), w.active and "a" or "", w.isTarget and "T" or "",
      w.loop and "L" or "")
  end
  local okS, st = pcall(ns.Navigator.GetState, ns.Navigator)
  local pt = okS and st and (st.goal or st.point)
  return string.format("pins cur=%s preview=%s target=%s | %s | wps %s", tostring(ns.Adapter:GetCurrentIndex()),
    tostring(ns.GuideWindow and ns.GuideWindow.previewIndex), tostring(pt and pt.stepIndex),
    table.concat(parts, " "), table.concat(wps, " "))
end

function MO:DebugDetail()
  local r = self.lastRender or {}
  local h = lineHosts.world
  local line = linePools.world.items[1]
  local lineInfo = "-"
  if line and linePools.world.used > 0 then
    local _, _, sx, sy = line:GetStartPoint()
    local _, _, ex, ey = line:GetEndPoint()
    lineInfo = string.format("%s/%s %s,%s>%s,%s", tostring(line:IsShown()), tostring(line:IsVisible()),
      tostring(sx and math.floor(sx)), tostring(sy and math.floor(sy)), tostring(ex and math.floor(ex)),
      tostring(ey and math.floor(ey)))
  end
  local blob = blobPool.used > 0 and blobPool.items[1] or nil
  local ring = self.ringFrame
  local wm = _G.WorldMapFrame
  local canvas = h and h:GetParent()
  return string.format("overlay2 areas=%d blobs=%d render map=%s inst=%s size=%sx%s scale=%s | host %s | line1 %s"
    .. " | blob1 %s @%s | ring %s @%s pin %s | canvas %s @%s | wmLevel=%s strata=%s",
    #(self.areas or {}), #blobs, tostring(r.map), tostring(r.inst), tostring(r.W and math.floor(r.W)),
    tostring(r.H and math.floor(r.H)), r.scale and string.format("%.2f", r.scale) or "-", vis(h), lineInfo,
    vis(blob), pos(blob), vis(ring), pos(ring), vis(ring and ring:GetParent()), vis(canvas), pos(canvas),
    tostring(wm and wm:GetFrameLevel()), tostring(wm and wm:GetFrameStrata()))
end

-- Weltkarte, Teil für Teil (Reihenfolge wie gezeichnet) -----------------------------------------------------

-- Schritte unter „Danach“: eigener Kreis mit Nummer, Tooltip beim Überfahren, Klick → Vorschau.
-- Vorschau im Fenster (Spieltest: erledigte Schritte ließen sich nicht mehr prüfen): Punkte des angezeigten
-- Schritts und der danach, wie im Fenster; Pfeil und Linie bleiben beim aktuellen Schritt. → Punkte (badges)
local function drawUpcoming(db)
  local numbers = ns.db.window.stepNumbers ~= false
  local n = ns.db.window.nextCount or ns.ViewModel.MAX_NEXT
  local preview = ns.GuideWindow and ns.GuideWindow.previewIndex
  local okU, upcoming
  if preview and ns.Adapter.GetStepsFrom then
    okU, upcoming = pcall(ns.Adapter.GetStepsFrom, ns.Adapter, preview - 1, n + 1)
  else
    okU, upcoming = pcall(ns.Adapter.GetUpcomingSteps, ns.Adapter, ns.Adapter:GetCurrentIndex() or 0, n)
  end
  local toWorld = function(mapID, x, y) return HBD:GetWorldCoordinatesFromZone(x, y, mapID) end
  local badges = MO.UpcomingPins(okU and upcoming or {}, toWorld, db.nextPins ~= false, numbers)
  for i, p in ipairs(badges) do
    local tip = { step = p.step }
    local s = p.stepData
    tip.fn = function()
      local title, tasks = ns.ViewModel.TargetInfo(nil, s)
      return { kind = "waypoint", step = p.step, data = { title = title, tasks = tasks } }
    end
    -- Spieltest: herausgezoomt verschwanden die Schritte, nur das Linienziel (SHOW_WORLD) blieb
    local f = worldPin(Theme.TEX.circle, MO.NEXT_BADGE, "bg", 0.75, p.instance, p.wx, p.wy, tip, SHOW_WORLD())
    p.frame = f
    f.baseAlpha = MO.FadeAlpha(i)
    f:SetAlpha(f.baseAlpha)
    stepBadge(f, { p.step }, numbers)
    f.src = "next"
  end
  return badges
end

-- Wegpunkte: Nummer je Schritt („2 von 3“), Inhalt des Schritts erst beim Darüberfahren
local function drawWaypoints(state)
  local wps = ns.Adapter:GetMapWaypoints()
  local total, seen = {}, {}
  local numbered = MO.NumberedWaypoints(wps, ns.NavGoalStep(state))
  for _, w in ipairs(wps) do
    if w.stepIndex then total[w.stepIndex] = (total[w.stepIndex] or 0) + 1 end
  end
  for k, w in ipairs(wps) do
    local si = w.stepIndex
    if si then seen[si] = (seen[si] or 0) + 1 end
    if w.active and not w.isTarget then
      local n, text = si and seen[si], w.text
      local tip = { step = si }
      tip.fn = function()
        local step = si and ns.Adapter:GetStepAt(si)
        local title, tasks = ns.ViewModel.TargetInfo(nil, step)
        return { kind = "waypoint", step = si,
                 data = { text = text, title = title, tasks = tasks, n = n, total = si and total[si] } }
      end
      -- wie die „Danach“-Kreise (Spieltest: kleiner Punkt mit Nummer daneben, ohne Tooltip auf der Nummer)
      -- weitere Wegpunkte desselben Schritts: kleine Münze ohne Zahl (Tooltip: „2 von 11“)
      local own = numbered[k] or si == nil
      local f = worldPin(Theme.TEX.circle, own and MO.NEXT_BADGE or MO.NEXT_BADGE / 2, "bg", 0.75, w.instance, w.wx, w.wy,
        tip, SHOW_WORLD())
      f.dotPrio = own and 1 or 2
      stepBadge(f, { si }, own and ns.db.window.stepNumbers ~= false and si ~= nil)
      f.src = own and "wp" or "wp-small"
    end
  end
end

-- Questgebiete: eigene Flecken auf der Kartenfläche, sonst (Fläche ausgeblendet) als Kartenpunkte
local function drawAreas(areas, ownBlobs)
  for _, a in ipairs(areas) do
    local tip = { kind = "area", data = { tasks = a.tasks }, step = a.step }
    if ownBlobs then
      local r, g, b = Theme.RGBA(a.color or "areaRed")
      blobs[#blobs + 1] = { inst = a.instance, wx = a.wx, wy = a.wy, size = 36, r = r, g = g, b = b, a = 0.45, tip = tip }
    else
      worldPin(Theme.TEX.dot, 36, a.color or "areaRed", 0.45, a.instance, a.wx, a.wy, tip)
    end
  end
end

-- Pfadlinien aus dem Guide (RestedXP): goldene Linie, ohne Linien-API goldene Punkte
local function drawPathLines()
  for _, line in ipairs(ns.Adapter:GetPathLines()) do
    local prev
    for _, p in ipairs(line.points) do
      local wx, wy, inst = HBD:GetWorldCoordinatesFromZone(p.x, p.y, line.zone)
      if wx then
        local cur = { wx = wx, wy = wy, instance = inst }
        if prev and prev.instance == inst
           and not routeLine("world", inst, prev.wx, prev.wy, cur.wx, cur.wy, "gold", 0.55, 2) then
          for _, d in ipairs(dotsBetween(prev, cur, 20, 80)) do
            worldPin(Theme.TEX.dot, 8, "gold", 0.45, inst, d.x, d.y)
          end
        end
        prev = cur
      end
    end
  end
end

-- Unsere Route: dünne Linie je Abschnitt, gefärbt nach Reiseart, Verkehrsmittel gestrichelt; auch über
-- Kontinente (dann nur auf der Azeroth-Übersicht). Rückfall ohne Linien-API: Punkte auf der eigenen Karte.
local function drawRoute(state)
  local pl = player()
  local rlegs = routeLegs(state, pl)
  for _, sg in ipairs(MO.LegSegments(rlegs)) do
    local token = Theme.TravelColor(sg.kind)
    if not routeLine("world", sg.inst, sg.ax, sg.ay, sg.bx, sg.by, token, 0.95, 2.5, sg.live, sg.dash, sg.instB)
       and sg.inst == sg.instB then
      for _, d in ipairs(MO.FallbackDots(sg, pl)) do
        worldPin(Theme.TEX.dot, 9, token, 0.85, sg.inst, d.x, d.y)
      end
    end
  end
  for _, leg in ipairs(rlegs) do
    if leg.kind ~= "walk" then
      -- Flugmeister und Anlegestellen als kleine Ringe in der Farbe der Reiseart
      local token = Theme.TravelColor(leg.kind)
      local fromInst = leg.from.instance or pl.instance
      local toInst = leg.to.instance or fromInst
      -- über Kontinente: Abfahrt nennt den Kontinent drüben (Klick öffnet dessen Karte), Ankunft die Herkunft
      local tip, arrival = MO.StopTips(leg, fromInst, toInst)
      if not leg.fromPlayer and leg.kind ~= "hearth" then
        worldPin(Theme.TEX.ring, 12, token, 1, fromInst, leg.from.wx, leg.from.wy, tip, SHOW_WORLD())
      end
      worldPin(Theme.TEX.ring, 12, token, 1, toInst, leg.to.wx, leg.to.wy, arrival, SHOW_WORLD())
    end
  end
end

-- Laufwege herumlaufender NPCs (Händler bei „Hin“, NPCs der aktiven Schritte): gepunktet in Gold
local function drawPatrols()
  for _, r in ipairs(ns.Patrol:All()) do
    for _, sg in ipairs(ns.Patrol.Segments(r)) do
      if not routeLine("world", sg.inst, sg.ax, sg.ay, sg.bx, sg.by, "gold", 0.75, 2, false, true) then
        for _, d in ipairs(dotsBetween({ wx = sg.ax, wy = sg.ay }, { wx = sg.bx, wy = sg.by }, 20, 60)) do
          worldPin(Theme.TEX.dot, 6, "gold", 0.6, sg.inst, d.x, d.y)
        end
      end
    end
  end
end

-- Kettenpunkte: kleine Ringe, der letzte (Ende des Wegs) etwas größer
local function drawChainRings(state)
  local chain = state and state.chain or {}
  for i, c in ipairs(chain) do
    worldPin(Theme.TEX.ring, i == #chain and 15 or 11, "gold", 0.9, c.instance, c.wx, c.wy)
  end
end

-- Linie endet am Rand des Punkts statt in der Zahl
local function ringAroundBadge(p)
  local list = rings.world
  list[#list + 1] = { inst = p.instance, wx = p.wx, wy = p.wy, r = MO.NEXT_BADGE / 2 }
end

-- Ziel des Pfeils
local function drawTarget(state, badges)
  local p = state and state.point
  if not (p and p.wx) then return end
  local hit = MO.BadgeAt(badges, p)
  if p.stepIndex then
    -- Ziel mit Schrittnummer: selbst ein nummerierter Punkt, bleibt an seinem Ort (Spieltest: als Ring ohne
    -- Nummer fehlte die 86 zwischen 85 und 89); Klick öffnet den Schritt
    local f = worldPin(Theme.TEX.circle, MO.NEXT_BADGE, "bg", 0.75, p.instance, p.wx, p.wy,
      { fn = targetTip, step = p.stepIndex }, SHOW_WORLD())
    f.dotPrio = 0
    stepBadge(f, { p.stepIndex }, ns.db.window.stepNumbers ~= false)
    f.src = "target"
    ringAroundBadge(p)
  elseif hit then
    -- dieser Punkt ist das Ziel: geht allen vor (Spieltest: herausgezoomt verschwand er, die Linie endete im
    -- Nichts)
    if hit.frame then hit.frame.dotPrio = 0; hit.frame.baseAlpha = 1; hit.frame:SetAlpha(1) end
    ringAroundBadge(p)
  else
    worldPin(Theme.TEX.ring, 17, "gold", 1, p.instance, p.wx, p.wy, { fn = targetTip }, SHOW_WORLD())
  end
end

-- bei mehrteiliger Route zeigt der Pfeil auf einen Zwischenpunkt: Endziel zusätzlich markieren
local function drawFinalTarget(state)
  local legs = state and state.route and state.route.legs
  local final = legs and legs[#legs] and legs[#legs].to
  if legs and #legs > 1 and final and final.wx then
    worldPin(Theme.TEX.ring, 17, "turnin", 1, final.instance or state.point.instance, final.wx, final.wy,
      { kind = "target", data = { text = final.text } }, SHOW_WORLD())
  end
end

function MO:RefreshWorld()
  local db = ns.db.nav
  local state = ns.Navigator:GetState()
  local wm = _G.WorldMapFrame
  if wm and wm.IsShown and not wm:IsShown() then
    self.worldDirty = true -- beim Öffnen der Karte nachholen
    -- Gebiete trotzdem aktuell halten (Minimap und Pfeil-Rückfall brauchen sie)
    local sig = worldSignature(state)
    if sig ~= self.areaSig then self.areaSig, self.areas = sig, self:CollectAreas() end
    return
  end
  local sig = worldSignature(state)
  if sig == self.worldSig and not self.worldDirty then return end
  self.worldSig, self.worldDirty = sig, false
  release("world")
  local host = lineHost("world")
  self.worldPinsOnly = host ~= nil and MO.CanvasHidden(host:GetParent())
  -- Pfeil aus: RestedXP zeigt Weg und Wegpunkte selbst – Questgebiete gibt es nur bei uns, sie bleiben
  -- (Nutzer-Meldung). Alles ausgeblendet (Minimap-Knopf): beides weg.
  local nav, areasOn = ns.NavShown(), ns.AreasShown()
  if not (nav or areasOn) then return end
  if sig ~= self.areaSig then self.areaSig, self.areas = sig, self:CollectAreas() end

  local badges = nav and drawUpcoming(db) or {}
  if nav then drawWaypoints(state) end
  if areasOn then drawAreas(self.areas or {}, host ~= nil and not self.worldPinsOnly) end
  if nav and db.mapLine then
    drawPathLines()
    drawRoute(state)
  end
  if nav and ns.Patrol then drawPatrols() end
  if nav and db.mapLine then chainLines("world", state) end
  if nav then
    drawChainRings(state)
    drawTarget(state, badges)
    drawFinalTarget(state)
  end
  -- Linien zuletzt: erst dann sind alle Ringe bekannt, an deren Rand sie enden
  renderWorld()
  self.worldAt = GetTime and GetTime() or 0
end

-- Bei Dauerfehler des Pfeils: eigene Karteneinträge entfernen und still bleiben
function MO:Disable()
  self.disabled = true
  if Pins then release("world"); release("mini") end
end

function MO:RefreshMini()
  release("mini")
  local db = ns.db.nav
  local nav, areasOn = ns.NavShown(), ns.AreasShown()
  if not (nav or areasOn) then return end
  local pl = player()
  if not pl then return end
  self.lastMini = pl
  self.miniAt = GetTime and GetTime() or 0
  local state = ns.Navigator:GetState()

  for _, a in ipairs(areasOn and self.areas or {}) do
    if ns.Geo.Distance(pl.wx, pl.wy, a.wx, a.wy) <= MINI_RADIUS + 100 then
      miniPin(Theme.TEX.dot, 22, a.color or "areaRed", 0.45, a.instance, a.wx, a.wy, false,
        { kind = "area", data = { tasks = a.tasks }, step = a.step }, true)
    end
  end
  if not nav then return end

  -- im Kampf (Position geheim) keine Wege: sie hingen an der letzten lesbaren Stelle und verrutschten
  local lines = db.mapLine and not pl.stale
  if lines then
    -- aktuelle und folgende Abschnitte (Farbe je Reiseart); gekürzt und projiziert wird laufend
    -- in renderMini, damit die Linie beim Laufen, Zoomen und Drehen sauber am Rand endet
    for _, leg in ipairs(routeLegs(state, pl)) do
      local inst = leg.from.instance or pl.instance
      -- hinter einem Portal liegt alles weit weg: auf der Minimap dort aufhören
      if inst ~= pl.instance or inst ~= (leg.to.instance or inst) or NO_LINE[leg.kind] then break end
      local token = Theme.TravelColor(leg.kind)
      if not routeLine("mini", inst, leg.from.wx, leg.from.wy, leg.to.wx, leg.to.wy, token, 0.95, 2, leg.live) then
        local any = false
        for _, d in ipairs(dotsBetween(leg.from, leg.to, MINI_SPACING, 200)) do
          if ns.Geo.Distance(pl.wx, pl.wy, d.x, d.y) <= MINI_RADIUS then
            miniPin(Theme.TEX.dot, 6, token, 0.9, inst, d.x, d.y)
            any = true
          end
        end
        if not any then break end
      end
    end
  end
  if lines then chainLines("mini", state) end
  for _, c in ipairs(state and state.chain or {}) do
    if ns.Geo.Distance(pl.wx, pl.wy, c.wx, c.wy) <= MINI_RADIUS + 100 then
      miniPin(Theme.TEX.ring, 9, "gold", 0.9, c.instance, c.wx, c.wy, false)
    end
  end
  if state and state.point and state.point.wx then
    miniPin(Theme.TEX.ring, 13, "gold", 1, state.point.instance, state.point.wx, state.point.wy, true,
      { fn = targetTip })
  end
end

function MO:Refresh()
  if not (HBD and Pins) or self.disabled then return end
  self:RefreshWorld()
  self:RefreshMini()
end

-- höchstens einmal pro Frame
function MO:Schedule()
  if self.scheduled then return end
  self.scheduled = true
  C_Timer.After(0, function()
    MO.scheduled = false
    local ok, err = pcall(MO.Refresh, MO)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end)
end

function MO:Start()
  HBD = LibStub("HereBeDragons-2.0", true)
  Pins = LibStub("HereBeDragons-Pins-2.0", true)
  if not (HBD and Pins) then return false end
  local function schedule() MO:Schedule() end
  for _, e in ipairs({ "NAV_CHANGED", "STEP_CHANGED", "GUIDE_CHANGED", "TASKS_UPDATED", "VISIBILITY_CHANGED" }) do
    ns.On(ns.E[e], schedule)
  end
  -- Karte geöffnet: aufgeschobenen Neuaufbau nachholen
  local wm = _G.WorldMapFrame
  if wm and wm.HookScript then wm:HookScript("OnShow", schedule) end
  -- Weltkarte: Linien bei Kartenwechsel neu umrechnen, bei Zoom (Maßstab) Breite nachführen
  if wm and lineHost("world") then
    if wm.OnMapChanged then
      hooksecurefunc(wm, "OnMapChanged", function() MO.Draw(renderWorld) end)
    end
    -- Zoom: HereBeDragons skaliert die Nadeln danach neu → Scheiben und Zahlen nachziehen
    if wm.OnCanvasScaleChanged then
      hooksecurefunc(wm, "OnCanvasScaleChanged", function() pcall(MO.RecrispWorld) end)
    end
    local h = lineHosts.world
    h:GetParent():HookScript("OnSizeChanged", function() MO.Draw(renderWorld) end)
    local acc = 0
    h:SetScript("OnUpdate", function(self, elapsed)
      if not (MO.disabled or worldViewUnchanged(self:GetParent())) then
        MO.Draw(followWorld); pcall(MO.DeclutterWorld); pcall(MO.SnapBadges)
      end
      acc = acc + elapsed
      if acc < 0.2 then return end
      acc = 0
      -- Fläche sichtbar/durchsichtig geworden (OpenMap im Kampf und danach): neu aufbauen
      if MO.CanvasHidden(self:GetParent()) ~= (MO.worldPinsOnly or false) then
        MO.worldDirty = true
        MO:Schedule()
      end
      local s = self:GetParent():GetScale()
      if s ~= self.lastScale then MO.Draw(renderWorld); MO.RecrispWorld() end
    end)
  end
  -- Minimap: Linien jedes Bild kürzen und projizieren (Laufen, Zoomen, Drehen), Anfang beim Spieler
  if lineHost("mini") then
    lineHosts.mini:SetScript("OnUpdate", function()
      if MO.disabled or miniViewUnchanged() then return end
      MO.Draw(renderMini); pcall(MO.FadePlayerSpot, pools.mini.items, _G.Minimap)
    end)
  end
  -- Minimap-Punkte folgen dem Spieler
  C_Timer.NewTicker(1, function()
    if MO.disabled then return end
    local pl = player()
    if not pl then release("mini") return end -- Instanz o. Ä.: nichts Veraltetes stehen lassen
    local last = MO.lastMini
    local zoom = _G.Minimap and _G.Minimap:GetZoom()
    if pl and (not last or last.instance ~= pl.instance or zoom ~= MO.lastZoom
      or (last.stale or false) ~= (pl.stale or false) -- Kampf an/aus: Wege weg bzw. wieder da
      or ns.Geo.Distance(pl.wx, pl.wy, last.wx, last.wy) > MOVE_REFRESH) then
      MO.lastZoom = zoom
      local ok, err = pcall(MO.RefreshMini, MO)
      if not ok and ns.ReportError then ns.ReportError(err) end
    end
  end)
  self:Schedule()
  return true
end
