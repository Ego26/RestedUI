local ADDON, ns = ...

-- Schriftwahl (Spec Aussehen/Schriftart): „Passend zum Aussehen“, Inter, Friz Quadrata, Arial Narrow und
-- Schriften, die andere Addons über LibSharedMedia teilen. Morpheus nie (Nutzerentscheid).
local Fonts = {}
ns.Fonts = Fonts

local FRIZ = "Fonts\\FRIZQT__.TTF"
local ARIALN = "Fonts\\ARIALN.TTF"
local FIXED = { "auto", "inter", "friz", "arialn" }
-- Spielschriften, die LibSharedMedia selbst mitbringt: stehen schon als feste Wahl da
local BUILTIN = { ["fonts\\frizqt__.ttf"] = true, ["fonts\\arialn.ttf"] = true }

function Fonts.LSM()
  return LibStub and LibStub("LibSharedMedia-3.0", true) or nil
end

local function normPath(p)
  return type(p) == "string" and p:lower():gsub("/", "\\") or ""
end

-- Friz Quadrata: die Spielschrift des Clients (auf ruRU/koKR/zhCN eine andere Datei mit passenden Zeichen)
local function friz() return STANDARD_TEXT_FONT or FRIZ end

-- face → Dateipfad; weight nur für Inter (Spielschriften haben keine Schnitte)
function Fonts.Path(face, weight, skin, lsm)
  if type(face) == "string" and face:sub(1, 4) == "lsm:" then
    local path = lsm and lsm.Fetch and lsm:Fetch("font", face:sub(5), true)
    if type(path) == "string" and path ~= "" then return path end
    face = "auto"
  end
  if face == "friz" then return friz() end
  if face == "arialn" then return ARIALN end
  if face ~= "inter" and skin == "blizzard" then return friz() end
  local F = ns.Theme.FONT
  return F[weight or "regular"] or F.regular
end

-- Zeigt eine Schrift alles, was RestedUI in der Spielsprache schreibt? (Nutzerwunsch: nur Schriften, die
-- alles gut darstellen.) Geprüft: lateinische Buchstaben, Ziffern, Satzzeichen, die Buchstaben der Sprache
-- und jedes Sonderzeichen der RestedUI-Texte („ “ – … ·). Eine Schrift zeichnet jedes fehlende Zeichen als
-- dasselbe Ersatzkästchen (oder gar nicht): fehlend = gleich breit wie ein Zeichen, das keine Schrift hat
-- (Privatbereich U+E000), oder 0 breit. measure(text) → Breite. true/false; nil = unklar (nicht geladen,
-- alle Zeichen gleich breit).
Fonts.RUN = 10
Fonts.NOTDEF = "\238\128\128"
local LETTERS = {
  deDE = "äöüßÄÖÜ", frFR = "éèàçêôùÉ", esES = "ñáéíóúÑ", esMX = "ñáéíóúÑ", itIT = "àèéìòù",
  ptBR = "ãõçáéêó", ruRU = "абвгджзклмнпрстуфцчшщыэюяАБВЖЯ", koKR = "가나다라한글", zhCN = "中文字体的是",
  zhTW = "中文字體的是",
}
local BASE = "AaBbEeMmQqWwZz0123456789.,:;!?()%+-/'"

local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"
local required, requiredFor
function Fonts.RequiredChars()
  local loc = GetLocale and GetLocale() or "enUS"
  if required and requiredFor == loc then return required end
  local set, list = {}, {}
  local function add(text, pattern)
    for ch in text:gmatch(pattern or UTF8) do
      if not set[ch] then set[ch] = true; list[#list + 1] = ch end
    end
  end
  add(BASE)
  add(LETTERS[loc] or "")
  local texts = ns.LOCALES and (ns.LOCALES[loc] or ns.LOCALES.enUS) or {}
  for _, v in pairs(texts) do
    if type(v) == "string" then add(v, "[\194-\244][\128-\191]*") end -- Sonderzeichen der Texte
  end
  required, requiredFor = list, loc
  return list
end

function Fonts.Covers(measure)
  local nd = measure(Fonts.NOTDEF)
  local wi, ww = measure("i"), measure("W")
  local info = { nd = nd, wi = wi, ww = ww, misses = {} }
  if type(nd) ~= "number" or type(wi) ~= "number" or type(ww) ~= "number" then
    info.reason = "unmeasurable"
    return nil, info
  end
  if wi <= 0 and ww <= 0 then info.reason = "unloaded"; return nil, info end -- Schrift noch nicht geladen
  -- alle Zeichen gleich breit: nicht zu unterscheiden
  if wi == ww and wi == nd then info.reason = "monospace"; return nil, info end
  -- Breiten kommen in ganzen Pixeln (Spieltest /rui fonts: Kästchen und Expressways „ä“ beide 9 bei 16). Einzeln
  -- gleich breit wie das Kästchen: zehn am Stück vergleichen, das trennt echte Zeichen (Kästchen 476 bei 64,
  -- Expressways „ä“ 357). Ein einziges fehlendes Zeichen reicht (Nutzerwunsch: nur, was alles zeigt).
  local ndRun
  for _, ch in ipairs(Fonts.RequiredChars()) do
    local w = measure(ch)
    if type(w) ~= "number" then info.reason = "unmeasurable"; return nil, info end
    local miss = w <= 0
    if w == nd then
      ndRun = ndRun or measure(Fonts.NOTDEF:rep(Fonts.RUN))
      miss = measure(ch:rep(Fonts.RUN)) == ndRun
    end
    if miss then info.misses[#info.misses + 1] = ch end
  end
  return #info.misses == 0, info
end

-- Zeichnet das Spiel zwei Schriften gleich? (Spieltest: „2002“ wurde nicht übernommen – der Client hat die Datei
-- nicht und nimmt Friz Quadrata; /rui fonts maß jede Breite wie bei Friz.) Jeder Buchstabe gleich breit →
-- true; nicht messbar oder 0 breit → false (nicht entscheiden)
local ALPHABET = "AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz"
function Fonts.SameFont(measureA, measureB)
  for ch in ALPHABET:gmatch(".") do
    local a, b = measureA(ch), measureB(ch)
    if type(a) ~= "number" or type(b) ~= "number" or a <= 0 or b <= 0 or a ~= b then return false end
  end
  return true
end

-- Auswahlliste { {value, text} } in Anzeige-Reihenfolge. covers(path) → true/false/nil (Fonts.Covers
-- über eine Messung). Fremde Schriften nur mit true; die gewählte (keep) auch, solange unklar (lädt noch).
-- Feste Schriften fehlen nur bei false (Inter/Arial Narrow ohne kyrillische/CJK-Zeichen).
local function lsmOK(covers, path, chosen)
  if not covers then return true end
  local ok = covers(path)
  return ok == true or (chosen and ok == nil)
end

function Fonts.Faces(lsm, covers, keep)
  local out = {}
  for _, v in ipairs(FIXED) do
    -- Inter/Arial Narrow auf ruRU/koKR/zhCN ohne passende Zeichen; „Passend“ und Friz sind die Client-Schrift
    local check = (v == "inter" or v == "arialn") and covers and v ~= keep
    if not (check and covers(Fonts.Path(v, "regular", "modern")) == false) then
      out[#out + 1] = { value = v, text = ns.L["FONT_FACE_" .. v:upper()] }
    end
  end
  if lsm and lsm.List then
    local names = {}
    for _, name in ipairs(lsm:List("font") or {}) do
      local path = normPath(lsm:Fetch("font", name, true))
      -- Client-Schrift (ruRU/koKR/zhCN: andere Datei als FRIZQT__) steht schon als „Friz Quadrata“ da
      if type(name) == "string" and not name:lower():find("morpheus", 1, true)
        and not BUILTIN[path] and path ~= normPath(STANDARD_TEXT_FONT)
        and lsmOK(covers, lsm:Fetch("font", name, true), keep == "lsm:" .. name) then
        names[#names + 1] = name
      end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    for _, name in ipairs(names) do out[#out + 1] = { value = "lsm:" .. name, text = name } end
  end
  return out
end
