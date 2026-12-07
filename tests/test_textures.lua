local function readTGA(path)
  local f = assert(io.open(path, "rb"), "missing " .. path)
  local data = f:read("*a")
  f:close()
  local idLen = data:byte(1)
  local imageType = data:byte(3)
  local w = data:byte(13) + data:byte(14) * 256
  local h = data:byte(15) + data:byte(16) * 256
  local bpp = data:byte(17)
  local function px(x, y)
    local o = 18 + idLen + (y * w + x) * 4
    return data:byte(o + 1), data:byte(o + 2), data:byte(o + 3), data:byte(o + 4) -- B,G,R,A
  end
  return { type = imageType, w = w, h = h, bpp = bpp, desc = data:byte(18), px = px, size = #data }
end

local function checkBase(path, size)
  size = size or 64
  local t = readTGA(path)
  T.eq(t.type, 2, "unkomprimiertes Truecolor")
  T.eq(t.bpp, 32, "32 Bit")
  T.eq(t.w, size); T.eq(t.h, size)
  T.eq(t.size, 18 + size * size * 4)
  return t
end

return {
  ["r14.tga: Ecke transparent, Mitte weiß deckend, Bogenende sichtbar"] = function()
    local t = checkBase("RestedUI/Media/Textures/r14.tga")
    local _, _, _, a = t.px(0, 0)
    T.eq(a, 0, "Ecke")
    local b, g, r, ac = t.px(32, 32)
    T.eq(b, 255); T.eq(g, 255); T.eq(r, 255); T.eq(ac, 255, "Mitte")
    local _, _, _, ae = t.px(14, 0)
    T.truthy(ae > 0, "Bogenende Alpha > 0")
  end,

  ["r10.tga und r9.tga existieren mit gleichem Format"] = function()
    checkBase("RestedUI/Media/Textures/r10.tga")
    checkBase("RestedUI/Media/Textures/r9.tga")
  end,

  ["circle.tga: Mitte deckend, Ecke transparent"] = function()
    local t = checkBase("RestedUI/Media/Textures/circle.tga")
    local _, _, _, a = t.px(32, 32)
    T.eq(a, 255)
    local _, _, _, c = t.px(0, 0)
    T.eq(c, 0)
    local _, _, _, e = t.px(2, 32)
    T.truthy(e > 0, "linker Rand mittig sichtbar")
  end,

  ["arrow.tga: Spitze oben deckend, Kerbe unten und Ecke transparent"] = function()
    local t = checkBase("RestedUI/Media/Textures/arrow.tga")
    -- Bildkoordinate (x, yOben) → px(x, 63 - yOben), Ursprung der TGA ist unten links
    local _, _, _, tip = t.px(32, 63 - 10)
    T.eq(tip, 255, "kurz unter der Spitze")
    local _, _, _, notch = t.px(32, 63 - 52)
    T.eq(notch, 0, "Kerbe")
    local _, _, _, corner = t.px(0, 0)
    T.eq(corner, 0, "Ecke")
    local _, _, _, wing = t.px(12, 63 - 55)
    T.truthy(wing > 0, "linker Flügel sichtbar")
  end,

  ["dot.tga: weicher Punkt, Mitte deckend, Rand fast durchsichtig"] = function()
    local t = checkBase("RestedUI/Media/Textures/dot.tga")
    local _, _, _, c = t.px(32, 32)
    T.truthy(c >= 240, "Mitte deckend")
    local _, _, _, e = t.px(32, 1)
    T.truthy(e < 40, "Rand weich")
    local _, _, _, k = t.px(0, 0)
    T.eq(k, 0, "Ecke")
  end,

  ["ring.tga: Ring deckend, Mitte und Ecke durchsichtig"] = function()
    local t = checkBase("RestedUI/Media/Textures/ring.tga")
    local _, _, _, c = t.px(32, 32)
    T.eq(c, 0, "Mitte")
    local _, _, _, r = t.px(32, 63 - 6)
    T.truthy(r >= 200, "Ring oben")
    local _, _, _, k = t.px(0, 0)
    T.eq(k, 0, "Ecke")
  end,
  -- Branding: Symbol K3 (64) und kleine Fassung S1 (32), erzeugt von branding/tools/brand.js
  -- Ursprung unten links (0x08) wie alle anderen Addon-Texturen: px(x, 63 - yOben)
  ["logo.tga: 64x64, Ursprung unten links, das rote X steht oben rechts"] = function()
    local t = checkBase("RestedUI/Media/Textures/logo.tga", 64)
    T.eq(t.desc, 0x08, "Ursprung unten links, 8 Alpha-Bits")
    local _, _, _, a = t.px(32, 32)
    T.eq(a, 255, "Mitte deckend")
    -- X der Route bei (73,16) im Raster 0..100 → Bildpunkt (47, 10) von oben
    local b, g, r = t.px(47, 63 - 10)
    T.truthy(r > g + 40 and r > b + 40, "X rotbraun oben rechts (nicht auf dem Kopf)")
  end,

  ["logo-small.tga: 32x32, Ecke transparent, Mitte deckend, Ursprung unten links"] = function()
    local t = checkBase("RestedUI/Media/Textures/logo-small.tga", 32)
    T.eq(t.desc, 0x08, "Ursprung unten links, 8 Alpha-Bits")
    local _, _, _, c = t.px(0, 0)
    T.eq(c, 0, "Ecke")
    local _, _, _, m = t.px(16, 16)
    T.eq(m, 255, "Mitte")
  end,

  ["Symbole für Tram und Schiff/Zeppelin (Pfeil unterwegs, Kartentooltip)"] = function()
    for _, n in ipairs({ "tram", "ship", "zeppelin" }) do
      local t = checkBase("RestedUI/Media/Textures/icon_" .. n .. ".tga")
      local _, _, _, a = t.px(0, 0)
      T.eq(a, 0, n .. ": Ecke transparent")
    end
  end,

  -- Spieltest: Schrittnummern auf der Weltkarte pixelig – der 64er-Kreis wurde auf ~18 Punkte verkleinert.
  -- Kreis als Symbol „disc“ in allen Pixelgrößen: Mitte deckend, Ecken leer, Rand geglättet
  ["Kreis für Kartennadeln (icon_disc) in allen Pixelgrößen, geglättet"] = function()
    for _, px in ipairs({ 12, 14, 16, 20, 24, 32 }) do
      local t = checkBase("RestedUI/Media/Textures/icon_disc_" .. px .. ".tga", px)
      local h = math.floor(px / 2)
      local _, _, _, mid = t.px(h, h)
      local _, _, _, corner = t.px(0, 0)
      T.eq(mid, 255, "Mitte " .. px); T.eq(corner, 0, "Ecke " .. px)
      local soft = false
      for x = 0, px - 1 do
        local _, _, _, a = t.px(x, h)
        if a > 0 and a < 255 then soft = true end
      end
      T.truthy(soft, "Rand geglättet " .. px)
    end
  end,

  -- Symbole 1:1 (W.ICON_PX): jedes Symbol in jeder Größe, sonst zeigt WoW ein leeres/grünes Feld
  ["Jedes Symbol in allen Pixelgrößen; Winkel ▾ für die Guide-Auswahl zeigt nach unten"] = function()
    local names = {}
    local p = io.popen('ls RestedUI/Media/Textures')
    for f in p:lines() do
      local n = f:match("^icon_(%a+)%.tga$")
      if n then names[#names + 1] = n end
    end
    p:close()
    T.truthy(#names >= 25, "Symbole gefunden: " .. #names)
    local found = false
    for _, n in ipairs(names) do
      if n == "caret" then found = true end
      for _, px in ipairs({ 12, 14, 16, 20, 24, 32 }) do
        checkBase("RestedUI/Media/Textures/icon_" .. n .. "_" .. px .. ".tga", px)
      end
    end
    T.truthy(found, "icon_caret")
    -- Spitze unten: unten Mitte deckend, oben Mitte leer (Zeilen von unten gespeichert)
    local t = checkBase("RestedUI/Media/Textures/icon_caret.tga")
    local _, _, _, bottom = t.px(32, 64 - 40)
    local _, _, _, top = t.px(32, 64 - 10)
    T.truthy(bottom > 200, "Spitze unten deckend: " .. bottom)
    T.eq(top, 0, "oben leer")
    checkBase("RestedUI/Media/Textures/r12.tga")
  end,
}
