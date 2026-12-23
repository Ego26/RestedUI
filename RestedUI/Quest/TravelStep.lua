local ADDON, ns = ...

-- „Du bist schon da“ (Spieltest 43-44 Tanaris, Schritt 13: „Ruhestein nach Theramore, flieg nach Tanaris“, man war
-- längst in Tanaris). Zygor überspringt so einen Schritt selbst, RestedXP nur, wenn der Guide „.zoneskip“ setzt.
-- Hier wird nur erkannt, ob ein reiner Reise-Schritt schon erledigt ist; überspringen geht per Knopf (GuideWindow).
local TS = {}
ns.TravelStep = TS

-- Elemente, die in einem reinen Reise-Schritt stehen dürfen (Ruhestein, Flug, Weg, Ziel-NPC, Gebiet überspringen)
local TRAVEL = { fly = true, hs = true, ["goto"] = true, target = true, zoneskip = true }

local function plain(s) return (tostring(s or ""):upper():gsub("%p", "%%%0")) end

-- Gebiet (englisch, wie in RestedXPs Flugpunkten) des letzten Flugs eines reinen Reise-Schritts, sonst nil.
-- fpNames = Namen der Flugpunkte („Gadgetzan, Tanaris“); location = RestedXPs Flugziel in Großbuchstaben
function TS.Destination(step, fpNames)
  if type(step) ~= "table" or type(step.elements) ~= "table" then return nil end
  local location
  for _, el in ipairs(step.elements) do
    if type(el) == "table" then
      if el.tag == "fly" then
        location = el.location
      elseif not (el.textOnly or TRAVEL[el.tag]) then
        return nil
      end
    end
  end
  if type(location) ~= "string" or location == "" then return nil end
  local zone
  for _, name in ipairs(fpNames or {}) do
    if type(name) == "string" and name:upper():find(plain(location)) then
      local z = name:match(",%s*(.-)%s*$") or name
      if zone and zone ~= z then return nil end -- mehrdeutig
      zone = z
    end
  end
  return zone
end

-- Karten-ID des Ziels, wenn du schon dort bist (playerMaps = deine Karte und die darüber), sonst nil
function TS.AlreadyThere(step, fpNames, mapIdOf, playerMaps)
  local zone = TS.Destination(step, fpNames)
  local id = zone and mapIdOf(zone)
  if id and playerMaps and playerMaps[id] then return id end
  return nil
end

-- Hinweis an der Flugzeile: { met, title, action = { label } } oder nil. alreadyThere(step) → Gebietsname oder nil
function TS.Hint(task, alreadyThere, L)
  local el = type(task) == "table" and task.ref
  if type(el) ~= "table" or el.tag ~= "fly" then return nil end
  local zone = alreadyThere(el.step)
  if not zone then return nil end
  return { met = true, title = string.format(L.TRAVEL_THERE, zone), action = { label = L.TRAVEL_SKIP } }
end
