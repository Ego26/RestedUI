local ADDON, ns = ...

-- Umlaute in RestedXPs deutschen Texten (Spieltest: „Toeten Mountain Lions“). RestedXPs deDE-Übersetzung
-- schreibt ae/oe/ue; wir ändern beim Anzeigen nur Wörter aus dieser festen Liste (aus RestedXPs
-- locale/deDE.lua), damit Namen („Raene“, „Michael“) und Englisch („Quest“, „Plaguelands“) bleiben.
local Umlaut = {}
ns.Umlaut = Umlaut

local WORDS = {
  aendern = "ändern", aendert = "ändert", aenderung = "änderung", ankuendigungen = "ankündigungen",
  aufraeumen = "aufräumen", auswaehlen = "auswählen", auszuwaehlen = "auszuwählen",
  duesterbruch = "düsterbruch", einfuegen = "einfügen", erbstuecken = "erbstücken", erfuellst = "erfüllst",
  faehigkeiten = "fähigkeiten", fluege = "flüge", fuehren = "führen", fuer = "für", groesse = "größe",
  hinzufuegen = "hinzufügen", hoeher = "höher", laesst = "lässt", loesch = "lösch", loeschen = "löschen",
  markokapazitaet = "markokapazität", muell = "müll", naechste = "nächste", naehe = "nähe",
  oeffnen = "öffnen", oeffnest = "öffnest", oestliche = "östliche", optionsmenue = "optionsmenü",
  pestlaender = "pestländer", praerequisiten = "prärequisiten", schriftgroesse = "schriftgröße",
  temporaer = "temporär", toeten = "töten", ueber = "über", ueberfluessige = "überflüssige",
  ueberlevelte = "überlevelte", ueberspring = "überspring", ueberspringen = "überspringen",
  ueberspringt = "überspringt", uebersprungen = "übersprungen", ungueltig = "ungültig",
  unvollstaendigen = "unvollständigen", unvollstaendiger = "unvollständiger", veraendern = "verändern",
  verfuegbar = "verfügbar", verfuegbare = "verfügbare", verkuendigen = "verkündigen",
  verkuendigt = "verkündigt", verkuendigungen = "verkündigungen", verlaesst = "verlässt",
  verschluesselten = "verschlüsselten", verwuesteten = "verwüsteten", waehlt = "wählt",
  zuruecksetzen = "zurücksetzen",
}

-- string.upper kennt keine UTF-8-Umlaute
local function upperDE(s)
  return (s:upper():gsub("ä", "Ä"):gsub("ö", "Ö"):gsub("ü", "Ü"))
end

local function fixWord(w)
  local repl = WORDS[w:lower()]
  if not repl then return nil end
  if w == w:upper() and #w > 1 then return upperDE(repl) end
  if w:sub(1, 1) == w:sub(1, 1):upper() then
    -- erstes Zeichen kann ein Umlaut sein (2 Bytes)
    local first = repl:match("^[\192-\223][\128-\191]") or repl:sub(1, 1)
    return upperDE(first) .. repl:sub(#first + 1)
  end
  return repl
end

local active = type(GetLocale) == "function" and GetLocale() == "deDE"

function Umlaut.Fix(text)
  if not active or type(text) ~= "string" or text == "" then return text end
  return (text:gsub("%a+", fixWord))
end
