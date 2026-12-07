-- Farmschritt „Farmt, bis ihr 57.500/76.100 Erfahrungspunkte in Stufe 37 seid“: eigener Stand und wie viele
-- Gegner noch fehlen (Nutzerwunsch, Zygor zeigt das auch)
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Quest/XPGoal.lua", ns)
  return ns.XPGoal, ns
end

-- Spieler-Werte für XPGoal:ForTask setzen; gibt eine Funktion zum Zurücksetzen zurück
local KEYS = { "UnitLevel", "UnitXP", "UnitXPMax", "GetXPExhaustion", "BreakUpLargeNumbers" }
local function player(level, cur, max, rested)
  local old = {}
  for i, k in ipairs(KEYS) do old[i] = _G[k] end
  _G.UnitLevel = function() return level end
  _G.UnitXP = function() return cur end
  _G.UnitXPMax = function() return max end
  _G.GetXPExhaustion = function() return rested end
  _G.BreakUpLargeNumbers = nil
  -- über die Liste, nicht pairs: nil-Werte sollen auch zurück (sonst bleibt die Attrappe für andere Tests)
  return function() for i, k in ipairs(KEYS) do _G[k] = old[i] end end
end

return {
  -- die vier Formen aus RestedXP: x XP in die Stufe, Anteil der Stufe, x XP vor der Stufe, Stufe erreichen
  ["Ziel je Form: XP in Stufe, Anteil, XP davor, Stufe erreichen"] = function()
    local X = load()
    local lvl, need = X.Need({ level = 37, xp = 57500 }, 76100)
    T.eq(lvl, 37); T.eq(need, 57500)
    lvl, need = X.Need({ level = 37, xp = 0.5 }, 76100)
    T.eq(lvl, 37); T.eq(need, 38050)
    lvl, need = X.Need({ level = 37, xp = -2000 }, 70000)
    T.eq(lvl, 36, "vor Stufe 37 heißt in Stufe 36"); T.eq(need, 68000)
    lvl, need = X.Need({ level = 37, xp = 0 }, 70000)
    T.eq(lvl, 36); T.eq(need, 70000, "die ganze Stufe 36")
  end,

  ["Stand in der Zielstufe: Leiste und Zahlen, ohne Kills keine geratene Mob-Zahl"] = function()
    local X = load()
    local s = X.Status({ level = 37, xp = 57500 }, { level = 37, cur = 41230, max = 76100, rested = 0 }, nil)
    T.eq(s.met, false)
    T.near(s.progress, 41230 / 57500, 1e-9)
    T.eq(s.detail, "41230 / 57500 XP")
    T.eq(s.tone, "gold")
  end,

  ["mit gemessenen Kills: noch ~N Mobs"] = function()
    local X = load()
    local s = X.Status({ level = 37, xp = 57500 }, { level = 37, cur = 41230, max = 76100, rested = 0 }, 1200)
    -- 16270 fehlen, 1200 je Kill → 14
    T.eq(s.detail, "41230 / 57500 XP · about 14 mobs left")
    s = X.Status({ level = 37, xp = 57500 }, { level = 37, cur = 57000, max = 76100, rested = 0 }, 1200)
    T.eq(s.detail, "57000 / 57500 XP · about 1 mob left")
  end,

  -- Erholt: doppelte XP, bis so viel verdient ist, wie der Erholungsbalken anzeigt (Bonus = Hälfte davon)
  ["Erholungsbonus senkt die Mob-Zahl"] = function()
    local X = load()
    T.eq(X.KillsLeft(12000, 0, 1000), 12)
    T.eq(X.KillsLeft(12000, 4000, 1000), 10, "2000 Bonus")
    T.eq(X.KillsLeft(12000, 50000, 1000), 6, "ganz erholt: doppelt")
    T.eq(X.KillsLeft(12000, 0, nil), nil)
    T.eq(X.KillsLeft(12000, 0, 0), nil)
  end,

  ["unter der Zielstufe: Stand der aktuellen Stufe, keine Mob-Zahl"] = function()
    local X = load()
    local s = X.Status({ level = 37, xp = 57500 }, { level = 36, cur = 12300, max = 68000, rested = 0 }, 1200)
    T.eq(s.detail, "Level 36: 12300 / 68000 XP")
    T.near(s.progress, 12300 / 68000, 1e-9)
  end,

  ["Ziel erreicht oder Stufe drüber: nichts (RestedXP hakt ab)"] = function()
    local X = load()
    T.eq(X.Status({ level = 37, xp = 57500 }, { level = 37, cur = 57500, max = 76100 }, 1200), nil)
    T.eq(X.Status({ level = 37, xp = 57500 }, { level = 38, cur = 10, max = 80000 }, 1200), nil)
    T.eq(X.Status({ level = 37, xp = 0 }, { level = 37, cur = 0, max = 76100 }, 1200), nil, "Stufe erreicht")
  end,

  -- Meldungen des Spiels: „%s stirbt, Ihr bekommt %d Erfahrung.“; erholt mit Zusatz „(%s EP %s Bonus)“;
  -- Quest-XP („Ihr bekommt %d Erfahrung.“) ist kein Kill
  ["Kill-XP aus der Chat-Meldung, Erholungsbonus abgezogen"] = function()
    local X = load()
    local kill = X.Patterns("%s dies, you gain %d experience.", "%s dies, you gain %d experience. (%s exp %s bonus)")
    T.eq(X.ParseKill("Ravasaur dies, you gain 1180 experience.", kill), 1180)
    T.eq(X.ParseKill("Ravasaur dies, you gain 2360 experience. (+1180 exp Rested bonus)", kill), 1180)
    T.eq(X.ParseKill("Ravasaur dies, you gain 1300 experience. (+120 group bonus)", kill), 1300)
    T.eq(X.ParseKill("You gain 4200 experience.", kill), nil, "Quest-XP")
    local de = X.Patterns("%s stirbt, Ihr bekommt %d Erfahrung.", "%s stirbt, Ihr bekommt %d Erfahrung. (%s EP %s Bonus)")
    T.eq(X.ParseKill("Raptor stirbt, Ihr bekommt 900 Erfahrung. (+450 EP Erholt Bonus)", de), 450)
    -- Platzhalter mit Position („%1$s“) wie in manchen Sprachen
    local pos = X.Patterns("%1$s stirbt, Ihr bekommt %2$d Erfahrung.", nil)
    T.eq(X.ParseKill("Raptor stirbt, Ihr bekommt 900 Erfahrung.", pos), 900)
  end,

  ["Mittel der letzten 5 Kills"] = function()
    local X = load()
    local g = X.New()
    T.eq(g:Average(), nil)
    g:AddKill(1000)
    T.eq(g:Average(), 1000)
    for _, v in ipairs({ 2000, 2000, 2000, 2000, 2000 }) do g:AddKill(v) end
    T.eq(g:Average(), 2000, "der erste fällt heraus")
  end,

  ["ForTask: liest den Spieler, Zahlen mit Tausenderpunkten des Spiels"] = function()
    local X = load()
    local restore = player(37, 41230, 76100, 0)
    _G.BreakUpLargeNumbers = function(n) return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
    local ok, s = pcall(X.ForTask, X, { xpGoal = { level = 37, xp = 57500 } })
    restore()
    T.truthy(ok, tostring(s))
    T.eq(s.detail, "41,230 / 57,500 XP")
    T.eq(X:ForTask({ kind = "note" }), nil)
    T.eq(X:ForTask({ xpGoal = { level = 37, xp = 57500 }, completed = true }), nil)
  end,
}
