-- Spieltest: Spiel „Southshore“, deutscher Guide „Süderstade“. Guide-Namen → Name des Clients über
-- die Gebiets-Nummer (C_Map.GetAreaInfo), nicht über feste Namen
local AREAS = { [271] = "Southshore", [1537] = "Ironforge", [809] = "Tore von Ironforge", [132] = "Das Coldridgetal" }

local function load(locale)
  _G.GetLocale = function() return locale or "deDE" end
  _G.C_Map = { GetAreaInfo = function(id) return AREAS[id] end }
  local ns = {}
  ns.PlaceNameData = { ["Süderstade"] = 271, ["Eisenschmiede"] = 1537, ["Tore von Eisenschmiede"] = 809,
                       ["Eisklammtal"] = 132, ["Unbekannt"] = 9999 }
  T.loadAddonFile("RestedUI/PlaceNames.lua", ns)
  return ns.PlaceNames
end

return {
  ["Fix: Guide-Name → Name des Clients"] = function()
    local P = load()
    T.eq(P.Fix("Bindet euren Ruhestein in Süderstade"), "Bindet euren Ruhestein in Southshore")
    T.eq(P.Fix("Fliegt nach Eisenschmiede."), "Fliegt nach Ironforge.")
  end,

  ["Fix: längster Name zuerst, Farbcodes davor zählen als Grenze"] = function()
    local P = load()
    T.eq(P.Fix("Lauft zu den Tore von Eisenschmiede"), "Lauft zu den Tore von Ironforge")
    T.eq(P.Fix("Reist nach |cRXP_PICK_Süderstade|r"), "Reist nach |cRXP_PICK_Southshore|r")
    T.eq(P.Fix("in |cFF00FF25Süderstade|r"), "in |cFF00FF25Southshore|r")
  end,

  ["Fix: nur ganze Wörter, Artikel des Client-Namens weg"] = function()
    local P = load()
    T.eq(P.Fix("Süderstades Gasthaus"), "Süderstades Gasthaus", "kein Teilwort")
    T.eq(P.Fix("Das Eisklammtalgebiet"), "Das Eisklammtalgebiet", "Teil eines längeren Worts")
    T.eq(P.Fix("Lauft durch das Eisklammtal"), "Lauft durch das Coldridgetal", "„Das“ des Client-Namens entfällt")
  end,

  ["Fix: unbekannte Nummer, leere Texte, andere Sprache"] = function()
    local P = load()
    T.eq(P.Fix("Geht nach Unbekannt"), "Geht nach Unbekannt")
    T.eq(P.Fix(nil), nil)
    T.eq(P.Fix(""), "")
    T.eq(load("enUS").Fix("Süderstade"), "Süderstade")
  end,
}
