local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Text.lua", ns)
  return ns.Text
end

return {
  ["Plain: Farbcodes, RestedXP-Farbmarken und Symbole fallen weg"] = function()
    local X = load()
    T.eq(X.Plain("|cFFFF5722Bloodscalp Trolle|r"), "Bloodscalp Trolle")
    T.eq(X.Plain("Sprecht mit |cRXP_FRIENDLY_Zimmix Sputterspark|r"), "Sprecht mit Zimmix Sputterspark")
    T.eq(X.Plain("|T132905:0|t[Seidenstoff]"), "[Seidenstoff]")
    T.eq(X.Plain(nil), "")
    T.eq(X.Plain(12), "12")
  end,

  ["Trim: Leerraum vorn und hinten"] = function()
    local X = load()
    T.eq(X.Trim("  a b \n"), "a b")
    T.eq(X.Trim(nil), "")
  end,

  ["MapName: Name der Karte, nil ohne Karte oder Spiel-API"] = function()
    local X = load()
    local old = _G.C_Map
    _G.C_Map = { GetMapInfo = function(id)
      if id == 1434 then return { name = "Schlingendorntal" } end
      if id == 666 then error("kaputt") end
    end }
    local a, b, c, d = X.MapName(1434), X.MapName(1), X.MapName(nil), X.MapName(666)
    _G.C_Map = nil
    local e = X.MapName(1434)
    _G.C_Map = old
    T.eq(a, "Schlingendorntal"); T.eq(b, nil); T.eq(c, nil); T.eq(d, nil, "Fehler der API"); T.eq(e, nil, "ohne API")
  end,

  ["Testlader lädt Text.lua mit, wie das Spiel vor den anderen Dateien"] = function()
    local ns = {}
    T.loadAddonFile("RestedUI/Party.lua", ns)
    T.truthy(ns.Text and ns.Text.Plain, "ns.Text fehlt")
  end,
}
