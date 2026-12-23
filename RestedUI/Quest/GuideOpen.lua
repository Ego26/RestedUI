local ADDON, ns = ...

-- Alten Guide öffnen, ohne dass etwas übersprungen wird (Spieltest 45-46 Tanaris). RestedXP merkt sich je Guide nur
-- den Schritt und prüft beim Öffnen erst ab dort: gemerkt 48, offen 38 → 48–52 erledigt → sofort der nächste Guide.
-- Hier wird nur entschieden, wo ein selbst geöffneter Guide beginnt und ob er am Ende stehen bleibt.
local GO = {}
ns.GuideOpen = GO

local TURNIN = { turnin = true, turninmultiple = true }

local function ids(el)
  if type(el.ids) == "table" then return el.ids end
  return { el.questId }
end

-- steht in diesem Element noch etwas aus? nil = Element ohne Quest
local function open(el, isDone, inLog)
  if type(el) ~= "table" then return nil end
  local tag = el.tag
  if TURNIN[tag] then
    if el.skipIfMissing then return nil end
    for _, raw in ipairs(ids(el)) do
      local id = tonumber(raw)
      if id and not isDone(id) then return true end
    end
    return false
  end
  local id = tonumber(el.questId)
  if not id then return nil end
  if tag == "accept" then return not isDone(id) and not inLog(id) end
  if tag == "complete" then return not isDone(id) end
  return nil
end

-- erster Schritt ab from, in dem eine Quest noch angenommen, erledigt oder abgegeben werden muss
function GO.FirstOpen(steps, from, isDone, inLog)
  for i = from or 1, #(steps or {}) do
    local step = steps[i]
    for _, el in ipairs(type(step) == "table" and step.elements or {}) do
      if open(el, isDone, inLog) then return i end
    end
  end
  return nil
end

local function hasQuests(steps, isDone, inLog)
  for _, step in ipairs(steps or {}) do
    for _, el in ipairs(type(step) == "table" and step.elements or {}) do
      if open(el, isDone, inLog) ~= nil then return true end
    end
  end
  return false
end

-- saved = RestedXPs gemerkter Schritt; how = "menu" (im Guide-Menü gewählt) oder "tab" (Tab gewechselt)
-- → { step = Startschritt oder nil (RestedXP wie gewohnt), hold = am Ende stehen bleiben statt weiterspringen }
function GO.Plan(steps, saved, isDone, inLog, how)
  local first = GO.FirstOpen(steps, 1, isDone, inLog)
  if not first then return { hold = hasQuests(steps, isDone, inLog) } end
  saved = tonumber(saved) or 1
  if first >= saved then return { hold = false } end
  -- Tab: dein Platz bleibt, solange dahinter noch etwas offen ist – sonst liefe RestedXP aus dem Guide hinaus
  if how == "tab" and GO.FirstOpen(steps, saved, isDone, inLog) then return { hold = false } end
  return { step = first, hold = false }
end
