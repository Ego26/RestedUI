local function load(locale)
  _G.GetLocale = function() return locale or "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Umlaut.lua", ns)
  return ns.Umlaut
end

-- Spieltest: „Toeten Mountain Lions“ – RestedXPs deutsche Übersetzung schreibt ae/oe/ue. Nur Wörter
-- aus einer festen Liste (aus RestedXPs deDE-Datei), Groß-/Kleinschreibung bleibt; Namen wie
-- „Raene“, „Michael“ oder „Quest“ bleiben unberührt.
return {
  ["Fix: bekannte Wörter mit Umlaut, Schreibweise bleibt"] = function()
    local U = load()
    T.eq(U.Fix("Toeten |cFFFF5555Mountain Lions|r"), "Töten |cFFFF5555Mountain Lions|r")
    T.eq(U.Fix("Schriftgroesse fuer das Fenster"), "Schriftgröße für das Fenster")
    T.eq(U.Fix("Ueberspringt Schritte"), "Überspringt Schritte")
    T.eq(U.Fix("TOETEN"), "TÖTEN")
    T.eq(U.Fix("Aendert die naechste Quest"), "Ändert die nächste Quest")
  end,

  ["Fix: fremde Wörter und Namen bleiben"] = function()
    local U = load()
    T.eq(U.Fix("Raene Wolfrenner und Michael bei der Quest"), "Raene Wolfrenner und Michael bei der Quest")
    T.eq(U.Fix("Feuer neue Abenteuer"), "Feuer neue Abenteuer")
    T.eq(U.Fix(nil), nil)
    T.eq(U.Fix(""), "")
  end,

  ["Fix: nur im deutschen Spiel"] = function()
    local U = load("enUS")
    T.eq(U.Fix("Toeten"), "Toeten")
  end,
}
