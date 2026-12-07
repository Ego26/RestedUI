-- Schriftwahl (Spec 2026-12-07 Aussehen/Schriftart): feste Schriften, LibSharedMedia, Rückfälle
local function load()
  local oldCF, oldUI = _G.CreateFrame, _G.UIParent
  _G.CreateFrame, _G.UIParent = nil, nil -- kein Font-Preloader in Theme.lua
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Theme.lua", ns)
  T.loadAddonFile("RestedUI/Fonts.lua", ns)
  _G.CreateFrame, _G.UIParent = oldCF, oldUI
  return ns
end

-- LibSharedMedia-Attrappe: names in Listenreihenfolge, paths[name] = Datei
local function lsm(names, paths)
  return {
    List = function(_, kind) return kind == "font" and names or {} end,
    Fetch = function(_, kind, name) return kind == "font" and paths[name] or nil end,
  }
end

-- Messung wie im Spiel (/rui fonts, Forever): fehlende Zeichen zeichnet der Client als dasselbe Kästchen, egal
-- welche Schrift – einzeln 9 breit, zehn am Stück 99. Echte Zeichen: 3 + Bytes je Zeichen. coincide: echte
-- Zeichen, die einzeln zufällig so breit sind wie das Kästchen (ganze Pixel), am Stück aber nicht.
local function metric(NOTDEF, missing, coincide, mono)
  local miss, same = {}, {}
  for _, ch in ipairs(missing or {}) do miss[ch] = true end
  for _, ch in ipairs(coincide or {}) do same[ch] = true end
  miss[NOTDEF] = true
  return function(text)
    local n, total, last = 0, 0, nil
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
      n, last = n + 1, ch
      total = total + ((mono or miss[ch]) and 9.9 or (#ch + 3))
    end
    if n == 1 and (miss[last] or same[last] or mono) then return 9 end
    return math.floor(total + 0.5)
  end
end

local function values(list)
  local t = {}
  for i, e in ipairs(list) do t[i] = e.value end
  return table.concat(t, ",")
end

local function withFont(path, fn)
  local old = _G.STANDARD_TEXT_FONT
  _G.STANDARD_TEXT_FONT = path
  local ok, err = pcall(fn)
  _G.STANDARD_TEXT_FONT = old
  if not ok then error(err, 0) end
end

return {
  ["Path: auto folgt dem Aussehen"] = function()
    local ns = load()
    T.eq(ns.Fonts.Path("auto", "bold", "modern"), ns.Theme.FONT.bold)
    withFont("Fonts\\FRIZQT__.TTF", function()
      T.eq(ns.Fonts.Path("auto", "bold", "blizzard"), "Fonts\\FRIZQT__.TTF")
    end)
  end,

  ["Path: Friz nimmt die Spielschrift des Clients (ruRU)"] = function()
    local ns = load()
    withFont("Fonts\\FRIZQT___CYR.TTF", function()
      T.eq(ns.Fonts.Path("friz", "regular", "modern"), "Fonts\\FRIZQT___CYR.TTF")
    end)
    withFont(nil, function()
      T.eq(ns.Fonts.Path("friz", "regular", "modern"), "Fonts\\FRIZQT__.TTF")
    end)
  end,

  ["Path: Arial Narrow, Inter je Schnitt"] = function()
    local ns = load()
    T.eq(ns.Fonts.Path("arialn", "bold"), "Fonts\\ARIALN.TTF")
    T.eq(ns.Fonts.Path("inter", "semibold", "blizzard"), ns.Theme.FONT.semibold)
    T.eq(ns.Fonts.Path("inter", nil, "modern"), ns.Theme.FONT.regular)
  end,

  ["Path: verschwundene LSM-Schrift fällt auf auto zurück"] = function()
    local ns = load()
    local gone = lsm({}, {})
    withFont("Fonts\\FRIZQT__.TTF", function()
      T.eq(ns.Fonts.Path("lsm:Gone", "regular", "blizzard", gone), "Fonts\\FRIZQT__.TTF")
    end)
    T.eq(ns.Fonts.Path("lsm:X", "regular", "modern"), ns.Theme.FONT.regular)
    T.eq(ns.Fonts.Path("kaputt", "regular", "modern"), ns.Theme.FONT.regular)
    T.eq(ns.Fonts.Path(nil, "regular", "modern"), ns.Theme.FONT.regular)
    T.eq(ns.Fonts.Path("lsm:Expressway", "bold", "modern", lsm({}, { Expressway = "Fonts\\exp.ttf" })),
      "Fonts\\exp.ttf")
  end,

  ["Faces: feste Schriften, dann LSM ohne Morpheus und ohne Doppelte"] = function()
    local ns = load()
    local m = lsm({ "Expressway", "Morpheus", "MORPHEUS2", "Friz Quadrata TT", "Arial Narrow", "Accidental" }, {
      Expressway = "Interface\\AddOns\\SharedMedia\\exp.ttf", Morpheus = "Fonts\\MORPHEUS.TTF",
      MORPHEUS2 = "Fonts\\m2.ttf", ["Friz Quadrata TT"] = "Fonts\\FRIZQT__.TTF",
      ["Arial Narrow"] = "Fonts/ARIALN.TTF", Accidental = "Interface\\AddOns\\SharedMedia\\acc.ttf",
    })
    local list = ns.Fonts.Faces(m)
    T.eq(values(list), "auto,inter,friz,arialn,lsm:Accidental,lsm:Expressway")
    T.eq(list[1].text, "Passend zum Aussehen")
    T.eq(list[3].text, "Friz Quadrata")
    T.eq(list[5].text, "Accidental")
    T.eq(values(ns.Fonts.Faces(nil)), "auto,inter,friz,arialn")
  end,
  -- Review #8: ruRU/koKR/zhCN – LibSharedMedias „Friz“ zeigt auf die Client-Schrift (andere Datei)
  ["Faces: Client-Schrift nicht doppelt (ruRU)"] = function()
    local ns = load()
    local m = lsm({ "Friz Quadrata TT", "Expressway" }, {
      ["Friz Quadrata TT"] = "Fonts\\FRIZQT___CYR.TTF", Expressway = "Fonts\\exp.ttf" })
    withFont("Fonts\\FRIZQT___CYR.TTF", function()
      T.eq(values(ns.Fonts.Faces(m)), "auto,inter,friz,arialn,lsm:Expressway")
    end)
  end,
  -- Nutzerwunsch: Schriften, die die Buchstaben der Spielsprache nicht zeigen (Harry P: keine Umlaute,
  -- Kästchen), fliegen aus der Liste. Fehlendes Zeichen = gleich breit wie ein Zeichen, das keine Schrift
  -- hat (Ersatzkästchen), oder 0 breit.
  ["Covers: deutsche Schrift braucht Umlaute"] = function()
    local ns = load()
    local NOTDEF = ns.Fonts.NOTDEF
    local function font(missing, mono) return metric(NOTDEF, missing, nil, mono) end
    T.eq(ns.Fonts.Covers(font({})), true)
    T.eq(ns.Fonts.Covers(font({ "ä", "ö", "ü", "ß", "Ä", "Ö", "Ü" })), false, "Harry P: keine Umlaute")
    T.eq(ns.Fonts.Covers(font({ "a", "b", "e", "m" })), false, "Symbolschrift ohne Buchstaben")
    T.eq(ns.Fonts.Covers(font({ "–" })), false, "MoK: ein einziges fehlendes Zeichen reicht (nur, was alles zeigt)")
    T.eq(ns.Fonts.Covers(font({}, true)), nil, "gleich breite Zeichen: unklar → bleibt")
    T.eq(ns.Fonts.Covers(function() return 0 end), nil, "nicht geladen: unklar → bleibt")
    T.eq(ns.Fonts.Covers(function() return nil end), nil, "nicht messbar")
  end,

  -- Spieltest /rui fonts: Breiten kommen in ganzen Pixeln, das Kästchen ist bei fast jeder Schrift 9 breit –
  -- Expressways a, b, E, e, ä, ö, ü auch. Zehn am Stück trennen sie (Kästchen 476 bei 64, „ä“ 357).
  ["Covers: einzeln zufällig so breit wie das Kästchen heißt nicht fehlend"] = function()
    local ns = load()
    local same = { "a", "b", "E", "e", "q", "Z", "z", "?", "ä", "ö", "ü" }
    local ok, info = ns.Fonts.Covers(metric(ns.Fonts.NOTDEF, nil, same))
    T.eq(ok, true, "Expressway: " .. table.concat(info.misses, ""))
  end,

  ["Covers: Englisch prüft nur lateinische Buchstaben"] = function()
    local ns = load()
    _G.GetLocale = function() return "enUS" end
    local NOTDEF = ns.Fonts.NOTDEF
    local ok, err = pcall(function()
      T.eq(ns.Fonts.Covers(metric(NOTDEF, { "ä" })), true)
    end)
    _G.GetLocale = function() return "deDE" end
    if not ok then error(err, 0) end
  end,

  ["Faces: Schriften ohne die Buchstaben fallen raus, die gewählte bleibt"] = function()
    local ns = load()
    local m = lsm({ "Harry P", "Expressway", "MoK" }, {
      ["Harry P"] = "Fonts/harry.ttf", Expressway = "Fonts/exp.ttf", MoK = "Fonts/mok.ttf" })
    local covers = function(path) return path ~= "Fonts/harry.ttf" and path ~= "Fonts/mok.ttf" end
    T.eq(values(ns.Fonts.Faces(m, covers)), "auto,inter,friz,arialn,lsm:Expressway")
    T.eq(values(ns.Fonts.Faces(m, covers, "lsm:MoK")), "auto,inter,friz,arialn,lsm:Expressway",
      "gewählte, aber untauglich: auch raus (gezeichnet wird dann „Passend“)")
    -- Nutzerwunsch „nur Schriften, die alles gut darstellen“: unklar = nicht in der Liste
    T.eq(values(ns.Fonts.Faces(m, function() return nil end)), "auto,inter,friz,arialn",
      "unklar: fremde Schriften raus, feste bleiben")
    T.eq(values(ns.Fonts.Faces(m, function() return nil end, "lsm:MoK")), "auto,inter,friz,arialn,lsm:MoK",
      "gewählte, noch unklar (lädt): bleibt")
  end,
  -- ruRU/koKR/zhCN: Inter und Arial Narrow haben keine kyrillischen/CJK-Zeichen → auch die festen Einträge
  ["Faces: feste Schriften ohne die Zeichen der Sprache fallen raus"] = function()
    local ns = load()
    local covers = function(path) return path ~= ns.Fonts.Path("arialn", "regular", "modern") end
    T.eq(values(ns.Fonts.Faces(nil, covers)), "auto,inter,friz")
    T.eq(values(ns.Fonts.Faces(nil, covers, "arialn")), "auto,inter,friz,arialn", "gewählte bleibt")
  end,
  -- „alles gut darstellen“: jedes Zeichen, das RestedUI in der Sprache schreibt, nicht nur Buchstaben
  ["Covers: auch die Satzzeichen der Texte („ “ … –)"] = function()
    local ns = load()
    local NOTDEF = ns.Fonts.NOTDEF
    local function without(list) return metric(NOTDEF, list) end
    T.eq(ns.Fonts.Covers(without({ "„", "“" })), false, "ohne deutsche Anführungszeichen")
    T.eq(ns.Fonts.Covers(without({ "…", "–" })), false)
    T.eq(ns.Fonts.Covers(without({ "·", "7" })), false, "Ziffern zählen")
    T.eq(ns.Fonts.Covers(without({ "√", "≈" })), true, "nicht benutzt: egal")
  end,
  -- /rui fonts: was die Messung im Spiel sieht (Spieltest: Expressway & Co. fehlten trotz vollständiger Datei)
  ["Covers liefert die Einzelheiten der Messung"] = function()
    local ns = load()
    local NOTDEF = ns.Fonts.NOTDEF
    local ok, info = ns.Fonts.Covers(metric(NOTDEF, { "ä", "ö" }))
    T.eq(ok, false)
    T.eq(info.nd, 9); T.eq(info.wi, 4); T.eq(info.ww, 4)
    T.eq(table.concat(info.misses, ""), "äö")
    local _, info2 = ns.Fonts.Covers(function() return 0 end)
    T.eq(info2.reason, "unloaded")
  end,
  -- Spieltest: „2002“ wurde nicht übernommen – der Client hat die Datei nicht und zeichnet Friz Quadrata
  -- (/rui fonts: jede Breite wie bei Friz). Gleiche Buchstabenbreiten = dieselbe Schrift.
  ["SameFont: jede Buchstabenbreite gleich heißt dieselbe Schrift"] = function()
    local ns = load()
    local friz = function(t) return #t * 7 + (t:byte(1) % 5) end
    T.eq(ns.Fonts.SameFont(friz, friz), true)
    T.eq(ns.Fonts.SameFont(function(t) if t == "W" then return 99 end return friz(t) end, friz), false,
      "ein Buchstabe anders: eigene Schrift")
    T.eq(ns.Fonts.SameFont(function() return 0 end, friz), false, "nicht geladen: nicht entscheiden")
    T.eq(ns.Fonts.SameFont(friz, function() return nil end), false)
  end,
}
