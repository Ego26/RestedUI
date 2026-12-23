-- Platz im Guide schützen (Spieltest 45-46 Tanaris, auch ohne RestedUI: RestedXP liest den Guide nach /reload
-- abwechselnd in zwei Fassungen ein – andere Schritt-Kennungen, 48 statt 52 Schritte –, findet den gemerkten
-- Schritt nicht und springt über die Nummer weiter, bis in den nächsten Guide)
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/GuidePlace.lua", ns)
  return ns.GuidePlace
end

local function st(id, ...)
  local els = {}
  for i, t in ipairs({ ... }) do els[i] = { tag = t.tag, questId = t.q, text = t.text } end
  return { stepId = id, elements = els }
end
local function talk(npc) return { tag = "nil", text = "Sprich mit |cRXP_FRIENDLY_" .. npc .. "|r" } end
local function acc(q, text) return { tag = "accept", q = q, text = text } end
local function run(place) return { tag = "subzone", text = "Lauf nach " .. place } end

-- Fassung A (80 eingelesen): mit Dunemaul-Schritt; Fassung B: ohne ihn, alle Kennungen verschoben
local A = {
  st(101, talk("Pozzik")), st(106, run("Gadgetzan")), st(111, talk("Bilgenritzel"), acc(7, "Dunemaul Dues")),
  st(118, run("Gadgetzan")), st(122, talk("Gimblethorn")),
}
local B = {
  st(201, talk("Pozzik")), st(206, run("Gadgetzan")), st(210, run("Gadgetzan")), st(214, talk("Gimblethorn")),
}

return {
  ["Kennung gilt noch: nichts zu tun"] = function()
    local GP = load()
    local place = GP.Remember(A, 5)
    T.eq(place.stepId, 122)
    T.eq(GP.Find(A, place), nil, "RestedXP hat den Schritt selbst gefunden")
  end,

  ["Andere Fassung: derselbe Schritt über seinen Inhalt"] = function()
    local GP = load()
    T.eq(GP.Find(B, GP.Remember(A, 5)), 4, "Gimblethorn ist in Fassung B Schritt 4")
    T.eq(GP.Find(A, GP.Remember(B, 4)), 5, "und zurück")
  end,

  ["Gleicher Inhalt mehrmals: der mit passendem Vorgänger, sonst der nächste zur alten Stelle"] = function()
    local GP = load()
    T.eq(GP.Find(B, GP.Remember(A, 2)), 2, "Lauf nach Gadgetzan nach Pozzik")
    T.eq(GP.Find(B, GP.Remember(A, 4)), 3, "Lauf nach Gadgetzan nach dem Dunemaul-Schritt → näher an Stelle 4")
  end,

  ["Schritt gibt es in der Fassung nicht: zum Vorgänger, RestedXP läuft von dort weiter"] = function()
    local GP = load()
    T.eq(GP.Find(B, GP.Remember(A, 3)), 2, "Dunemaul fehlt in B → Lauf nach Gadgetzan davor")
    local lone = { st(300, talk("Niemand")) }
    T.eq(GP.Find(lone, GP.Remember(A, 3)), nil, "weder Schritt noch Vorgänger: nichts verstellen")
  end,

  ["Gleiche Kennung, anderer Inhalt: der Inhalt zählt"] = function()
    local GP = load()
    local place = GP.Remember(A, 5)
    local clash = { st(201, talk("Pozzik")), st(122, run("Gadgetzan")), st(214, talk("Gimblethorn")) }
    T.eq(GP.Find(clash, place), 3)
  end,

  ["Inhalt ohne Farbcodes, Schritte ohne Inhalt werden nicht gemerkt"] = function()
    local GP = load()
    T.eq(GP.Sig(st(1, talk("Pozzik"))), GP.Sig(st(2, { tag = "nil", text = "Sprich mit Pozzik" })))
    T.eq(GP.Remember({ { stepId = 1, elements = {} } }, 1), nil)
    T.eq(GP.Remember(A, 9), nil)
  end,
}
