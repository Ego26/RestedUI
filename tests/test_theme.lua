local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  return ns.Theme
end

return {
  ["Hex liefert ffRRGGBB aus der Spec"] = function()
    local Th = load()
    T.eq(Th.Hex("gold"), "ffe6b24c")
    T.eq(Th.Hex("bg"), "ff0b0b0f")
    T.eq(Th.Hex("onGold"), "ff1d1405")
    T.eq(Th.Hex("warnBg"), "ff1f1410")
  end,

  -- frei gewählte Farben (Pfeil) als „rrggbb“ gespeichert
  ["RGBHex und HexRGB rechnen hin und zurück, ungültig → nil"] = function()
    local Th = load()
    T.eq(Th.RGBHex(1, 0x57 / 255, 0x22 / 255), "ff5722")
    T.eq(Th.RGBHex(0, 0, 0), "000000")
    local r, g, b = Th.HexRGB("ff5722")
    T.eq(r, 1); T.near(g, 0x57 / 255, 1e-9); T.near(b, 0x22 / 255, 1e-9)
    T.eq(Th.HexRGB("gold"), nil); T.eq(Th.HexRGB(nil), nil); T.eq(Th.HexRGB("ff57"), nil)
  end,

  ["C enthält 0-1-Floats"] = function()
    local c = load().C.gold
    T.near(c[1], 0xe6 / 255); T.near(c[2], 0xb2 / 255); T.near(c[3], 0x4c / 255); T.eq(c[4], 1)
  end,

  ["alle Tokens vorhanden"] = function()
    local C = load().C
    for _, k in ipairs({ "bg", "border", "card", "sep", "text", "muted", "gold", "onGold", "turnin", "accept", "warn", "warnBg", "surface" }) do
      T.truthy(C[k], "Token " .. k)
    end
  end,

  ["TaskStyle hat Rückfall und Glyphen für turnin/accept"] = function()
    local Th = load()
    T.eq(Th.TaskStyle.turnin.glyph, "?")
    T.eq(Th.TaskStyle.accept.glyph, "!")
    T.eq(Th.TaskStyle.accept.color, "accept")
    -- wie im Spiel: „?“ (Abgeben) gelb-gold wie „!“, nicht grün (Spieltest)
    T.eq(Th.TaskStyle.turnin.color, "accept")
    T.eq(Th.Style("gibtsnicht").glyph, "•")
    T.eq(Th.Style("kill").color, "gold")
  end,

  ["Schriften werden beim Laden vorgeladen (sonst bleiben Texte beim ersten Login leer)"] = function()
    local used, texted = {}, 0
    local oldCF, oldUI = _G.CreateFrame, _G.UIParent
    _G.UIParent = {}
    _G.CreateFrame = function()
      return {
        SetPoint = function() end, SetSize = function() end,
        CreateFontString = function()
          return {
            SetAllPoints = function() end,
            SetFont = function(_, path) used[path] = true; return true end,
            SetText = function() texted = texted + 1 end,
          }
        end,
      }
    end
    local ok, err = pcall(load)
    _G.CreateFrame, _G.UIParent = oldCF, oldUI
    T.truthy(ok, tostring(err))
    local Th = load()
    for _, path in pairs(Th.FONT) do T.truthy(used[path], "vorgeladen: " .. path) end
    -- Spielschriften der Schriftwahl (Friz Quadrata, Arial Narrow) ebenso
    T.truthy(used["Fonts\\FRIZQT__.TTF"] or used[_G.STANDARD_TEXT_FONT], "Friz Quadrata vorgeladen")
    T.truthy(used["Fonts\\ARIALN.TTF"], "Arial Narrow vorgeladen")
    T.eq(texted, 5)
  end,

  ["SetSkin blizzard: Spielfarben, Spielfarben der Aufgaben bleiben"] = function()
    local Th = load()
    T.eq(Th.Skin(), "modern", "vor SetSkin")
    Th.SetSkin("blizzard")
    T.eq(Th.Hex("gold"), "ffffd100"); T.eq(Th.Hex("text"), "ffffffff"); T.eq(Th.Hex("muted"), "ffa0a0a0")
    T.eq(Th.Hex("bg"), "ff06060a"); T.eq(Th.Hex("border"), "ff8f8f8f"); T.eq(Th.Hex("sep"), "ff8a6f24")
    T.eq(Th.Hex("turnin"), "ff4ade80"); T.eq(Th.Hex("warn"), "fffb923c"); T.eq(Th.Hex("ship"), "ff60a5fa")
    local r, g, b = Th.RGBA("gold")
    T.near(r, 1); T.near(g, 0xd1 / 255); T.near(b, 0)
    T.eq(Th.Skin(), "blizzard"); T.eq(Th.IsBlizzard(), true)
  end,

  -- Review #2: Spec „Überschriften gold“ – eigene Farbe für Titel, in Modern unverändert
  ["Überschriften: Modern wie Text/gedämpft, Blizzard gold"] = function()
    local Th = load()
    T.eq(Th.Hex("heading"), Th.Hex("text")); T.eq(Th.Hex("headingMuted"), Th.Hex("muted"))
    Th.SetSkin("blizzard")
    T.eq(Th.Hex("heading"), "ffffd100"); T.eq(Th.Hex("headingMuted"), "ffffd100")
    Th.SetSkin("modern")
    T.eq(Th.Hex("heading"), "fffafafa")
  end,

  -- Spieltest: Schrittzahl auf den goldenen Kartenpunkten war gold auf gold
  ["Blizzard: Text auf Gold bleibt dunkel"] = function()
    local Th = load()
    Th.SetSkin("blizzard")
    T.eq(Th.Hex("onGold"), "ff1d1405")
  end,

  ["SetSkin: Unbekanntes und modern ergeben die heutigen Farben"] = function()
    local Th = load()
    local C = Th.C
    Th.SetSkin("blizzard")
    Th.SetSkin("bogus")
    T.eq(Th.Skin(), "modern"); T.eq(Th.IsBlizzard(), false)
    T.eq(Th.Hex("gold"), "ffe6b24c"); T.eq(Th.Hex("bg"), "ff0b0b0f")
    T.eq(Th.C, C, "dieselbe Tabelle (Module halten Verweise)")
    T.near(Th.C.gold[1], 0xe6 / 255)
  end,

  ["Pfade zeigen auf Addon-Medien"] = function()
    local Th = load()
    T.eq(Th.TEX.r14, "Interface\\AddOns\\RestedUI\\Media\\Textures\\r14")
    T.eq(Th.FONT.semibold, "Interface\\AddOns\\RestedUI\\Media\\Fonts\\Inter-SemiBold.ttf")
  end,

  ["Logo-Texturen: K3 und kleine Fassung S1"] = function()
    local Th = load()
    T.eq(Th.TEX.logo, "Interface\\AddOns\\RestedUI\\Media\\Textures\\logo")
    T.eq(Th.TEX.logoSmall, "Interface\\AddOns\\RestedUI\\Media\\Textures\\logo-small")
  end,

  -- Spieltest: Aktionskacheln bunter; Discord nur in Markenfarben (Blurple, Weiß)
  ["Kachelfarben: Discord-Blurple, Türkis, Weiß; Lichtschein-Textur"] = function()
    local Th = load()
    T.eq(Th.Hex("discord"), "ff5865f2")
    T.eq(Th.Hex("teal"), "ff2dd4bf")
    T.eq(Th.Hex("white"), "ffffffff")
    T.truthy(Th.TEX.glow and Th.TEX.glow:find("glow", 1, true), "glow")
    T.truthy(Th.Icon("discord"):find("icon_discord", 1, true))
  end,

  ["Farben für Schiff, Zeppelin und Tram"] = function()
    local Th = load()
    T.eq(Th.Hex("ship"), "ff60a5fa")
    T.eq(Th.Hex("zeppelin"), "ffa78bfa")
    T.eq(Th.Hex("tram"), "ff9ca3af")
    T.eq(Th.TravelColor("walk"), "gold")
    T.eq(Th.TravelColor("fly"), "turnin")
    T.eq(Th.TravelColor("ship"), "ship")
  end,
  -- Teil 6: einheitlicher Symbolsatz aus eigenen Texturen
  ["jede Aufgaben-Art hat ein eigenes Symbol, das als Datei existiert"] = function()
    local Th = load()
    -- accept/turnin bleiben Inter-Glyphen „!“/„?“ im selben Kästchen
    for _, kind in ipairs({ "talk", "complete", "kill", "collect", "fly", "hearth", "home",
                            "goto", "vendor", "train", "xp", "done", "interact" }) do
      local st = Th.Style(kind)
      T.truthy(st.texture, "Symbol für " .. kind)
      T.truthy(st.texture:find("RestedUI\\Media\\Textures\\icon_", 1, true), "eigene Textur für " .. kind)
      local file = st.texture:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/") .. ".tga"
      local f = io.open(file, "rb")
      T.truthy(f, "Datei " .. file)
      if f then f:close() end
    end
    T.eq(Th.Style("gibtsnicht").texture, nil)
  end,
}
