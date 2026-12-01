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
    T.eq(Th.Style("gibtsnicht").glyph, "•")
    T.eq(Th.Style("kill").color, "gold")
  end,

  ["Pfade zeigen auf Addon-Medien"] = function()
    local Th = load()
    T.eq(Th.TEX.r14, "Interface\\AddOns\\RestedUI\\Media\\Textures\\r14")
    T.eq(Th.FONT.semibold, "Interface\\AddOns\\RestedUI\\Media\\Fonts\\Inter-SemiBold.ttf")
  end,
}
