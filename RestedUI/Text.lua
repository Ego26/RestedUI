-- Text- und Namenswerkzeuge für alle Module: Formatcodes entfernen, Leerraum kürzen, Kartennamen
local _, ns = ...

local Text = {}
ns.Text = Text

-- „|cFF…“, „|cRXP_FRIENDLY_…“, „|r“ und Symbole „|T…|t“ weg: nur der lesbare Text bleibt
function Text.Plain(s)
  return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cRXP_%u+_", ""):gsub("|r", ""))
end

function Text.Trim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Name einer Karte (Zone, Kontinent) in Spielsprache; nil ohne Karte oder Spiel-API
function Text.MapName(mapID)
  if not (mapID and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, mapID)
  return ok and info and info.name or nil
end
