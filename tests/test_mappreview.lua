-- Kartenvorschau (MP.Show): Karte, Route, Ringe, Fundgebiete, Laufwege und Kopfzeile mit Attrappen
-- für HereBeDragons und C_Map. Zone 1 = Welt 0–1000 Yards, Nachbarzone 3 = 1000–2000, Kontinent 2 = 0–4000.

-- merkt sich Punkte, Größe, Text, Sichtbarkeit und Linienenden
local function rec()
  local o = { points = {}, shown = true }
  local set = {
    SetPoint = function(self, ...) self.points[#self.points + 1] = { ... } end,
    ClearAllPoints = function(self) rawset(self, "points", {}) end,
    SetSize = function(self, w, h) rawset(self, "w", w); rawset(self, "h", h) end,
    SetWidth = function(self, w) rawset(self, "w", w) end,
    GetWidth = function(self) return rawget(self, "w") or 0 end,
    SetText = function(self, t) rawset(self, "label", t) end,
    Show = function(self) rawset(self, "shown", true) end,
    Hide = function(self) rawset(self, "shown", false) end,
    SetShown = function(self, on) rawset(self, "shown", on and true or false) end,
    SetStartPoint = function(self, ...) rawset(self, "from", { ... }) end,
    SetEndPoint = function(self, ...) rawset(self, "to", { ... }) end,
    SetVertexColor = function(self, ...) rawset(self, "color", { ... }) end,
    SetColorTexture = function(self, ...) rawset(self, "color", { ... }) end,
    SetTexture = function(self, p) rawset(self, "tex", p) end,
    SetAlpha = function(self, a) rawset(self, "alpha", a) end,
  }
  return setmetatable(o, { __index = function(_, k)
    if set[k] then return set[k] end
    if not k:find("^%u") then return nil end -- Datenfelder (f.manual, f.view …) sind anfangs leer
    if k:find("^Create") then return function() return rec() end end
    if k:find("^Get") then return function() return 0 end end
    return function() end
  end })
end

local ZONE = { [1] = { x0 = 0, size = 1000 }, [2] = { x0 = 0, size = 4000 }, [3] = { x0 = 1000, size = 1000 } }

-- w: Welt des Tests (player, bestMap, route, eta, textures)
local function scene(w, o)
  local names = { "CreateFrame", "UIParent", "GetLocale", "LibStub", "C_Map", "GetTime", "IsIndoors" }
  local old = {}
  for _, k in ipairs(names) do old[k] = _G[k] end
  local H = {
    GetWorldCoordinatesFromZone = function(_, x, y, map) local z = ZONE[map]; return z.x0 + x * z.size, y * z.size, 0 end,
    GetZoneCoordinatesFromWorld = function(_, wx, wy, map) local z = ZONE[map]; return (wx - z.x0) / z.size, wy / z.size end,
    GetZoneSize = function(_, map) return ZONE[map].size, ZONE[map].size * 2 / 3 end,
    GetPlayerWorldPosition = function() if w.player then return w.player.wx, w.player.wy, 0 end end,
  }
  _G.CreateFrame = function() return rec() end
  _G.UIParent = rec()
  _G.GetLocale = function() return "deDE" end
  _G.LibStub = function() return H end
  _G.GetTime = function() return 100 end
  _G.IsIndoors = nil
  _G.C_Map = {
    GetMapInfo = function(id) return { name = "Zone" .. id, parentMapID = id ~= 2 and 2 or 0 } end,
    GetBestMapForUnit = function() return w.bestMap or 1 end,
    GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end,
    GetMapArtLayerTextures = function() return w.textures or { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 } end,
  }
  local ns = {}
  local ok, res = pcall(function()
    for _, f in ipairs({ "RestedUI/Locale.lua", "RestedUI/Core.lua", "RestedUI/Theme.lua", "RestedUI/Fonts.lua",
                         "RestedUI/UI/Widgets.lua", "RestedUI/Nav/Geo.lua", "RestedUI/Nav/Patrol.lua",
                         "RestedUI/UI/ViewModel.lua", "RestedUI/UI/MapPreview.lua" }) do
      T.loadAddonFile(f, ns)
    end
    ns.Navigator = { leg = 1, GetState = function() return { route = w.route and { legs = w.route }, eta = w.eta } end }
    local f = ns.MapPreview:Create(rec())
    local shown = ns.MapPreview.Show(f, o)
    return { f = f, shown = shown, ns = ns }
  end)
  for _, k in ipairs(names) do _G[k] = old[k] end
  T.truthy(ok, tostring(res))
  return res.f, res.shown, res.ns
end

local function pt(wx, wy) return { wx = wx, wy = wy, instance = 0 } end

-- Spieler 100 Yards vor dem Ziel: erst zu Fuß, dann ein Flug
local function nearWorld()
  return {
    player = pt(400, 450),
    route = { { kind = "walk", to = pt(450, 450) }, { kind = "fly", from = pt(450, 450), to = pt(500, 500) } },
    eta = 90,
  }
end

local function opts(extra)
  local o = { mapID = 1, x = 0.5, y = 0.5, width = 300, live = true, areas = { { x = 0.6, y = 0.6 } } }
  for k, v in pairs(extra or {}) do o[k] = v end
  return o
end

return {
  ["Vorschau nah: Linie je Abschnitt, Ringe an Flugabschnitten und am Ziel, Wegzeit oben"] = function()
    local f, shown, ns = scene(nearWorld(), opts())
    T.eq(shown, true); T.eq(f.shown, true)
    T.eq(f.mapID, 1, "Zielzone")
    T.eq(f.playerOn, true)
    T.eq(f.lines.used, 4, "je Abschnitt dunkle Kante und Farblinie")
    T.eq(f.routeTex.used, 3, "zwei Ringe am Flug, einer am Ziel")
    T.eq(f.areaTex.used, 1, "ein Fundgebiet")
    T.eq(f.zoneText.label, "Zone1")
    T.eq(f.zoneText.shown, true)
    T.eq(f.etaText.label, ns.Geo.FormatTime(90))
    T.eq(f.coord.text.label, "50.0, 50.0")
    T.eq(f.player.shown, true, "Spielerpfeil")
  end,

  -- Ausschnitt: Ziel und Spieler liegen im Bild
  ["Vorschau nah: Ziel und Spieler im Ausschnitt"] = function()
    local f = scene(nearWorld(), opts())
    local function inView(x, y)
      local px, py = x * f.mapW + f.offX, y * f.mapH - f.offY
      return px >= 0 and px <= 300 and py >= 0 and py <= 128
    end
    T.truthy(inView(0.5, 0.5), "Ziel im Bild")
    T.truthy(inView(0.4, 0.45), "Spieler im Bild")
    T.eq(f.holder.w, f.mapW); T.eq(f.holder.h, f.mapH)
    T.eq(f.tiles[1].w, 256 * f.view.scale, "Kacheln im Maßstab")
  end,

  -- weit weg (Spieltest): nur der Zielort, ohne Spieler und Linie; die Wegzeit steht trotzdem oben
  ["Vorschau weit weg: nur Zielort, Wegzeit bleibt"] = function()
    local w = nearWorld()
    w.player = pt(3500, 3500)
    local f, shown, ns = scene(w, opts())
    T.eq(shown, true)
    T.eq(not f.playerOn, true, "ohne Spieler")
    T.eq(f.lines.used, 0)
    T.eq(f.routeTex.used, 1, "nur der Ziel-Ring")
    T.eq(f.etaText.label, ns.Geo.FormatTime(90))
    T.eq(f.player.shown, false)
  end,

  ["Vorschau ohne Kartengrafik: nichts zeigen"] = function()
    local w = nearWorld()
    w.textures = {}
    local f, shown = scene(w, opts())
    T.eq(shown, false)
    T.eq(f.shown, false)
  end,

  -- Laufweg eines wandernden NPCs: goldene Punkte entlang der Strecke
  ["Vorschau: Laufweg gepunktet"] = function()
    local plain = scene(nearWorld(), opts()).routeTex.used
    local f = scene(nearWorld(), opts({ patrols = { { instance = 0, points = { pt(480, 480), pt(520, 480) } } } }))
    T.truthy(f.routeTex.used > plain, "Punkte für den Laufweg")
  end,

  -- Gasthaus: Hinweis statt Zonenname
  ["Vorschau im Gasthaus: Hinweis mit Wegzeit statt Zone"] = function()
    local f, _, ns = scene(nearWorld(), opts({ inn = true }))
    T.eq(f.zoneText.shown, false)
    T.eq(f.etaText.label, ns.L.MAP_INN .. " · " .. ns.Geo.FormatTime(90))
  end,

  -- Spieler steht in der Nachbarzone, das Ziel liegt nicht auf ihrer Karte: gemeinsame Karte (Kontinent)
  ["Vorschau über Zonengrenze: gemeinsame Karte"] = function()
    local w = nearWorld()
    w.player, w.bestMap = pt(1500, 500), 3
    local f = scene(w, opts())
    T.eq(f.mapID, 2, "Kontinent")
    T.eq(f.playerOn, true)
  end,
  -- Reddit: Deckkraft wirkte nur auf die Ränder – der Kartenausschnitt folgt jetzt dem Regler
  ["Deckkraft: Kartenbild folgt dem Fenster"] = function()
    local f, shown, ns = scene(nearWorld(), opts())
    T.eq(shown, true)
    ns.MapPreview.SetTileAlpha(f, 0.4)
    -- ganzes Kartenbild: Grundkacheln und erkundete Gebiete hängen beide an holder (Spieltest: die bunten
    -- erkundeten Flächen blieben voll deckend)
    T.eq(f.holder.alpha, 0.4)
    T.truthy(#f.tiles > 0)
    for _, t in ipairs(f.tiles) do T.truthy(t.alpha == nil or t.alpha == 1, "Kachel nicht doppelt ausblenden") end
  end,
  -- Spieltest: der graue Grund unter den Kacheln blieb deckend
  ["Deckkraft: Grund der Karte folgt der Kartenfläche"] = function()
    local f, shown, ns = scene(nearWorld(), opts())
    T.eq(shown, true)
    ns.MapPreview.SetCardAlpha(f, 0.16)
    T.near(f.bg.color[4], 0.16, nil, "Grund wie die Karte")
  end,

  -- Spieltest Gadgetzan: die Linie zeigte nicht zum Ring – sie wurde nur bei Routenänderung gezeichnet, der Pfeil
  -- lief weiter, ihr Anfang blieb stehen. Der erste Fußweg beginnt jetzt immer am Spielerpfeil.
  ["Vorschau: Linie beginnt beim Laufen weiter am Spielerpfeil"] = function()
    local w = nearWorld()
    local f, _, ns = scene(w, opts())
    local old = _G.LibStub
    _G.LibStub = function() return {
      GetZoneCoordinatesFromWorld = function(_, wx, wy, map) local z = ZONE[map]; return (wx - z.x0) / z.size, wy / z.size end,
      GetPlayerWorldPosition = function() return w.player.wx, w.player.wy, 0 end } end
    w.player = pt(420, 400)
    local ok, err = pcall(ns.MapPreview.UpdatePlayer, f)
    _G.LibStub = old
    T.truthy(ok, tostring(err))
    local x, y = 0.42 * f.mapW, -0.4 * f.mapH
    for i = 1, 2 do -- dunkle Kante und Farblinie des Fußwegs
      T.near(f.lines[i].from[3], x, 1e-6); T.near(f.lines[i].from[4], y, 1e-6)
    end
    T.near(f.lines[3].from[3], 0.45 * f.mapW, 1e-6, "Flug beginnt weiter am Flugmeister")
    T.near(f.lines[1].to[3], 0.45 * f.mapW, 1e-6, "Ende bleibt")
  end,
}
