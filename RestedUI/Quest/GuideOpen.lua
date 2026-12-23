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

-- steht in diesem Element noch etwas aus? nil = Element ohne Quest. Ziel und Abgabe nur mit Quest im Log: sonst
-- kann man sie gar nicht machen (Spieltest 43-44 Tanaris: nie angenommene Abgabe am Anfang → Guide begann bei 1).
-- Wird die Quest im selben Guide angenommen, ist schon die Annahme davor offen.
-- q (optional) = { canTake(id) → false, wenn eine Vorquest fehlt (nil = unbekannt, dann annehmbar);
--   isReady(id, obj, objMax) → true, wenn das Ziel obj (ohne: die ganze Quest) schon erfüllt ist }
local function cannotTake(q, id) return q and q.canTake and q.canTake(id) == false end
local function ready(q, id, el)
  return q and q.isReady and q.isReady(id, el and el.obj, el and el.objMax) and true or false
end

local function open(el, isDone, inLog, blocked, q)
  if type(el) ~= "table" then return nil end
  local tag = el.tag
  if TURNIN[tag] then
    if el.skipIfMissing then return nil end
    for _, raw in ipairs(ids(el)) do
      local id = tonumber(raw)
      if id and not isDone(id) and inLog(id) then return true end
    end
    return false
  end
  local id = tonumber(el.questId)
  if not id then return nil end
  if tag == "accept" then
    return not blocked and not isDone(id) and not inLog(id) and not cannotTake(q, id)
  end
  -- Ziele schon erfüllt: RestedXP überspringt den Schritt (Spieltest Tanaris, Schritt 33, Quest 1452)
  if tag == "complete" then return not isDone(id) and inLog(id) and not ready(q, id, el) end
  return nil
end

-- Abgabe, die du nicht machen kannst (Quest weder im Log noch abgegeben): eine Annahme danach im selben Schritt ist
-- ihre Folgequest und gibt es dann nicht (Spieltest 45-46 Tanaris, Schritt 17: Abgabe 1188, Annahme 1189)
local function blocks(el, isDone, inLog)
  if type(el) ~= "table" or not TURNIN[el.tag] then return false end
  local any = false
  for _, raw in ipairs(ids(el)) do
    local id = tonumber(raw)
    if id then
      if isDone(id) or inLog(id) then return false end
      any = true
    end
  end
  return any
end

-- Stand eines Schritts für die Schrittliste: "open" (etwas machbar), "done" (alles Machbare erledigt) oder nil (kein
-- Quest-Stand, z. B. Laufen oder eine Abgabe ohne Quest im Log)
function GO.StepState(step, isDone, inLog, q)
  local anyOpen, anyDone, blocked = false, false, false
  local function mark(id, canOpen)
    if isDone(id) then anyDone = true elseif canOpen then anyOpen = true end
  end
  for _, el in ipairs(type(step) == "table" and step.elements or {}) do
    if type(el) == "table" then
      if TURNIN[el.tag] then
        for _, raw in ipairs(ids(el)) do
          local id = tonumber(raw)
          if id then mark(id, inLog(id)) end
        end
      else
        local id = tonumber(el.questId)
        if id and el.tag == "accept" then
          if inLog(id) then anyDone = true
          elseif not blocked and not cannotTake(q, id) then mark(id, true) end
        elseif id and el.tag == "complete" then
          if ready(q, id, el) then anyDone = true else mark(id, inLog(id)) end
        end
      end
      blocked = blocked or blocks(el, isDone, inLog)
    end
  end
  return (anyOpen and "open") or (anyDone and "done") or nil
end

-- erster Schritt ab from, in dem eine Quest noch angenommen, erledigt oder abgegeben werden muss
function GO.FirstOpen(steps, from, isDone, inLog, q)
  for i = from or 1, #(steps or {}) do
    local step, blocked = steps[i], false
    for _, el in ipairs(type(step) == "table" and step.elements or {}) do
      if open(el, isDone, inLog, blocked, q) then return i end
      blocked = blocked or blocks(el, isDone, inLog)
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

-- Fingerabdruck des Quest-Stands eines Guides: je Quest des Guides abgegeben / im Log / weder noch. RestedXP
-- überspringt Schritte aus Gründen, die RestedUI nicht alle kennt (Spieltest Tanaris: Schritt 17, 19, 33, 39 …); lief
-- ein Guide nach dem Öffnen von selbst ans Ende, gilt er bei gleichem Fingerabdruck als fertig.
function GO.Fingerprint(steps, isDone, inLog)
  local seen, list = {}, {}
  for _, step in ipairs(steps or {}) do
    for _, el in ipairs(type(step) == "table" and step.elements or {}) do
      if type(el) == "table" and (el.tag == "accept" or el.tag == "complete" or TURNIN[el.tag]) then
        for _, raw in ipairs(ids(el)) do
          local id = tonumber(raw)
          if id and not seen[id] then
            seen[id] = true
            list[#list + 1] = id
          end
        end
      end
    end
  end
  table.sort(list)
  local h, n = 0, 0
  for _, id in ipairs(list) do
    local flag = isDone(id) and 2 or (inLog(id) and 1 or 0)
    h = (h * 31 + id * 3 + flag) % 2147483647
    n = n + flag
  end
  return #list .. ":" .. n .. ":" .. h
end

-- saved = RestedXPs gemerkter Schritt; how = "menu" (im Guide-Menü gewählt) oder "tab" (Tab gewechselt)
-- → { step = Startschritt oder nil (RestedXP wie gewohnt), hold = am Ende stehen bleiben statt weiterspringen }
function GO.Plan(steps, saved, isDone, inLog, how, q)
  local first = GO.FirstOpen(steps, 1, isDone, inLog, q)
  -- alles erledigt: am Ende öffnen, „Guide abgeschlossen“ (Spieltest: fertiges Tanaris öffnete auf 46 von 48)
  if not first then
    local q = hasQuests(steps, isDone, inLog)
    return { hold = q, step = q and #steps or nil, finished = q or nil }
  end
  saved = tonumber(saved) or 1
  if first >= saved then return { hold = false } end
  -- Tab: dein Platz bleibt, solange dahinter noch etwas offen ist – sonst liefe RestedXP aus dem Guide hinaus
  if how == "tab" and GO.FirstOpen(steps, saved, isDone, inLog, q) then return { hold = false } end
  return { step = first, hold = false }
end
