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

-- Zeigt eine Schrift die Buchstaben der Spielsprache? (Nutzerwunsch: Harry P & Co. ohne Umlaute raus)
-- Eine Schrift zeichnet jedes fehlende Zeichen als dasselbe Ersatzkästchen (oder gar nicht): fehlend =
-- gleich breit wie ein Zeichen, das keine Schrift hat (Privatbereich U+E000), oder 0 breit.
-- measure(text) → Breite. true/false; nil = unklar (nicht geladen, alle Zeichen gleich breit) → bleibt.
Fonts.NOTDEF = "\238\128\128"
local LETTERS = {
  deDE = "äöüßÄÖÜ", frFR = "éèàçêôùÉ", esES = "ñáéíóúÑ", esMX = "ñáéíóúÑ", itIT = "àèéìòù",
  ptBR = "ãõçáéêó", ruRU = "абвгджзклмнпрстуфцчшщыэюяАБВЖЯ", koKR = "가나다라한글", zhCN = "中文字体的是",
  zhTW = "中文字體的是",
}
local BASE = "AaBbEeMmQqWwZz"

function Fonts.Covers(measure)
  local nd = measure(Fonts.NOTDEF)
  local wi, ww = measure("i"), measure("W")
  if type(nd) ~= "number" or type(wi) ~= "number" or type(ww) ~= "number" then return nil end
  if wi <= 0 and ww <= 0 then return nil end -- Schrift noch nicht geladen
  if wi == ww and wi == nd then return nil end -- alle Zeichen gleich breit: nicht zu unterscheiden
  local sample = BASE .. (LETTERS[GetLocale and GetLocale() or ""] or "")
  for ch in sample:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    local w = measure(ch)
    if type(w) ~= "number" then return nil end
    if w <= 0 or w == nd then return false end
  end
  return true
end

-- Auswahlliste { {value, text} } in Anzeige-Reihenfolge. covers(path) → true/false/nil (Fonts.Covers
-- über eine Messung); Schriften mit false fehlen, außer der gerade gewählten (keep)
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
        and (keep == "lsm:" .. name or not covers or covers(lsm:Fetch("font", name, true)) ~= false) then
        names[#names + 1] = name
      end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    for _, name in ipairs(names) do out[#out + 1] = { value = "lsm:" .. name, text = name } end
  end
  return out
end
