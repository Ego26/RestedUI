-- „Du bist schon da“ (Spieltest 43-44 Tanaris, Schritt 13: „Ruhestein nach Theramore, flieg nach Tanaris“ – man war
-- längst in Tanaris). Zygor überspringt so etwas selbst, RestedXP nur mit „.zoneskip“ im Guide.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/TravelStep.lua", ns)
  return ns.TravelStep
end

local FP = { "Gadgetzan, Tanaris", "Theramore, Dustwallow Marsh", "Feathermoon, Feralas", "Thalanaar, Feralas" }
local MAPS = { Tanaris = 1446, ["Dustwallow Marsh"] = 1445, Feralas = 1444 }
local function mapOf(zone) return MAPS[zone] end

local function step(...) return { elements = { ... } } end
local fly = function(loc) return { tag = "fly", location = loc } end

return {
  ["Ziel eines Reise-Schritts: Gebiet des Flugpunkts"] = function()
    local TS = load()
    T.eq(TS.Destination(step({ tag = "hs" }, { textOnly = true, text = "Sprich mit Baldruc" }, fly("TANARIS"), { tag = "goto" }), FP), "Tanaris")
    T.eq(TS.Destination(step(fly("GADGETZAN")), FP), "Tanaris", "Flugpunkt statt Gebiet")
    T.eq(TS.Destination(step(fly("FEATHERMOON")), FP), "Feralas")
    T.eq(TS.Destination(step(fly("THERAMORE"), fly("FERALAS")), FP), "Feralas", "letzter Flug zählt")
  end,

  ["Kein reiner Reise-Schritt oder Ziel unklar: nichts"] = function()
    local TS = load()
    T.eq(TS.Destination(step({ tag = "accept", questId = 1 }, fly("TANARIS")), FP), nil, "Quest im Schritt")
    T.eq(TS.Destination(step({ tag = "fp" }, fly("TANARIS")), FP), nil, "Flugpunkt lernen")
    T.eq(TS.Destination(step({ text = "+Kauf Essen" }, fly("TANARIS")), FP), nil, "Aufgabe zum Abhaken")
    T.eq(TS.Destination(step({ tag = "hs" }), FP), nil, "kein Flug")
    T.eq(TS.Destination(step(fly("ATLANTIS")), FP), nil, "unbekannter Flugpunkt")
    T.eq(TS.Destination(step(fly("A")), { "Ab, Feralas", "Ac, Tanaris" }), nil, "mehrdeutig")
  end,

  ["Hinweis nur an der Flugzeile: grüne Zeile mit Knopf"] = function()
    local TS = load()
    local L = { TRAVEL_THERE = "Du bist schon in %s", TRAVEL_SKIP = "Reise überspringen" }
    local stepRef = {}
    local h = TS.Hint({ ref = { tag = "fly", step = stepRef } }, function(s) return s == stepRef and "Tanaris" end, L)
    T.eq(h.met, true); T.eq(h.title, "Du bist schon in Tanaris"); T.eq(h.action.label, "Reise überspringen")
    T.eq(TS.Hint({ ref = { tag = "hs", step = stepRef } }, function() return "Tanaris" end, L), nil, "nur einmal, am Flug")
    T.eq(TS.Hint({ ref = { tag = "fly", step = stepRef } }, function() return nil end, L), nil)
    T.eq(TS.Hint({}, function() return "Tanaris" end, L), nil)
  end,

  ["Schon da: Gebiet des Ziels ist deins oder eins darüber"] = function()
    local TS = load()
    local s = step({ tag = "hs" }, fly("TANARIS"))
    T.eq(TS.AlreadyThere(s, FP, mapOf, { [1446] = true, [1414] = true }), 1446)
    T.eq(TS.AlreadyThere(s, FP, mapOf, { [1445] = true }), nil, "noch in Dustwallow")
    T.eq(TS.AlreadyThere(step({ tag = "accept", questId = 1 }), FP, mapOf, { [1446] = true }), nil)
  end,
}
