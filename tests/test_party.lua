-- Gruppe (Party Steps): was RestedXP von den Mitgliedern mitbekommt (Klasse, Stufe, XP, Guide, aktive
-- Schritte), im RestedUI-Fenster als Karte „Gruppe“ und als Fortschritt der anderen an den eigenen Aufgaben.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Party.lua", ns)
  return ns.Party, ns
end

local ME = { guide = "35-37 Desolace", index = 30 }

local function member(o)
  local m = { name = "Uranov", class = "WARLOCK", level = 36, xp = 40, isRxp = true, guide = "35-37 Desolace",
    steps = { { index = 30, text = "Tötet Untote Verheerer\nUntoter Verheerer getötet: 15/30\nVerheerer-Knochenstaub: 6/8" } } }
  for k, v in pairs(o or {}) do m[k] = v end
  return m
end

return {
  -- Review #13: Rückfallfarbe folgt dem Aussehen (war fest das Modern-Grau)
  ["ClassHex ohne Klasse: gedämpfte Farbe des Aussehens"] = function()
    local P, ns = load()
    T.eq(P.ClassHex(nil), "ff8b8b98", "ohne Theme")
    ns.Theme = { Hex = function(token) return token == "muted" and "ffa0a0a0" or "ff000000" end }
    T.eq(P.ClassHex(nil), "ffa0a0a0")
  end,

  ["Zeilen mit Zählern: Name, Stand, Ziel, fertig"] = function()
    local P = load()
    local lines = P.Lines("|cFFFFFFFFTötet|r Untote Verheerer\nUntoter Verheerer getötet: 15/30\nStaub: 8/8")
    T.eq(#lines, 2)
    T.eq(lines[1].name, "Untoter Verheerer getötet")
    T.eq(lines[1].have, 15); T.eq(lines[1].need, 30); T.eq(lines[1].done, false)
    T.eq(lines[2].done, true)
    T.eq(#P.Lines(nil), 0)
  end,

  ["Aktueller Schritt eines Mitglieds: kleinster nicht klebender"] = function()
    local P = load()
    T.eq(P.CurrentStep({ { index = 12, sticky = true }, { index = 31 }, { index = 30 } }).index, 30)
    T.eq(P.CurrentStep({ { index = 12, sticky = true } }).index, 12, "nur Klebende: dann der")
    T.eq(P.CurrentStep({}), nil)
  end,

  ["Gleicher Guide: gleich, zurück, voraus"] = function()
    local P = load()
    local same = P.Row(member(), ME)
    T.eq(same.status, "same")
    T.eq(#same.lines, 2, "Zähler des Mitglieds")
    local behind = P.Row(member({ steps = { { index = 28, text = "Holt den Brief ab" } } }), ME)
    T.eq(behind.status, "behind"); T.eq(behind.diff, 2); T.eq(behind.index, 28)
    T.eq(behind.text, "Holt den Brief ab")
    local ahead = P.Row(member({ steps = { { index = 33, text = "x" } } }), ME)
    T.eq(ahead.status, "ahead"); T.eq(ahead.diff, 3)
  end,

  ["Anderer Guide, ohne RestedXP, teilt nichts, Guide unbekannt"] = function()
    local P = load()
    local other = P.Row(member({ guide = "37-39 Hinterland", steps = { { index = 4, text = "x" } } }), ME)
    T.eq(other.status, "other"); T.eq(other.guide, "37-39 Hinterland"); T.eq(other.index, 4)
    -- nil in einer Tabelle überschreibt nichts: Felder ausdrücklich löschen
    local function without(m, ...) for _, k in ipairs({ ... }) do m[k] = nil end; return m end
    T.eq(P.Row(without(member({ isRxp = false }), "steps"), ME).status, "noRxp")
    T.eq(P.Row(without(member(), "steps"), ME).status, "silent")
    -- Guide noch nicht gemeldet: Schritt zeigen, aber kein „zurück/voraus“ behaupten
    local unknown = P.Row(without(member({ steps = { { index = 28, text = "x" } } }), "guide"), ME)
    T.eq(unknown.status, "unknown"); T.eq(unknown.index, 28)
  end,

  ["Etikett je Zustand"] = function()
    local P = load()
    T.eq(P.Label({ status = "same" }), "Same step")
    T.eq(P.Label({ status = "behind", diff = 1 }), "1 step behind")
    T.eq(P.Label({ status = "behind", diff = 2 }), "2 steps behind")
    T.eq(P.Label({ status = "ahead", diff = 3 }), "3 steps ahead")
    T.eq(P.Label({ status = "other" }), "Other guide")
    T.eq(P.Label({ status = "noRxp" }), "no RestedXP")
    T.eq(P.Label({ status = "unknown" }), nil)
  end,

  ["Fortschritt der anderen an meinen Aufgaben: nach Namen, sonst nach Reihenfolge"] = function()
    local P = load()
    local rows = {
      P.Row(member(), ME),
      P.Row(member({ name = "Mira", class = "HUNTER",
        steps = { { index = 30, text = "Untoter Verheerer getötet: 30/30\nVerheerer-Knochenstaub: 1/8" } } }), ME),
      P.Row(member({ name = "Fern", steps = { { index = 28, text = "Untoter Verheerer getötet: 3/30" } } }), ME),
    }
    local byName = P.TaskProgress(rows, { "Untoter Verheerer getötet", "Verheerer-Knochenstaub" })
    T.eq(#byName[1], 2, "nur Mitglieder auf demselben Schritt")
    T.eq(byName[1][1].name, "Uranov"); T.eq(byName[1][1].have, 15)
    T.eq(byName[1][2].name, "Mira"); T.eq(byName[1][2].done, true)
    T.eq(byName[2][2].have, 1)
    -- andere Spielsprache: gleiche Anzahl Ziele → nach Reihenfolge
    local en = P.TaskProgress({ P.Row(member({ steps = { { index = 30,
      text = "Undead Ravager slain: 15/30\nRavager Bone Dust: 6/8" } } }), ME) },
      { "Untoter Verheerer getötet", "Verheerer-Knochenstaub" })
    T.eq(en[2][1].have, 6)
  end,

  ["Zeile unter meiner Aufgabe: Namen in Klassenfarbe, fertig in Grün"] = function()
    local P = load()
    local hex = function(c) return c == "HUNTER" and "ffaad372" or "ff8788ee" end
    local text = P.ProgressText({ { name = "Uranov", class = "WARLOCK", have = 15, need = 30 },
      { name = "Mira", class = "HUNTER", have = 30, need = 30, done = true } }, hex, "ff4ade80")
    T.eq(text, "|cff8788eeUranov|r 15/30    |cffaad372Mira|r |cff4ade8030/30|r")
    T.eq(P.ProgressText({}, hex, "x"), nil)
  end,

  ["Zweite Zeile je Zustand: Ziele, Schritt mit Text, anderer Guide"] = function()
    local P = load()
    T.eq(P.StepLine(P.Row(member(), ME)), "Untoter Verheerer getötet  15/30\nVerheerer-Knochenstaub  6/8")
    T.eq(P.StepLine({ status = "behind", index = 28, text = "Holt den Brief ab" }), "Step 28 · Holt den Brief ab")
    T.eq(P.StepLine({ status = "unknown", index = 28 }), "Step 28")
    T.eq(P.StepLine({ status = "other", index = 4, guide = "37-39 Hinterland" }), "37-39 Hinterland · Step 4")
    T.eq(P.StepLine({ status = "noRxp" }), nil)
  end,

  ["Kopfzeile: wie viele mit RestedXP"] = function()
    local P = load()
    T.eq(P.Count({ { status = "same" }, { status = "noRxp" }, { status = "other" } }), "2 of 3 with RestedXP")
  end,
}
