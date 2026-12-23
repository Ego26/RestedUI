local ADDON, ns = ...

-- Platz im Guide schützen (Spieltest 45-46 Tanaris, auch ohne RestedUI nachgestellt): RestedXP liest einen Guide nach
-- /reload abwechselnd in zwei Fassungen ein. Die Schritt-Kennungen (Zeilennummer im Guide-Text) unterscheiden sich,
-- RestedXP findet den gemerkten Schritt nicht, nimmt die bloße Nummer und läuft von dort über alles Erledigte weiter –
-- bis in den nächsten Guide. Hier: den Schritt über seinen Inhalt merken und in der anderen Fassung wiederfinden.
local GP = {}
ns.GuidePlace = GP

local function plain(s)
  s = tostring(s or "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c%u[%u_]*_", ""):gsub("|r", "")
  return (s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Inhalt eines Schritts: Art, Quest und Text jedes Elements (ohne Farben); nil = nichts Erkennbares
function GP.Sig(step)
  if type(step) ~= "table" then return nil end
  local parts = {}
  for _, el in ipairs(type(step.elements) == "table" and step.elements or {}) do
    if type(el) == "table" then
      local ids = type(el.ids) == "table" and table.concat(el.ids, ",") or tostring(el.questId or "")
      parts[#parts + 1] = tostring(el.tag) .. ":" .. ids .. ":" .. plain(el.text)
    end
  end
  if #parts == 0 then return nil end
  return table.concat(parts, "\n")
end

-- Platz merken: Kennung, Inhalt, Inhalt des Vorgängers, Stelle
function GP.Remember(steps, index)
  local step = type(steps) == "table" and steps[index]
  local sig = GP.Sig(step)
  if not sig then return nil end
  return { stepId = step.stepId, sig = sig, prev = GP.Sig(steps[index - 1]), index = index, total = #steps }
end

-- Schritt mit diesem Inhalt, der der Stelle want am nächsten liegt; mit passendem Vorgänger zuerst
local function nearest(steps, sig, want, prev)
  local best, bestScore
  for i, s in ipairs(steps) do
    if GP.Sig(s) == sig then
      local score = math.abs(i - want) - ((prev and GP.Sig(steps[i - 1]) == prev) and 1000 or 0)
      if not bestScore or score < bestScore then best, bestScore = i, score end
    end
  end
  return best
end

-- Stelle des gemerkten Schritts in dieser Fassung. nil = RestedXP hat ihn selbst (Kennung und Inhalt passen) oder
-- es gibt weder ihn noch seinen Vorgänger. Fehlt nur der Schritt, der Vorgänger: RestedXP läuft von dort weiter.
function GP.Find(steps, place)
  if type(steps) ~= "table" or type(place) ~= "table" or not place.sig then return nil end
  for _, s in ipairs(steps) do
    -- Kennungen sind Zeilennummern: in der anderen Fassung kann dieselbe Nummer ein anderer Schritt sein
    if place.stepId and s.stepId == place.stepId and GP.Sig(s) == place.sig then return nil end
  end
  local want = (place.index or 1) * #steps / math.max(1, place.total or #steps)
  return nearest(steps, place.sig, want, place.prev) or (place.prev and nearest(steps, place.prev, want - 1))
end
