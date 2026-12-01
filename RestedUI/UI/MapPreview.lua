local ADDON, ns = ...

-- Kartenausschnitt in der Schrittkarte: echte Zonenkarte (C_Map-Kacheln), gezoomt auf das
-- Ziel, mit Zielring, Spielerpunkt und Fundgebieten. Klick öffnet die Weltkarte dort.
local MP = { HEIGHT = 110, ZOOM = 0.35 }
ns.MapPreview = MP

local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function edge(f, p1, p2, horizontal)
  local t = f:CreateTexture(nil, "OVERLAY", nil, 7)
  t:SetTexture(WHITE)
  t:SetVertexColor(Theme.RGBA("border"))
  t:SetPoint(p1); t:SetPoint(p2)
  if horizontal then t:SetHeight(1) else t:SetWidth(1) end
end

function MP:Create(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetHeight(MP.HEIGHT)
  if f.SetClipsChildren then f:SetClipsChildren(true) end
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetTexture(WHITE)
  f.bg:SetVertexColor(Theme.RGBA("surface"))
  f.holder = CreateFrame("Frame", nil, f)
  f.tiles = {}
  f.overlay = CreateFrame("Frame", nil, f)
  f.overlay:SetAllPoints(f.holder)
  f.overlay:SetFrameLevel(f.holder:GetFrameLevel() + 2)
  f.ring = f.overlay:CreateTexture(nil, "OVERLAY")
  f.ring:SetTexture(Theme.TEX.ring)
  f.ring:SetSize(20, 20)
  f.ring:SetVertexColor(Theme.RGBA("gold"))
  f.player = f.overlay:CreateTexture(nil, "OVERLAY", nil, 2)
  f.player:SetTexture(Theme.TEX.circle)
  f.player:SetSize(8, 8)
  f.player:SetVertexColor(Theme.RGBA("text"))
  f.areas = {}
  edge(f, "TOPLEFT", "TOPRIGHT", true); edge(f, "BOTTOMLEFT", "BOTTOMRIGHT", true)
  edge(f, "TOPLEFT", "BOTTOMLEFT", false); edge(f, "TOPRIGHT", "BOTTOMRIGHT", false)
  f:SetScript("OnClick", function(self)
    local id = self.mapID
    if not id then return end
    if OpenWorldMap then
      OpenWorldMap(id)
    elseif WorldMapFrame then
      if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
      if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(id) end
    end
  end)
  -- Spielerpunkt folgt dem Spieler (höchstens 2× pro Sekunde)
  C_Timer.NewTicker(0.5, function() if f:IsVisible() then MP.UpdatePlayer(f) end end)
  return f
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
    if t:SetTexture(fileID) == false then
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

-- Zeigt die Karte; false, wenn es für diese Karte keine Grafik gibt (Instanz, neue Zone …)
function MP.Show(f, mapID, x, y, areaPoints, width)
  f:SetWidth(width)
  if mapID ~= f.mapID then
    f.info = buildTiles(f, mapID)
    f.mapID = mapID
  end
  local info = f.info
  if not info then f:Hide() return false end
  local scale, offX, offY = VM.MapViewport(info.layerW, info.layerH, width, MP.HEIGHT, x, y, MP.ZOOM)
  local mapW, mapH = info.layerW * scale, info.layerH * scale
  f.mapW, f.mapH = mapW, mapH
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
  f.ring:ClearAllPoints()
  f.ring:SetPoint("CENTER", f.holder, "TOPLEFT", x * mapW, -y * mapH)
  for i, p in ipairs(areaPoints or {}) do
    local a = f.areas[i]
    if not a then
      a = f.overlay:CreateTexture(nil, "ARTWORK")
      a:SetTexture(Theme.TEX.dot)
      a:SetSize(18, 18)
      a:SetVertexColor(Theme.RGBA("warn", 0.35))
      f.areas[i] = a
    end
    a:ClearAllPoints()
    a:SetPoint("CENTER", f.holder, "TOPLEFT", p.x * mapW, -p.y * mapH)
    a:Show()
  end
  for i = #(areaPoints or {}) + 1, #f.areas do f.areas[i]:Hide() end
  MP.UpdatePlayer(f)
  f:Show()
  return true
end

function MP.UpdatePlayer(f)
  if not (f.mapID and f.mapW and C_Map and C_Map.GetPlayerMapPosition) then f.player:Hide() return end
  local ok, pos = pcall(C_Map.GetPlayerMapPosition, f.mapID, "player")
  local x, y
  if ok and pos then x, y = pos:GetXY() end
  if x and y and x > 0 and y > 0 then
    f.player:ClearAllPoints()
    f.player:SetPoint("CENTER", f.holder, "TOPLEFT", x * f.mapW, -y * f.mapH)
    f.player:Show()
  else
    f.player:Hide()
  end
end
