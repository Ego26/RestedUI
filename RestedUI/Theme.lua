local ADDON, ns = ...

-- Optik laut Spec (Stil „Mono Neon“ mit Gold-Akzent).
local Theme = {}
ns.Theme = Theme

local HEX = {
  bg = "0b0b0f",
  border = "26262e",
  card = "121218",
  sep = "1c1c24",
  hairline = "ffffff", -- Kartenumriss, immer mit geringer Deckkraft (GW.HairlineAlpha): hellt auf, was darunter liegt
  text = "fafafa",
  muted = "8b8b98",
  heading = "fafafa", -- Titel (Modern = text; Blizzard gold)
  headingMuted = "8b8b98", -- Abschnittstitel (Modern = muted; Blizzard gold)
  gold = "e6b24c",
  onGold = "1d1405",
  turnin = "4ade80", -- Spieltest: 34d399 wirkte am Pfeil türkis
  accept = "f5c451",
  warn = "fb923c",
  warnBg = "1f1410",
  surface = "1a1a22",
  -- Reisearten auf der Karte
  ship = "60a5fa",
  zeppelin = "a78bfa",
  tram = "9ca3af",
  portal = "e879f9",
  -- Aktionskacheln im Optionsfenster (Discord nur in Markenfarben: Blurple, Weiß)
  discord = "5865f2",
  teal = "2dd4bf",
  -- Fundgebiete je Quest, aus der Addon-Palette (Spieltest: Rosa/Türkis passten nicht zum Design,
  -- Orange verschwand auf der Karte)
  areaRed = "ef5a4a",
  areaBlue = "60a5fa",
  areaViolet = "a78bfa",
  areaLime = "a3e635",
  white = "ffffff",
}

-- frei gewählte Farbe (Farbwähler des Spiels) als „rrggbb“ speichern und zurück; ungültig → nil
function Theme.RGBHex(r, g, b)
  local function byte(v) return math.max(0, math.min(255, math.floor((v or 0) * 255 + 0.5))) end
  return string.format("%02x%02x%02x", byte(r), byte(g), byte(b))
end

function Theme.HexRGB(hex)
  if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x$") then return nil end
  return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- Pfeilfarbe auf dem Weg (Nutzerwunsch: frei wählbar), sonst Gold; Grün am Ziel und die Reisefarben tragen
-- eine Bedeutung und bleiben
function Theme.ArrowRGB(choice)
  local r, g, b = Theme.HexRGB(choice)
  if r then return r, g, b end
  r, g, b = Theme.RGBA("gold")
  return r, g, b
end

local TRAVEL = { walk = "gold", fly = "turnin", ship = "ship", zeppelin = "zeppelin", tram = "tram", portal = "portal", hearth = "turnin" }
function Theme.TravelColor(kind) return TRAVEL[kind] or "gold" end

-- Aussehen „Blizzard“ (Spec 2026-12-07, Mockup Variante 2): Farben des Standard-UI; Spielfarben (Aufgaben,
-- Reisearten, Fundgebiete) bleiben. card/surface nennt die Spec nicht: Karten haben dort keine eigene
-- Fläche. onGold bleibt dunkel (Schrittzahl auf den goldenen Kartenpunkten); Spielknöpfe färben ihren
-- Text selbst gold.
local BLIZZARD = {
  text = "ffffff", muted = "a0a0a0", gold = "ffd100", bg = "06060a", border = "8f8f8f", sep = "8a6f24",
  card = "06060a", surface = "202020", heading = "ffd100", headingMuted = "ffd100",
}
local MODERN = {}
for k, v in pairs(HEX) do MODERN[k] = v end

Theme.C = {}
local skin = "modern"

local function build()
  for token, hex in pairs(HEX) do
    local c = Theme.C[token] or {}
    c[1] = tonumber(hex:sub(1, 2), 16) / 255
    c[2] = tonumber(hex:sub(3, 4), 16) / 255
    c[3] = tonumber(hex:sub(5, 6), 16) / 255
    c[4] = 1
    Theme.C[token] = c
  end
end
build()

-- Aussehen beim Start setzen (vor dem Aufbau der Fenster); Unbekanntes → Modern. Theme.C bleibt dieselbe
-- Tabelle, Module dürfen Verweise halten.
function Theme.SetSkin(name)
  skin = name == "blizzard" and "blizzard" or "modern"
  for k, v in pairs(MODERN) do HEX[k] = v end
  if skin == "blizzard" then for k, v in pairs(BLIZZARD) do HEX[k] = v end end
  build()
end

function Theme.Skin() return skin end
function Theme.IsBlizzard() return skin == "blizzard" end

function Theme.Hex(token)
  return "ff" .. (HEX[token] or "ffffff")
end

-- Farbe als r,g,b,a (optional mit eigenem Alpha)
function Theme.RGBA(token, alpha)
  local c = Theme.C[token] or Theme.C.text
  return c[1], c[2], c[3], alpha or c[4]
end

local MEDIA = "Interface\\AddOns\\RestedUI\\Media\\"

Theme.FONT = {
  regular = MEDIA .. "Fonts\\Inter-Regular.ttf",
  semibold = MEDIA .. "Fonts\\Inter-SemiBold.ttf",
  bold = MEDIA .. "Fonts\\Inter-Bold.ttf",
}

-- Schriften sofort beim Laden einmal benutzen: Beim ersten Login lädt WoW eine
-- Schriftdatei erst bei Bedarf, und Texte, die vorher gesetzt werden, bleiben
-- leer, bis sich ihr Text ändert. (Gleiches Muster wie ElvUIs Font-Preloader.)
if CreateFrame and UIParent then
  local preloader = CreateFrame("Frame")
  preloader:SetPoint("TOP", UIParent, "BOTTOM", 0, -5000)
  preloader:SetSize(100, 100)
  local paths = { STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", "Fonts\\ARIALN.TTF" } -- Spielschriften der Schriftwahl
  for _, path in pairs(Theme.FONT) do paths[#paths + 1] = path end
  for _, path in ipairs(paths) do
    local fs = preloader:CreateFontString()
    fs:SetAllPoints()
    if pcall(fs.SetFont, fs, path, 14, "") then
      pcall(fs.SetText, fs, "cache")
    end
  end
end

Theme.TEX = {
  r14 = MEDIA .. "Textures\\r14",
  r12 = MEDIA .. "Textures\\r12", -- runde Plakette 24 (W.Badge)
  r10 = MEDIA .. "Textures\\r10",
  r10o = MEDIA .. "Textures\\r10o", -- nur die Umrisslinie (Kartenrand, PanelMixin:UseOutline)
  r9 = MEDIA .. "Textures\\r9",
  circle = MEDIA .. "Textures\\circle",
  arrow = MEDIA .. "Textures\\arrow",
  dot = MEDIA .. "Textures\\dot",
  ring = MEDIA .. "Textures\\ring",
  shadow = MEDIA .. "Textures\\shadow",
  fade = MEDIA .. "Textures\\fade",
  corner = MEDIA .. "Textures\\corner",
  glow = MEDIA .. "Textures\\glow",
  line = MEDIA .. "Textures\\line", -- Routenlinie mit weichen Kanten
  -- Branding (branding/tools/brand.js): Symbol K3 und kleine Fassung S1
  logo = MEDIA .. "Textures\\logo",
  logoSmall = MEDIA .. "Textures\\logo-small",
}
-- einheitlicher, einfarbiger Symbolsatz (tools/gen_textures.lua)
local function icon(name) return MEDIA .. "Textures\\icon_" .. name end
Theme.Icon = icon

Theme.RADIUS = { window = 14, card = 10, button = 9 }

Theme.TaskStyle = {
  turnin = { glyph = "?", color = "accept" }, -- wie im Spiel gelb-gold; Grün bleibt „erledigt“
  accept = { glyph = "!", color = "accept" },
  complete = { texture = icon("kill"), color = "gold" },
  kill = { texture = icon("kill"), color = "gold" },
  collect = { texture = icon("collect"), color = "gold" },
  talk = { texture = icon("talk"), color = "text" },
  fly = { texture = icon("fly"), color = "text" },
  -- Weg-Hinweise im Kartentooltip in der Farbe der Reiseart
  ship = { texture = icon("ship"), color = "ship" },
  zeppelin = { texture = icon("zeppelin"), color = "zeppelin" },
  tram = { texture = icon("tram"), color = "tram" },
  portal = { texture = icon("goto"), color = "portal" },
  hearth = { texture = icon("hearth"), color = "text" },
  home = { texture = icon("hearth"), color = "text" },
  ["goto"] = { texture = icon("goto"), color = "gold" },
  vendor = { texture = icon("vendor"), color = "text" },
  train = { texture = icon("train"), color = "text" },
  xp = { texture = icon("xp"), color = "text" },
  done = { texture = icon("done"), color = "turnin" },
  missing = { glyph = "!", color = "warn" },
  interact = { texture = icon("interact"), color = "text" },
}
local FALLBACK_STYLE = { glyph = "•", color = "muted" }

function Theme.Style(kind)
  return Theme.TaskStyle[kind] or FALLBACK_STYLE
end
