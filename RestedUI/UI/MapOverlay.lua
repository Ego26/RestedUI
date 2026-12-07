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

-- mehrere Schritte in einem Punkt (Nutzer: alle Schritte sichtbar, aber nie Punkte übereinander):
-- „80·81“, Läufe ab drei „80–82“, mehr als drei Gruppen „1·3 +3“
function MO.JoinLabels(nums)
  local seen, list = {}, {}
  for _, n in ipairs(nums or {}) do
    if not seen[n] then seen[n] = true; list[#list + 1] = n end
  end
  if #list == 0 then return nil end
  table.sort(list)
  local groups, i = {}, 1
  while i <= #list do
    local j = i
    while list[j + 1] == list[j] + 1 do j = j + 1 end
    if j - i >= 2 then
      groups[#groups + 1] = { text = list[i] .. "–" .. list[j], n = j - i + 1 }
    else
      for k = i, j do groups[#groups + 1] = { text = tostring(list[k]), n = 1 } end
    end
    i = j + 1
  end
  if #groups <= 3 then
    local out = {}
    for _, g in ipairs(groups) do out[#out + 1] = g.text end
    return table.concat(out, "·")
  end
  local rest = 0
  for k = 3, #groups do rest = rest + groups[k].n end
  return groups[1].text .. "·" .. groups[2].text .. " +" .. rest
end

-- Wegpunkt-Kreis neben einen „Danach“-Kreis am selben Ort rücken (Spieltest: Wegpunkt 66 und Kreis 68 beim
-- selben NPC lasen sich als „6866“, der Punkt lag unter dem Kreis); Versatz in Pixeln nach links,
-- radius in Weltmetern (Yards)
MO.NEXT_BADGE = 20 -- Spieltest: bei 18 waren die Zahlen zu klein oder zu groß für die Scheibe
MO.PIN_CLASH = 50
function MO.PinShift(wp, badges, radius)
  local r = radius or MO.PIN_CLASH
  for _, b in ipairs(badges or {}) do
    if b.instance == wp.instance then
      local dx, dy = b.wx - wp.wx, b.wy - wp.wy
      if dx * dx + dy * dy <= r * r then return -(MO.NEXT_BADGE + 2) end
    end
  end
  return 0
end

-- Punkte für die Schritte unter „Danach“ (Spieltest: fehlten auf der Karte, weil RestedXPs eigene Pins
-- ausgeblendet sind). steps: Schritte mit location {mapID, x, y in 0–100}; toWorld(mapID, x, y) → wx, wy, inst
function MO.UpcomingPins(steps, toWorld, enabled, numbers)
  local out = {}
  if not enabled then return out end
  for _, s in ipairs(steps or {}) do
    local loc = s.location
    if loc and loc.mapID and loc.x and loc.y then
      local ok, wx, wy, inst = pcall(toWorld, loc.mapID, loc.x / 100, loc.y / 100)
      -- zweiter Schritt am selben Ort (zweimal derselbe NPC): kein Punkt genau darüber, sondern „80·81“
      local same = ok and wx and wy and MO.BadgeAt(out, { wx = wx, wy = wy, instance = inst })
      if same then
        same.steps[#same.steps + 1] = s.index
        same.stepsData[#same.stepsData + 1] = s
        same.label = numbers and MO.JoinLabels(same.steps) or nil
      elseif ok and wx and wy then
        out[#out + 1] = { wx = wx, wy = wy, instance = inst, step = s.index, stepData = s,
                          steps = { s.index }, stepsData = { s }, label = MO.PinNumber(s.index, numbers) }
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
  -- aktuelles Ziel: erst beim Darüberfahren berechnen (Entfernung/Zeit aktuell)
  if tip.fn then
    local okT, t = pcall(tip.fn, ns.Navigator and ns.Navigator:GetState())
    if not okT or not t then return end
    tip = t
  end
  local ok, title, lines, footer = pcall(ns.ViewModel.PinTip, tip.kind, tip.data)
  if not ok then return end
  -- „Klicken: Schritt öffnen“ nur, wenn der Klick das auch tut (Anlegestellen öffnen die Karte drüben)
  pcall(ns.MapTip.Show, ns.MapTip, self, title, lines, footer, ns.GuideWindow ~= nil and not self.tip.mapId)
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

local function clickTip(self, button)
  local ok, res = pcall(MO.OnPinClick, self.tip, self.mapKind, button)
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

-- Breite des Punkts für eine Zahl der Breite textW: rund (h), solange sie mit 2,5 Einheiten Rand je Seite
-- hineinpasst, sonst Pille mit Halbkreisen als Rand
function MO.BadgeWidth(textW, h)
  if (textW or 0) <= h - 5 then return h end
  return math.ceil(textW + h * 0.6)
end

-- Verschiebung in Pixeln, damit ein Stück der Breite sizePx um centerPx mit der Kante auf einem ganzen Pixel
-- liegt (Schrift zwischen zwei Pixeln wird weich gezeichnet)
function MO.SnapPx(centerPx, sizePx)
  local edge = centerPx - sizePx / 2
  return math.floor(edge + 0.5) - edge
end

-- Zahl der Scheibe aufs Pixelraster legen; die Nadel selbst sitzt an beliebiger Stelle der Karte
local function snapBadgeText(f, ph)
  local t, label = rawget(f, "badgeText"), rawget(f, "badgeLabel")
  if not (t and label) then return end
  local cx, cy = f:GetCenter()
  local s = f:GetEffectiveScale()
  if not (cx and s and s > 0 and ph) then return end
  local per = s * ph / 768
  local dx = rawget(f, "shiftX") or 0
  local ox = MO.SnapPx((cx + dx) * per, (t:GetStringWidth() or 0) * per) / per
  local oy = MO.SnapPx(cy * per, (t:GetStringHeight() or 0) * per) / per
  if rawget(f, "snapX") == dx + ox and rawget(f, "snapY") == oy then return end
  f.snapX, f.snapY = dx + ox, oy
  t:ClearAllPoints()
  t:SetPoint("CENTER", f, "CENTER", dx + ox, oy)
end

local pillLayout, pillOff, setBadgeLabel -- weiter unten (Pille für mehrere Nummern)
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
  local t, label = rawget(f, "badgeText"), rawget(f, "badgeLabel")
  if t and label then
    -- Einheiten ↔ Pixel: px = Einheiten · Skala · Bildschirmhöhe / 768
    local perUnit = (scale and scale > 0 and ph and ph > 0) and scale * ph / 768 or 1
    local px = MO.BadgeFontPx(label, (size - 3) * perUnit)
    t:SetFont(Theme.FONT.bold, px / perUnit, "")
    f.snapX = nil
  end
  if rawget(f, "pillOn") and pillLayout then pillLayout(f) end
end

-- Karte verschoben/gezoomt: Punkte und Ringe, die sich auf dem Bildschirm berühren, ausblenden (der wichtigere
-- bleibt: Punkt am Ziel der Linie, dann Wegpunkt des aktuellen Schritts, dann „Danach“ in Reihenfolge, Ringe
-- zuletzt); Nummern verdeckter Punkte wandern in den, der bleibt. Jedes Bild neu
-- Breite einer Pille mit dieser Beschriftung in Einheiten der Nadel (wie setBadgeLabel), gemessen an einer
-- unsichtbaren Schrift; s = Skala der Nadel
local measure, widthCache = nil, {}
local function pillWidth(label, s)
  local key = label .. "|" .. s
  if widthCache[key] then return widthCache[key] end
  if not measure then
    local host = CreateFrame("Frame", nil, _G.UIParent)
    host:SetAlpha(0)
    measure = host:CreateFontString(nil, "OVERLAY")
  end
  local ph
  if GetPhysicalScreenSize then _, ph = GetPhysicalScreenSize() end
  local perUnit = (s > 0 and ph and ph > 0) and s * ph / 768 or 1
  measure:SetFont(Theme.FONT.bold, MO.BadgeFontPx(label, (MO.NEXT_BADGE - 3) * perUnit) / perUnit, "")
  measure:SetText(label)
  local w = MO.BadgeWidth(measure:GetStringWidth() or 0, MO.NEXT_BADGE)
  widthCache[key] = w
  return w
end

function MO.DeclutterWorld()
  local p, frames, items = pools.world, {}, {}
  for i = 1, p.used do
    local f = p.items[i]
    local prio = f and rawget(f, "dotPrio")
    if prio and f:IsVisible() then
      local cx, cy = f:GetCenter()
      local s = f:GetEffectiveScale()
      if cx and s then
        frames[#frames + 1] = f
        items[#items + 1] = { x = (cx + (rawget(f, "shiftX") or 0)) * s, y = cy * s, s = s, prio = prio,
                              h = (rawget(f, "crispSize") or f:GetHeight()) * s,
                              nums = rawget(f, "badgeNumbers") and rawget(f, "badgeNums") or nil }
      end
    end
  end
  local scale = items[1] and items[1].s or 1
  local hidden, labels = MO.Cluster(items, function(label) return pillWidth(label, scale) end)
  -- Nummern verdeckter Punkte stehen im Punkt, der bleibt („86·89“) – kein Schritt verschwindet
  for i, f in ipairs(frames) do
    if not hidden[i] and items[i].nums and labels[i] ~= rawget(f, "badgeLabel") then
      setBadgeLabel(f, labels[i])
    end
  end
  for i, f in ipairs(frames) do
    local hide = hidden[i] ~= nil
    if (rawget(f, "cluttered") or false) ~= hide then
      f.cluttered = hide
      f:SetAlpha(hide and 0 or 1)
      f:EnableMouse(not hide and f.tip ~= nil)
    end
  end
end

-- Karte verschoben/gezoomt: Zahlen wieder auf ganze Pixel (jedes Bild, nur bei offener Karte)
function MO.SnapBadges()
  if not GetPhysicalScreenSize then return end
  local _, ph = GetPhysicalScreenSize()
  local p = pools.world
  for i = 1, p.used do
    local f = p.items[i]
    if f and rawget(f, "badgeLabel") and f:IsVisible() then pcall(snapBadgeText, f, ph) end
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
  if (rawget(f, "shiftX") or 0) ~= 0 then MO.ShiftPin(f, 0) end -- versetzter Kreis (Pins werden wiederverwendet)
  for _, key in ipairs({ "badgeDisc", "badgeText" }) do
    local x = rawget(f, key)
    if x then x:Hide() end
  end
  f.badgeLabel = nil -- Schrittnummer nur, wo sie gesetzt wird (Pins werden wiederverwendet)
  f:SetScript("OnUpdate", nil) -- ggf. abgegebene Maus (yieldMouse) zurücksetzen
  f.dotPrio = nil -- nimmt an „nie übereinander“ teil (MO.DeclutterWorld), setzt worldPin
  f.badgeNums, f.badgeNumbers = nil, nil
  if rawget(f, "pillOn") then pillOff(f) end
  f.tex:Show()
  if rawget(f, "cluttered") then f.cluttered = nil; f:SetAlpha(1) end
  f:EnableMouse(tip ~= nil)
  f:Show()
  return f
end

-- Linien (Teil 6, nach Review): dünne durchgehende Linien, selbst projiziert. Abschnitte werden in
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

-- Punkte dürfen nie übereinander liegen, aber kein Schritt darf fehlen (Nutzer): Punkte, die sich auf dem
-- Bildschirm berühren, werden einer mit allen Nummern. items { x, y, h, s, prio, nums? }: Mitte und Höhe in
-- Bildschirmeinheiten, s = Skala, prio kleiner = wichtiger (bleibt stehen). widthOf(label) = Breite der Pille
-- in Einheiten (× s). Ein Durchgang nur aus den Lagen (Spieltest: Bild für Bild wuchsen Pillen und gaben beim
-- Hineinzoomen nichts mehr her). → hidden { [i] = bleibender Index }, labels { [bleibender] = Beschriftung }
MO.DOT_GAP = 3 -- Mindestabstand getrennter Punkte (Spieltest: mit 1 Pixel klebten 86 und 89 aneinander)
function MO.Cluster(items, widthOf)
  local order = {}
  for i = 1, #items do order[i] = i end
  table.sort(order, function(a, b)
    local pa, pb = items[a].prio or 9, items[b].prio or 9
    if pa ~= pb then return pa < pb end
    return a < b
  end)
  local groups = {}
  for _, i in ipairs(order) do
    local it = items[i]
    local nums = {}
    for _, n in ipairs(it.nums or {}) do nums[#nums + 1] = n end
    groups[#groups + 1] = { keeper = i, members = { i }, nums = nums, hasNums = it.nums ~= nil }
  end
  local function shape(g)
    local it = items[g.keeper]
    g.label = g.hasNums and MO.JoinLabels(g.nums) or nil
    local w = g.label and widthOf and (widthOf(g.label) or 0) * (it.s or 1) or 0
    g.round = w <= it.h
    g.hw, g.hh = math.max(it.h, w) / 2, it.h / 2
  end
  for _, g in ipairs(groups) do shape(g) end
  local function touch(a, b)
    local ia, ib = items[a.keeper], items[b.keeper]
    local dx, dy = math.abs(ia.x - ib.x), math.abs(ia.y - ib.y)
    if a.round and b.round then
      local min = a.hw + b.hw + MO.DOT_GAP
      return dx * dx + dy * dy < min * min
    end
    return dx < a.hw + b.hw + MO.DOT_GAP and dy < a.hh + b.hh + MO.DOT_GAP
  end
  -- immer das erste berührende Paar zusammenlegen (in den wichtigeren), bis sich nichts mehr berührt
  local merged = true
  while merged do
    merged = false
    for a = 1, #groups - 1 do
      for b = a + 1, #groups do
        if touch(groups[a], groups[b]) then
          local ga, gb = groups[a], groups[b]
          for _, m in ipairs(gb.members) do ga.members[#ga.members + 1] = m end
          for _, n in ipairs(gb.nums) do ga.nums[#ga.nums + 1] = n end
          ga.hasNums = ga.hasNums or gb.hasNums
          table.remove(groups, b)
          shape(ga)
          merged = true
          break
        end
      end
      if merged then break end
    end
  end
  local hidden, labels = {}, {}
  for _, g in ipairs(groups) do
    labels[g.keeper] = g.label
    for _, m in ipairs(g.members) do
      if m ~= g.keeper then hidden[m] = g.keeper end
    end
  end
  return hidden, labels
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
local MAX_DASHES = 400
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

-- Abschnitt auf dieser Karte zeichnen? Übersicht: alles; Kontinentkarte: nur, was ganz auf ihr liegt
function MO.VisibleOn(seg, mapInst, azeroth)
  if azeroth then return true end
  return seg.inst == mapInst and (seg.instB or seg.inst) == mapInst
end

-- Weltpunkt → Kartenkoordinaten (0–1, darf über den Rand hinaus)
local function toMap(mapID, azeroth, wx, wy, inst)
  if azeroth then return HBD:GetAzerothWorldMapCoordinatesFromWorld(wx, wy, inst, true) end
  return HBD:GetZoneCoordinatesFromWorld(wx, wy, mapID, true)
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
    if MO.VisibleOn(s, mapInst, azeroth) then
      local instB = s.instB or s.inst
      local sx, sy = s.ax, s.ay
      if s.live and pl and pl.instance == s.inst then sx, sy = pl.wx, pl.wy end
      local ax, ay = toMap(mapID, azeroth, sx, sy, s.inst)
      local bx, by = toMap(mapID, azeroth, s.bx, s.by, instB)
      if ax and ay and bx and by then
        local ra = s.live and 0 or ringAt("world", s.inst, s.ax, s.ay) * pinScale
        local rb = ringAt("world", instB, s.bx, s.by) * pinScale
        local x1, y1, x2, y2 = MO.Shorten(ax * W, -ay * H, bx * W, -by * H, ra, rb)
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
                                  bx = bx * W, by = -by * H, rb = rb }
        end
      end
    end
  end
  -- für /rui debug: was zuletzt auf welche Karte gezeichnet wurde
  MO.lastRender = { map = mapID, inst = mapInst, W = W, H = H, scale = scale, blobs = blobPool.used,
                    lines = linePools.world.used, level = blobLevel }
end

-- Weltkarte offen: Anfang der Live-Abschnitte jedes Bild an die Spielerposition setzen
local function followWorld()
  local h = lineHosts.world
  if not (h and h.live and h.live[1]) then return end
  local pl = player()
  if not pl then return end
  local canvas = h:GetParent()
  for _, e in ipairs(h.live) do
    if pl.instance == e.inst then
      local x, y = toMap(e.mapID, e.az, pl.wx, pl.wy, pl.instance)
      local x1, y1, x2, y2
      if x and y then x1, y1, x2, y2 = MO.Shorten(x * e.W, -y * e.H, e.bx, e.by, 0, e.rb) end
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
  local step = ok and ns.ViewModel.TargetStep(steps, nav and nav.point and nav.point.stepIndex,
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
  if not pl then return end -- Instanz o. Ä.: keine Position → keine Linien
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
local function continentName(mapId)
  if not (mapId and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, mapId)
  return ok and info and info.name or nil
end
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
-- Punkt mit mehreren Nummern („80·81“) wird zur Pille: Halbkreise links/rechts, Mitte gefüllt; dunkler Rand
-- und goldene Fläche wie beim runden Punkt
local PILL_LAYERS = { { key = "pillBg", inset = 0, sub = 1 }, { key = "pillGold", inset = 1.5, sub = 2 } }
function pillLayout(f)
  local h, dx = rawget(f, "crispSize") or MO.NEXT_BADGE, rawget(f, "shiftX") or 0
  local okS, scale = pcall(f.GetEffectiveScale, f)
  local ph
  if GetPhysicalScreenSize then _, ph = GetPhysicalScreenSize() end
  for li, layer in ipairs(PILL_LAYERS) do
    local parts = rawget(f, layer.key)
    if not parts then
      parts = {}
      for i = 1, 3 do parts[i] = f:CreateTexture(nil, "OVERLAY", nil, layer.sub) end
      f[layer.key] = parts
    end
    local L, M, R = parts[1], parts[2], parts[3]
    local hh = h - 2 * layer.inset
    local file = ns.W and ns.W.IconVariant and ns.W.IconVariant(Theme.Icon("disc"), hh, okS and scale or nil, ph)
      or Theme.TEX.circle
    local r, g, b, a
    if li == 1 then r, g, b, a = f.tex:GetVertexColor() else r, g, b, a = Theme.RGBA("gold", 0.9) end
    L:ClearAllPoints(); R:ClearAllPoints(); M:ClearAllPoints()
    L:SetTexture(file); L:SetTexCoord(0, 0.5, 0, 1); L:SetSize(hh / 2, hh)
    L:SetPoint("TOPLEFT", f, "TOPLEFT", layer.inset + dx, -layer.inset)
    R:SetTexture(file); R:SetTexCoord(0.5, 1, 0, 1); R:SetSize(hh / 2, hh)
    R:SetPoint("TOPRIGHT", f, "TOPRIGHT", -layer.inset + dx, -layer.inset)
    M:SetTexture("Interface\\Buttons\\WHITE8X8")
    M:SetPoint("TOPLEFT", L, "TOPRIGHT"); M:SetPoint("BOTTOMRIGHT", R, "BOTTOMLEFT")
    for _, t in ipairs(parts) do t:SetVertexColor(r, g, b, a); t:Show() end
  end
end

function pillOff(f)
  for _, layer in ipairs(PILL_LAYERS) do
    for _, t in ipairs(rawget(f, layer.key) or {}) do t:Hide() end
  end
  f.pillOn = nil
end

-- Nummer(n) setzen; lange Beschriftung → Pille so breit wie nötig, sonst runder Punkt
function setBadgeLabel(f, label)
  local t = rawget(f, "badgeText")
  if not label then
    if t then t:Hide() end
    f.badgeLabel = nil
    return
  end
  if not t then
    t = f:CreateFontString(nil, "OVERLAY", nil, 3)
    t:SetPoint("CENTER", f, "CENTER", rawget(f, "shiftX") or 0, 0)
    f.badgeText = t
  end
  -- Größe passend zur Scheibe in ganzen Pixeln (crispCircles); Rückfall ohne Skala
  f.badgeLabel = label
  t:SetFont(Theme.FONT.bold, MO.BadgeFontPx(label, MO.NEXT_BADGE - 3), "")
  t:SetTextColor(Theme.RGBA("onGold"))
  t:SetText(label)
  t:Show()
  crispCircles(f)
  local h = rawget(f, "crispSize") or MO.NEXT_BADGE
  local need = MO.BadgeWidth(t:GetStringWidth() or 0, h)
  local disc = rawget(f, "badgeDisc")
  if need > h then
    f:SetWidth(need)
    f.pillOn = true
    f.tex:Hide()
    if disc then disc:Hide() end
    pillLayout(f)
  else
    f:SetWidth(h)
    if rawget(f, "pillOn") then pillOff(f) end
    f.tex:Show()
    if disc then disc:Show() end
  end
  f.snapX = nil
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
  -- Schritte dieses Punkts; beim Herauszoomen wandern berührende Punkte hinein (MO.DeclutterWorld)
  f.badgeNums, f.badgeNumbers = nums, numbers
  setBadgeLabel(f, numbers and MO.JoinLabels(nums) or nil)
end

-- Kreis samt Nummer und Mausfläche um dx Pixel versetzen; der Pin selbst bleibt am Weltpunkt
function MO.ShiftPin(f, dx)
  f.shiftX = dx
  f.tex:ClearAllPoints()
  f.tex:SetPoint("TOPLEFT", f, "TOPLEFT", dx, 0)
  f.tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", dx, 0)
  local disc, t = rawget(f, "badgeDisc"), rawget(f, "badgeText")
  if disc then
    disc:ClearAllPoints()
    disc:SetPoint("TOPLEFT", f, "TOPLEFT", 1.5 + dx, -1.5)
    disc:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1.5 + dx, 1.5)
  end
  if t then
    t:ClearAllPoints()
    t:SetPoint("CENTER", f, "CENTER", dx, 0)
    f.snapX = nil
  end
  if rawget(f, "pillOn") then pillLayout(f) end
  if f.SetHitRectInsets then f:SetHitRectInsets(dx, -dx, 0, 0) end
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
                      live = live, dash = dash, instB = instB }
  return true
end

-- Abschnitte der aktuellen Route als Liste {from, to, kind}
-- Noch offene Abschnitte der Route ab dem aktuellen; der erste beginnt beim Spieler
-- Portal = Sprung: keine Linie dazwischen, nur Ein- und Ausgang als Ringe
local NO_LINE = { portal = true, hearth = true }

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
  local cur = from
  for i = (ns.Navigator.leg or 1), #(r.legs or {}) do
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

local function dotsBetween(a, b, spacing, maxDots)
  local len = ns.Geo.Distance(a.wx, a.wy, b.wx, b.wy)
  if maxDots and len / spacing > maxDots then spacing = len / maxDots end
  return ns.Geo.Dots(a.wx, a.wy, b.wx, b.wy, spacing)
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

-- Signatur dessen, was die Weltkarte zeigt: nur bei Änderung neu aufbauen
-- (TASKS_UPDATED kommt von RestedXP etwa alle 2 s, Anti-Ziel Ruckler).
-- Guide-Kette (.goto-Zwischenpunkte nach dem Ziel): Linie vom Ziel durch alle Punkte, Farbe „zu Fuß“
local function chainLines(kind, state)
  local chain = state and state.chain
  local prev = state and state.point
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

local function worldSignature(state)
  local parts = { tostring(ns.NavShown()), tostring(ns.AreasShown()), tostring(ns.db.nav.mapLine), tostring(ns.db.nav.areas),
    state and state.status or "", tostring(HBD:GetPlayerZone()),
    tostring(ns.db.window and ns.db.window.stepNumbers ~= false), tostring(ns.db.nav.nextPins ~= false),
    tostring(ns.db.window and ns.db.window.nextCount), tostring(ns.Adapter:GetCurrentIndex()) }
  local p = state and state.point
  if p and p.wx then parts[#parts + 1] = string.format("%.0f:%.0f", p.wx, p.wy) end
  local r = state and state.route
  if r then parts[#parts + 1] = r.mode .. #(r.legs or {}) .. ":" .. tostring(ns.Navigator.leg or 1) end
  local land = state and state.landing
  if land and land.wx then parts[#parts + 1] = string.format("l%.0f:%.0f", land.wx, land.wy) end
  -- im Flug beginnt die Linie beim Spieler: bei offener Karte alle 100 yd nachziehen
  if state and state.status == "taxi" then
    local pl = player()
    if pl then parts[#parts + 1] = string.format("t%.0f:%.0f", pl.wx / 100, pl.wy / 100) end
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

  -- Wegpunkte: Nummer je Schritt („2 von 3“), Inhalt des Schritts erst beim Darüberfahren
  -- Schritte unter „Danach“: eigener Kreis mit Nummer, Tooltip beim Überfahren, Klick → Vorschau
  local badges = {}
  if nav then
    local numbers = ns.db.window.stepNumbers ~= false
    local n = ns.db.window.nextCount or ns.ViewModel.MAX_NEXT
    local okU, upcoming = pcall(ns.Adapter.GetUpcomingSteps, ns.Adapter, ns.Adapter:GetCurrentIndex() or 0, n)
    local toWorld = function(mapID, x, y) return HBD:GetWorldCoordinatesFromZone(x, y, mapID) end
    badges = MO.UpcomingPins(okU and upcoming or {}, toWorld, db.nextPins ~= false, numbers)
    for _, p in ipairs(badges) do
      local tip = { step = p.step }
      tip.fn = function()
        -- mehrere Schritte am selben Ort: Aufgaben aller, ab dem zweiten mit Nummer davor
        local title, all = nil, {}
        for i, s in ipairs(p.stepsData) do
          local t, tasks = ns.ViewModel.TargetInfo(nil, s)
          title = title or t
          for j, task in ipairs(tasks) do
            local text = (i > 1 and j == 1) and (s.index .. " · " .. (task.text or "")) or task.text
            all[#all + 1] = { text = text, kind = task.kind }
          end
        end
        return { kind = "waypoint", step = p.step, data = { title = title, tasks = all } }
      end
      local f = worldPin(Theme.TEX.circle, MO.NEXT_BADGE, "bg", 0.75, p.instance, p.wx, p.wy, tip)
      p.frame = f
      stepBadge(f, p.steps, numbers)
    end
  end

  local wps = nav and ns.Adapter:GetMapWaypoints() or {}
  local total, seen = {}, {}
  for _, w in ipairs(wps) do
    if w.stepIndex then total[w.stepIndex] = (total[w.stepIndex] or 0) + 1 end
  end
  for _, w in ipairs(wps) do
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
      local f = worldPin(Theme.TEX.circle, MO.NEXT_BADGE, "bg", 0.75, w.instance, w.wx, w.wy, tip)
      f.dotPrio = 1
      stepBadge(f, { si }, ns.db.window.stepNumbers ~= false and si ~= nil)
      local dx = MO.PinShift(w, badges)
      if dx ~= 0 then MO.ShiftPin(f, dx) end
    end
  end

  local ownBlobs = lineHost("world") ~= nil and not self.worldPinsOnly
  for _, a in ipairs(areasOn and self.areas or {}) do
    local tip = { kind = "area", data = { tasks = a.tasks }, step = a.step }
    if ownBlobs then
      local r, g, b = Theme.RGBA(a.color or "areaRed")
      blobs[#blobs + 1] = { inst = a.instance, wx = a.wx, wy = a.wy, size = 36, r = r, g = g, b = b, a = 0.45, tip = tip }
    else
      worldPin(Theme.TEX.dot, 36, a.color or "areaRed", 0.45, a.instance, a.wx, a.wy, tip)
    end
  end

  if nav and db.mapLine then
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
    local pl = player()
    local rlegs = routeLegs(state, pl)
    -- dünne Linie je Abschnitt, gefärbt nach Reiseart, Verkehrsmittel gestrichelt; auch über Kontinente
    -- (dann nur auf der Azeroth-Übersicht). Rückfall ohne Linien-API: Punkte auf der eigenen Karte.
    for _, sg in ipairs(MO.LegSegments(rlegs)) do
      local token = Theme.TravelColor(sg.kind)
      if not routeLine("world", sg.inst, sg.ax, sg.ay, sg.bx, sg.by, token, 0.95, 2.5, sg.live, sg.dash, sg.instB)
         and sg.inst == sg.instB then
        for _, d in ipairs(dotsBetween({ wx = sg.ax, wy = sg.ay }, { wx = sg.bx, wy = sg.by }, 25, WORLD_MAX_DOTS)) do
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
  if nav and ns.Patrol then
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

  if nav and db.mapLine then chainLines("world", state) end
  -- Kettenpunkte: kleine Ringe, der letzte (Ende des Wegs) etwas größer
  local chain = nav and state and state.chain or {}
  for i, c in ipairs(chain) do
    worldPin(Theme.TEX.ring, i == #chain and 15 or 11, "gold", 0.9, c.instance, c.wx, c.wy)
  end
  if nav and state and state.point and state.point.wx then
    local p = state.point
    local hit = MO.BadgeAt(badges, p)
    if hit then
      -- dieser Punkt ist das Ziel: geht allen vor (Spieltest: herausgezoomt verschwand er, die Linie endete im
      -- Nichts)
      if hit.frame then hit.frame.dotPrio = 0 end
      -- Linie endet am Rand des Punkts statt in der Zahl
      local list = rings.world
      list[#list + 1] = { inst = p.instance, wx = p.wx, wy = p.wy, r = MO.NEXT_BADGE / 2 }
    else
      worldPin(Theme.TEX.ring, 17, "gold", 1, p.instance, p.wx, p.wy, { fn = targetTip }, SHOW_WORLD())
    end
  end
  -- bei mehrteiliger Route zeigt der Pfeil auf einen Zwischenpunkt: Endziel zusätzlich markieren
  local legs = nav and state and state.route and state.route.legs
  local final = legs and legs[#legs] and legs[#legs].to
  if legs and #legs > 1 and final and final.wx then
    worldPin(Theme.TEX.ring, 17, "turnin", 1, final.instance or state.point.instance, final.wx, final.wy,
      { kind = "target", data = { text = final.text } }, SHOW_WORLD())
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

  if db.mapLine then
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
  if db.mapLine then chainLines("mini", state) end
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
      if not MO.disabled then MO.Draw(followWorld); pcall(MO.DeclutterWorld); pcall(MO.SnapBadges) end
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
      if not MO.disabled then MO.Draw(renderMini) end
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
      or ns.Geo.Distance(pl.wx, pl.wy, last.wx, last.wy) > MOVE_REFRESH) then
      MO.lastZoom = zoom
      local ok, err = pcall(MO.RefreshMini, MO)
      if not ok and ns.ReportError then ns.ReportError(err) end
    end
  end)
  self:Schedule()
  return true
end
