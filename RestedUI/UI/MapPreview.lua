local ADDON, ns = ...

-- Routenkarte in der Schrittkarte: echte Karte (C_Map-Kacheln) mit Spieler, Route je
-- Reiseart und Ziel. Karte = kleinste gemeinsame Karte von Spieler und Ziel (Zone → Kontinent),
-- Ausschnitt so, dass alles hineinpasst. Klick öffnet die Weltkarte dort.
local MP = { HEIGHT = 128, ZOOM = 0.35, PAD = 18, PAD_TOP = 32, CORNER = 10,
             MIN_YARDS = 800, MAX_SCALE = 1.25, REFIT_SEC = 2, INDOOR_NEAR = 60,
             MANUAL_MAX_SCALE = 1.5 } -- selbst hineinzoomen bis 1,5× (Spieltest: bei 2× wirkte die Grafik verwaschen)
ns.MapPreview = MP

local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local HBD

local function hbd()
  HBD = HBD or (LibStub and LibStub("HereBeDragons-2.0", true))
  return HBD
end

-- Karte und ihre Eltern (Zone → Kontinent → Welt)
local function chainOf(mapID)
  local out, seen, id = {}, {}, mapID
  while id and id ~= 0 and not seen[id] and C_Map and C_Map.GetMapInfo do
    out[#out + 1], seen[id] = id, true
    local ok, info = pcall(C_Map.GetMapInfo, id)
    id = ok and info and info.parentMapID or nil
  end
  return out
end

local function instanceOf(mapID)
  local H = hbd()
  if not H then return nil end
  local ok, _, _, inst = pcall(H.GetWorldCoordinatesFromZone, H, 0.5, 0.5, mapID)
  return ok and inst or nil
end

-- Weltpunkt → 0–1 auf der Karte (nur gleicher Kontinent, leicht außerhalb erlaubt)
local function toMap(w, mapID, mapInst)
  local H = hbd()
  if not (H and w and w.wx and w.instance == mapInst) then return nil end
  local ok, x, y = pcall(H.GetZoneCoordinatesFromWorld, H, w.wx, w.wy, mapID, true)
  if ok and x and y and x > -0.1 and x < 1.1 and y > -0.1 and y < 1.1 then return { x = x, y = y } end
end

local zoneName = ns.Text.MapName

local function texPool(f, key, layer, sub)
  f[key] = f[key] or { used = 0 }
  local p = f[key]
  return function(path, size, r, g, b, a)
    p.used = p.used + 1
    local t = p[p.used]
    if not t then
      t = f.overlay:CreateTexture(nil, layer, nil, sub)
      p[p.used] = t
    end
    t:SetTexture(path)
    t:SetSize(size, size)
    t:SetVertexColor(r, g, b, a)
    t:ClearAllPoints()
    t:Show()
    return t
  end
end

local function releasePool(f, key)
  local p = f[key]
  if not p then return end
  for i = 1, #p do p[i]:Hide() end
  p.used = 0
end

function MP:Create(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetHeight(MP.HEIGHT)
  if f.SetClipsChildren then f:SetClipsChildren(true) end
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
  f.bg:SetVertexColor(Theme.RGBA("surface"))
  f.holder = CreateFrame("Frame", nil, f)
  f.tiles = {}
  f.overlay = CreateFrame("Frame", nil, f)
  f.overlay:SetAllPoints(f.holder)
  f.overlay:SetFrameLevel(f.holder:GetFrameLevel() + 2)
  f.player = f.overlay:CreateTexture(nil, "OVERLAY", nil, 6)
  f.player:SetTexture(Theme.TEX.arrow)
  f.player:SetSize(15, 15)
  f.player:SetVertexColor(Theme.RGBA("text"))

  -- Kopfzeile: Zone links, Restzeit rechts, auf weichem Verlauf
  local top = CreateFrame("Frame", nil, f)
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(28)
  top:SetFrameLevel(f.overlay:GetFrameLevel() + 3)
  top.fade = top:CreateTexture(nil, "BACKGROUND")
  top.fade:SetAllPoints()
  top.fade:SetTexture(Theme.TEX.fade)
  top.fade:SetVertexColor(Theme.RGBA("bg", 0.85))
  f.zoneText = W.Text(top, 11, "semibold", "text")
  f.zoneText:SetPoint("TOPLEFT", 9, -6)
  f.zoneText:SetWordWrap(false)
  f.etaText = W.Text(top, 11, "semibold", "gold")
  f.etaText:SetPoint("TOPRIGHT", -9, -6)
  f.etaText:SetJustifyH("RIGHT")
  f.zoneText:SetPoint("RIGHT", f.etaText, "LEFT", -8, 0)
  f.top = top

  -- runde Ecken: Eckmasken in Kartenfarbe über den Kacheln
  local corners = CreateFrame("Frame", nil, f)
  corners:SetAllPoints()
  corners:SetFrameLevel(top:GetFrameLevel() + 1)
  f.corners = {}
  -- Blizzard-Aussehen: eckig mit 1-px-Rahmen statt runder Ecken
  if W.IsBlizzard() then
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1 },
                         { "TOPLEFT", "BOTTOMLEFT", 1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }) do
      local t = corners:CreateTexture(nil, "OVERLAY")
      t:SetColorTexture(Theme.RGBA("border"))
      t:SetPoint(e[1]); t:SetPoint(e[2])
      if e[3] == 1 then t:SetWidth(1) else t:SetHeight(1) end
    end
  end
  for _, c in ipairs(W.IsBlizzard() and {} or { { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 },
                       { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
    local t = corners:CreateTexture(nil, "OVERLAY")
    t:SetTexture(Theme.TEX.corner)
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    t:SetSize(MP.CORNER, MP.CORNER)
    t:SetPoint(c[1])
    t:SetVertexColor(Theme.RGBA("card"))
    f.corners[#f.corners + 1] = t
  end

  -- Zielkoordinaten dezent unten links: kleines, leicht abgedunkeltes Feld (lesbar auf heller Karte)
  local coord = CreateFrame("Frame", nil, f)
  coord:SetHeight(16)
  coord:SetPoint("BOTTOMLEFT", 6, 6)
  coord:SetFrameLevel(top:GetFrameLevel())
  W.Decorate(coord, 6, "bg", nil, 0.7)
  coord.text = W.Text(coord, 10, "semibold", "text") -- Spieltest: grau war schwer lesbar
  coord.text:SetPoint("CENTER")
  coord.text:SetWordWrap(false)
  f.coord = coord

  -- Selbst zoomen (Mausrad) und verschieben (Ziehen), Rechtsklick = automatische Ansicht (Spieltest)
  local function setManual(self, view)
    self.manual = { view = view, mapID = self.mapID, targetKey = self.targetKey,
                    width = self.lastOpts and self.lastOpts.width }
    if self.lastOpts then pcall(MP.Show, self, self.lastOpts) end
  end
  local function cursorIn(self)
    local x, y = GetCursorPosition()
    local s = self:GetEffectiveScale()
    return x / s - (self:GetLeft() or 0), (self:GetTop() or 0) - y / s
  end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, delta)
    if not (self.view and self.layerW) then return end
    local cx, cy = cursorIn(self)
    setManual(self, VM.ZoomView(self.view, delta > 0 and 1.25 or 0.8, cx, cy, self:GetWidth(), MP.HEIGHT,
      self.layerW, self.layerH, MP.MANUAL_MAX_SCALE))
  end)
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    if not self.view then return end
    local cx, cy = cursorIn(self)
    self.drag = { x = cx, y = cy, view = self.view, at = 0 }
    self.dragged = true
  end)
  f:SetScript("OnDragStop", function(self)
    self.drag = nil
  end)
  -- kein Hilfe-Tooltip (Spieltest: störte über dem Schritt)

  f:SetScript("OnClick", function(self, button)
    -- nach dem Ziehen kein Klick; Rechtsklick: zurück zur automatischen Ansicht
    if self.dragged then self.dragged = false; return end
    if button == "RightButton" then
      self.manual = nil
      self.forceRefit = true
      if self.lastOpts then pcall(MP.Show, self, self.lastOpts) end
      return
    end
    local id = self.mapID
    if not id then return end
    if OpenWorldMap then
      OpenWorldMap(id)
    elseif WorldMapFrame then
      if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
      if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(id) end
    end
  end)
  -- Route ändert sich → neu zeichnen (Karte weg → Fenster neu aufbauen, sonst bliebe eine Lücke)
  ns.On(ns.E.NAV_CHANGED, function()
    if not (f:IsVisible() and f.lastOpts) then return end
    local ok, shown = pcall(MP.Show, f, f.lastOpts)
    if not (ok and shown) and ns.GuideWindow then ns.GuideWindow:Refresh() end
  end)
  -- Spielerpfeil flüssig (~25 Hz) nachführen; läuft nur, solange die Karte sichtbar ist
  local acc = 0
  f:SetScript("OnUpdate", function(self, elapsed)
    -- Ziehen: Ausschnitt folgt der Maus (höchstens ~30×/s neu aufbauen)
    local d = self.drag
    if d then
      d.at = d.at + elapsed
      if d.at >= 1 / 30 then
        d.at = 0
        local cx, cy = cursorIn(self)
        setManual(self, VM.PanView(d.view, cx - d.x, cy - d.y, self:GetWidth(), MP.HEIGHT))
      end
    end
    acc = acc + elapsed
    if acc < 0.04 then return end
    acc = 0
    MP.UpdatePlayer(self)
  end)
  return f
end

-- Deckkraft der Karte folgt dem Fenster (Ecken in Kartenfarbe)
-- Grund unter den Kacheln ebenso (Spieltest: blieb deckend grau)
function MP.SetCardAlpha(f, a)
  for _, t in ipairs(f.corners or {}) do t:SetVertexColor(Theme.RGBA("card", a)) end
  if f.bg then f.bg:SetVertexColor(Theme.RGBA("surface", a)) end
end

-- Kartenbild folgt dem Deckkraft-Regler (Reddit: sonst wirkte er nur auf die Ränder). Am holder: so folgen
-- Grundkacheln und erkundete Gebiete gemeinsam (Spieltest: die bunten erkundeten Flächen blieben deckend)
function MP.SetTileAlpha(f, a)
  if f.holder then f.holder:SetAlpha(a) end
end

local function buildTiles(f, mapID)
  if not (C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return nil end
  local okL, layers = pcall(C_Map.GetMapArtLayers, mapID)
  local layer = okL and type(layers) == "table" and layers[1]
  local okT, textures = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  if not (layer and okT and type(textures) == "table" and #textures > 0) then return nil end
  local info = VM.MapTiles(layer)
  for i, fileID in ipairs(textures) do
    local t = f.tiles[i]
    if not t then
      t = f.holder:CreateTexture(nil, "ARTWORK")
      f.tiles[i] = t
    end
    -- fehlende Bilddatei (Client ohne diese Karte): lieber gar keine Vorschau als ein leerer Kasten
    if t:SetTexture(fileID, nil, nil, "TRILINEAR") == false then
      for j = 1, #f.tiles do f.tiles[j]:Hide() end
      return nil
    end
    t:SetTexCoord(0, 1, 0, 1)
    t:Show()
  end
  for i = #textures + 1, #f.tiles do f.tiles[i]:Hide() end
  info.count = #textures
  return info
end

local function tilesFor(f, mapID)
  if mapID ~= f.tileMap then
    f.info, f.tileMap = buildTiles(f, mapID), mapID
  end
  return f.info
end

-- Abschnitte der Navigator-Route auf dieser Karte (nur wenn die Route zu diesem Ziel führt)
local function routeLegs(player, targetW, mapID, mapInst)
  local state = ns.Navigator and ns.Navigator:GetState()
  local r = state and state.route
  if not (r and r.legs and r.legs[1] and targetW) then return {}, nil end
  local final = r.legs[#r.legs].to
  if not (final and final.wx and final.instance == targetW.instance
          and ns.Geo.Distance(final.wx, final.wy, targetW.wx, targetW.wy) <= 150) then
    return {}, nil
  end
  local out, cur = {}, player
  for i = (ns.Navigator.leg or 1), #r.legs do
    local leg = r.legs[i]
    local start = (leg.kind == "walk") and cur or (leg.from or cur)
    local a, b = toMap(start, mapID, mapInst), toMap(leg.to, mapID, mapInst)
    -- Portal = Sprung: keine Linie dazwischen
    if a and b and leg.kind ~= "portal" and leg.kind ~= "hearth" then
      out[#out + 1] = { a = a, b = b, kind = leg.kind, fromPlayer = start == player or nil }
    end
    cur = leg.to
  end
  return out, state.eta
end

-- Weit weg: nur der Zielort, nah herangezoomt (Spieltest). Nah oder im Zielgebiet: mit Spieler und
-- Route. VM.PreviewNear hat einen Puffer, damit die Ansicht an der Grenze nicht hin- und herspringt.
-- Gibt player (nur nah) und farPlayer (nur weit weg) zurück
local function nearOrFar(f, o, player, targetW)
  local farPlayer
  if player and targetW then
    local same = player.instance == targetW.instance
    local p = same and toMap(player, o.mapID, targetW.instance) or nil
    local inZone = p ~= nil and p.x >= 0 and p.x <= 1 and p.y >= 0 and p.y <= 1
    local dist = same and ns.Geo.Distance(player.wx, player.wy, targetW.wx, targetW.wy) or nil
    f.nearMode = VM.PreviewNear(f.nearMode, inZone, dist)
    if not f.nearMode then farPlayer, player = player, nil end
  end
  return player, farPlayer
end

-- Karte wählen: kurze Wege über Zonengrenzen bleiben auf einer Zone, sonst gemeinsame Karte
local function chooseMap(o, player, targetW)
  local mapID = o.mapID
  if player and targetW and player.instance == targetW.instance and C_Map and C_Map.GetBestMapForUnit then
    local ok, pm = pcall(C_Map.GetBestMapForUnit, "player")
    if ok and pm and pm ~= o.mapID then
      local function inside(p) return p and p.x >= 0 and p.x <= 1 and p.y >= 0 and p.y <= 1 end
      mapID = VM.ChooseMap({
        targetMap = o.mapID, playerMap = pm,
        playerOnTarget = inside(toMap(player, o.mapID, targetW.instance)),
        targetOnPlayer = inside(toMap(targetW, pm, player.instance)),
        common = VM.CommonMap(chainOf(pm), chainOf(o.mapID)),
      })
    end
  end
  return mapID
end

-- Ausschnitt: alle Punkte pts im Bild; gibt die Ansicht v (scale, offX, offY, mapW, mapH) zurück
local function fitView(f, o, H, info, mapID, mapInst, target, player, pts, legs)
  -- Ausschnitt ruhig halten: gleiche Karte, gleiches Ziel, gleiche Route und der Spieler noch
  -- gut im Bild → nicht neu einpassen (sonst springt die Karte bei jeder Aktualisierung)
  local key = string.format("%s:%.4f:%.4f:%d:%d", mapID, target.x, target.y, #legs, o.width)
  -- selbst gezoomt/verschoben (Spieltest): diese Ansicht behalten, bis das Ziel, die Karte oder die
  -- Breite wechselt oder der Spieler per Rechtsklick zurücksetzt
  f.targetKey, f.layerW, f.layerH = string.format("%s:%.4f:%.4f", o.mapID, o.x, o.y), info.layerW, info.layerH
  local m = f.manual
  if m and (m.targetKey ~= f.targetKey or m.mapID ~= mapID or m.width ~= o.width) then f.manual, m = nil, nil end
  local v = m and m.view or f.view
  local keep = m ~= nil or (v and v.key == key and not f.forceRefit)
  if keep and f.playerOn and not m then
    local pp = toMap(player, mapID, mapInst)
    local px, py = pp.x * v.mapW + v.offX, pp.y * v.mapH - v.offY
    keep = px >= 12 and px <= o.width - 12 and py >= MP.PAD_TOP and py <= MP.HEIGHT - 12
  end
  if not keep then
    local zoom = MP.ZOOM
    if H and H.GetZoneSize then
      local okZ, zw = pcall(H.GetZoneSize, H, mapID)
      zoom = VM.ZoomFrac(okZ and zw or nil, MP.MIN_YARDS, MP.ZOOM)
    end
    -- nie stärker als ~1,25× vergrößern: sonst wird die Kartengrafik verwaschen
    zoom = math.max(zoom, o.width / (info.layerW * MP.MAX_SCALE))
    local scale, ox, oy, fits = VM.FitViewport(info.layerW, info.layerH, o.width, MP.HEIGHT, pts, MP.PAD, zoom, MP.PAD_TOP)
    v = { key = key, scale = scale, offX = ox, offY = oy, fits = fits,
          mapW = info.layerW * scale, mapH = info.layerH * scale }
    f.view, f.refitAt = v, GetTime and GetTime() or 0
  end
  f.forceRefit = false
  if m then f.view = v end
  return v
end

-- Kartengrafik: Kacheln im Maßstab der Ansicht
local function placeTiles(f, info, v)
  local scale, offX, offY = v.scale, v.offX, v.offY
  local mapW, mapH = v.mapW, v.mapH
  f.mapW, f.mapH, f.offX, f.offY = mapW, mapH, offX, offY
  f.holder:ClearAllPoints()
  f.holder:SetPoint("TOPLEFT", f, "TOPLEFT", offX, offY)
  f.holder:SetSize(mapW, mapH)
  for i = 1, info.count do
    local col, row = (i - 1) % info.cols, math.floor((i - 1) / info.cols)
    local t = f.tiles[i]
    t:ClearAllPoints()
    t:SetSize(info.tileW * scale, info.tileH * scale)
    t:SetPoint("TOPLEFT", f.holder, "TOPLEFT", col * info.tileW * scale, -row * info.tileH * scale)
  end
end

local function drawRevealed(f, mapID, info, scale)
  -- ganze Zone aufgedeckt (ohne die Erkundungsgrafiken ist eine Classic-Zone leeres Pergament):
  -- eigene Tabelle ns.RevealData je Kartengrafik (Data/Reveal.lua, aus Forever-Daten erzeugt);
  -- fehlt die Grafik dort, wenigstens das bereits Erkundete von der Spiel-API
  f.ov = f.ov or {}
  for _, t in ipairs(f.ov) do t:Hide() end
  local now = GetTime and GetTime() or 0
  if f.ovMap ~= mapID or now - (f.ovAt or 0) > 30 then
    local list
    local artID
    if C_Map and C_Map.GetMapArtID then
      local okA, a = pcall(C_Map.GetMapArtID, mapID)
      artID = okA and a or nil
    end
    if artID and ns.RevealData and ns.RevealData[artID] then
      list = VM.RevealInfos(ns.RevealData[artID])
    elseif C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures then
      local okE, l = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapID)
      list = okE and type(l) == "table" and l or nil
    end
    f.ovList, f.ovMap, f.ovAt = list or {}, mapID, now
  end
  local n = 0
  for _, e in ipairs(f.ovList) do
    for _, tile in ipairs(VM.OverlayTiles(e, info.tileW, info.tileH)) do
      n = n + 1
      local t = f.ov[n]
      if not t then
        t = f.holder:CreateTexture(nil, "ARTWORK", nil, 1)
        f.ov[n] = t
      end
      t:SetTexture(tile.file, nil, nil, "TRILINEAR")
      t:SetTexCoord(0, tile.right, 0, tile.bottom)
      t:ClearAllPoints()
      t:SetSize(tile.w * scale, tile.h * scale)
      t:SetPoint("TOPLEFT", f.holder, "TOPLEFT", tile.x * scale, -tile.y * scale)
      t:Show()
    end
  end
end

local function drawAreas(f, o, H, mapID, mapInst, place)
  -- Fundgebiete (liegen auf der Zielzone; auf größerer Karte umrechnen)
  releasePool(f, "areaTex")
  local area = texPool(f, "areaTex", "ARTWORK", 0)
  for _, p in ipairs(o.areas or {}) do
    local q = p
    if mapID ~= o.mapID then q = H and toMap(ns.Geo.ZonePoint(H, o.mapID, p.x, p.y), mapID, mapInst) end
    -- Farbe der Quest wie in „Nebenbei“ und auf der großen Karte (Spieltest: hier war alles orange)
    if q then place(area(Theme.TEX.dot, 18, Theme.RGBA(p.color or "areaRed", 0.5)), q) end
  end
end

local function drawRoute(f, legs, place, mapW, mapH)
  -- Route: dünne durchgehende Linie je Abschnitt in der Farbe der Reiseart (mit dezenter
  -- dunkler Kante), kleine Ringe an Flugmeistern/Anlegestellen
  releasePool(f, "routeTex")
  local dot = texPool(f, "routeTex", "OVERLAY", 1)
  f.lines = f.lines or { used = 0 }
  for i = 1, #f.lines do f.lines[i]:Hide() end
  f.lines.used = 0
  f.liveLines = {}
  local function line(a, b, r, g, bl, alpha, thick)
    if not f.overlay.CreateLine then return false end
    f.lines.used = f.lines.used + 1
    local ln = f.lines[f.lines.used]
    if not ln then
      -- ungerade = dunkle Kante, gerade = Farblinie; beide unter Ringen und Spielerpfeil
      ln = f.overlay:CreateLine(nil, "OVERLAY", nil, (f.lines.used % 2 == 1) and -2 or -1)
      f.lines[f.lines.used] = ln
    end
    ln:SetColorTexture(r, g, bl, alpha)
    ln:SetThickness(thick)
    ln:ClearAllPoints()
    ln:SetStartPoint("TOPLEFT", f.holder, a.x * mapW, -a.y * mapH)
    ln:SetEndPoint("TOPLEFT", f.holder, b.x * mapW, -b.y * mapH)
    ln:Show()
    return true
  end
  for _, l in ipairs(legs) do
    local r, g, b = Theme.RGBA(Theme.TravelColor(l.kind))
    line(l.a, l.b, 0, 0, 0, 0.25, 4)
    local drawn = line(l.a, l.b, r, g, b, 0.95, 2)
    -- Fußweg ab dem Spieler: Anfang folgt dem Pfeil (MP.UpdatePlayer)
    if drawn and l.fromPlayer then
      f.liveLines[#f.liveLines + 1] = f.lines[f.lines.used - 1]
      f.liveLines[#f.liveLines + 1] = f.lines[f.lines.used]
    end
    if not drawn then
      local dx, dy = (l.b.x - l.a.x) * mapW, (l.b.y - l.a.y) * mapH
      local n = math.min(120, math.floor(math.sqrt(dx * dx + dy * dy) / 7))
      for i = 1, n - 1 do
        local t = i / n
        place(dot(Theme.TEX.dot, 6, r, g, b, 0.95), { x = l.a.x + (l.b.x - l.a.x) * t, y = l.a.y + (l.b.y - l.a.y) * t })
      end
    end
    if l.kind ~= "walk" then
      place(dot(Theme.TEX.ring, 10, r, g, b, 1), l.a)
      place(dot(Theme.TEX.ring, 10, r, g, b, 1), l.b)
    end
  end
end

local function drawPatrols(f, o, mapID, mapInst, place, mapW, mapH)
  local dot = texPool(f, "routeTex", "OVERLAY", 1) -- dieselben Punkte wie die Route
  -- Laufwege herumlaufender NPCs: gepunktet in Gold (Nutzerwunsch)
  if ns.Patrol then
    local gr, gg, gb = Theme.RGBA("gold")
    for _, r in ipairs(o.patrols or {}) do
      for _, sg in ipairs(ns.Patrol.Segments(r)) do
        local a = toMap({ wx = sg.ax, wy = sg.ay, instance = sg.inst }, mapID, mapInst)
        local b = toMap({ wx = sg.bx, wy = sg.by, instance = sg.inst }, mapID, mapInst)
        if a and b then
          local dx, dy = (b.x - a.x) * mapW, (b.y - a.y) * mapH
          local n = math.min(60, math.max(1, math.floor(math.sqrt(dx * dx + dy * dy) / 6)))
          for i = 0, n - 1 do
            local t = i / n
            place(dot(Theme.TEX.dot, 3, gr, gg, gb, 0.85), { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t })
          end
        end
      end
    end
  end
end

local function updateHeader(f, o, player, targetW, eta)
  -- Kopfzeile
  f.zoneText:SetText(zoneName(o.mapID) or "")
  -- Zielkoordinaten dezent unten links (Spieltest)
  local coords = VM.Coords(o.x, o.y)
  f.coord.text:SetText(coords or "")
  f.coord:SetWidth(math.ceil(f.coord.text:GetStringWidth() or 0) + 12)
  f.coord:SetShown(coords ~= nil)
  -- drinnen und nah am Ziel: die Karte hilft dort kaum – sagen, wo es ist (wie Zygor)
  local nearInside = player and targetW and player.instance == targetW.instance and IsIndoors
    and ns.Geo.Readable(IsIndoors()) and ns.Geo.Distance(player.wx, player.wy, targetW.wx, targetW.wy) <= MP.INDOOR_NEAR
  -- Gasthaus/gelernt drinnen (Spieltest): Hinweis statt Zone – die steht schon unter dem NPC-Namen,
  -- und so wird nichts mit „…“ abgeschnitten
  local label = ns.ViewModel.IndoorLabel({ inn = o.inn, indoor = o.indoor, nearInside = nearInside and true, eta = eta })
  f.zoneText:SetShown(label == nil)
  f.etaText:SetText(label or (eta and ns.Geo.FormatTime(eta) or ""))
end

-- o: mapID, x, y (Ziel 0–1 auf seiner Zone), areas (0–1 auf der Zielzone), width, live
-- Rückgabe false, wenn es keine Kartengrafik gibt (Instanz, neue Zone …)
function MP.Show(f, o)
  f.lastOpts = o
  f:SetWidth(o.width)
  local H = hbd()
  local targetW = H and ns.Geo.ZonePoint(H, o.mapID, o.x, o.y)
  local player = (o.live and H) and ns.Geo.PlayerPoint(H) or nil
  local farPlayer
  player, farPlayer = nearOrFar(f, o, player, targetW)

  local mapID = chooseMap(o, player, targetW)
  local info = tilesFor(f, mapID)
  local mapInst = instanceOf(mapID)
  local target = (mapID == o.mapID) and { x = o.x, y = o.y } or toMap(targetW, mapID, mapInst)
  if not (info and target) and mapID ~= o.mapID then
    mapID = o.mapID
    info, mapInst, target = tilesFor(f, mapID), instanceOf(mapID), { x = o.x, y = o.y }
  end
  if not info then f:Hide(); return false end
  f.mapID, f.mapInst = mapID, mapInst

  -- Punkte, die ins Bild müssen
  local pts = { target }
  local legs, eta = {}, nil
  f.playerOn = player and player.instance == mapInst and toMap(player, mapID, mapInst) ~= nil
  if f.playerOn then
    pts[#pts + 1] = toMap(player, mapID, mapInst)
    legs, eta = routeLegs(player, targetW, mapID, mapInst)
    for _, l in ipairs(legs) do pts[#pts + 1] = l.a; pts[#pts + 1] = l.b end
  elseif farPlayer then
    -- nur Zielort: Wegzeit trotzdem oben rechts zeigen
    local _, e = routeLegs(farPlayer, targetW, mapID, mapInst)
    eta = e
  end

  local v = fitView(f, o, H, info, mapID, mapInst, target, player, pts, legs)
  placeTiles(f, info, v)
  local mapW, mapH = v.mapW, v.mapH
  drawRevealed(f, mapID, info, v.scale)
  local function place(t, p) t:SetPoint("CENTER", f.holder, "TOPLEFT", p.x * mapW, -p.y * mapH) end
  drawAreas(f, o, H, mapID, mapInst, place)
  drawRoute(f, legs, place, mapW, mapH)
  drawPatrols(f, o, mapID, mapInst, place, mapW, mapH)
  local dot = texPool(f, "routeTex", "OVERLAY", 1)
  place(dot(Theme.TEX.ring, 16, Theme.RGBA("gold")), target)
  updateHeader(f, o, player, targetW, eta)
  MP.UpdatePlayer(f)
  f:Show()
  return true
end

function MP.UpdatePlayer(f)
  local H = hbd()
  if not (f.playerOn and f.mapID and f.mapW and H) then f.player:Hide() return end
  local p = toMap(ns.Geo.PlayerPoint(H), f.mapID, f.mapInst)
  if not p then f.player:Hide() return end
  local px, py = p.x * f.mapW + f.offX, p.y * f.mapH - f.offY
  local w, h = f:GetWidth() or 0, MP.HEIGHT
  -- aus dem Ausschnitt gelaufen: neu einpassen – nur wenn der Ausschnitt vorher alles zeigen
  -- konnte (sonst ergäbe es dasselbe Bild) und höchstens alle REFIT_SEC Sekunden
  local now = GetTime and GetTime() or 0
  local out = px < 4 or px > w - 4 or py < MP.PAD_TOP - 8 or py > h - 4
  if out and not f.manual and f.view and f.view.fits and f.lastOpts and not f.refitting
     and now - (f.refitAt or 0) >= MP.REFIT_SEC then
    f.refitting, f.forceRefit = true, true
    pcall(MP.Show, f, f.lastOpts)
    f.refitting = false
    return
  end
  f.player:ClearAllPoints()
  f.player:SetPoint("CENTER", f.holder, "TOPLEFT", p.x * f.mapW, -p.y * f.mapH)
  -- Spieltest Gadgetzan: die Linie wird nur bei Routenänderung gezeichnet; ihr Anfang blieb beim Laufen
  -- stehen und zeigte nicht mehr vom Pfeil zum Ring
  for _, ln in ipairs(f.liveLines or {}) do ln:SetStartPoint("TOPLEFT", f.holder, p.x * f.mapW, -p.y * f.mapH) end
  if f.player.SetRotation then
    local facing = ns.Geo.PlayerFacing()
    if facing then pcall(f.player.SetRotation, f.player, facing) end
  end
  f.player:Show()
end
