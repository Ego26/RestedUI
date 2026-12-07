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

-- Auswahlliste { {value, text} } in Anzeige-Reihenfolge
function Fonts.Faces(lsm)
  local out = {}
  for _, v in ipairs(FIXED) do out[#out + 1] = { value = v, text = ns.L["FONT_FACE_" .. v:upper()] } end
  if lsm and lsm.List then
    local names = {}
    for _, name in ipairs(lsm:List("font") or {}) do
      local path = normPath(lsm:Fetch("font", name, true))
      -- Client-Schrift (ruRU/koKR/zhCN: andere Datei als FRIZQT__) steht schon als „Friz Quadrata“ da
      if type(name) == "string" and not name:lower():find("morpheus", 1, true)
        and not BUILTIN[path] and path ~= normPath(STANDARD_TEXT_FONT) then
        names[#names + 1] = name
      end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    for _, name in ipairs(names) do out[#out + 1] = { value = "lsm:" .. name, text = name } end
  end
  return out
end
