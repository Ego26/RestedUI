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
}
