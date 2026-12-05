local ADDON, ns = ...

-- Ruf-Prüfung für jede Quest: Abgabe mit Ruf-Ziel („Gelkisklan: Neutral / Freundlich“) und Annahme mit
-- Ruf-Voraussetzung. Vergleicht mit dem eigenen Ruf und sagt, was fehlt (Spieltest Uthek die Weise:
-- „Seltsame Allianz“ ließ sich nicht abgeben, RestedUI schickte trotzdem hin).
local R = {}
ns.RepCheck = R

local function L(k) return ns.L[k] end

-- Untergrenze je Rufstufe (1 Hasserfüllt … 8 Ehrfürchtig), absolute Werte wie im Spiel und in Questie
R.THRESH = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }

function R.StandingOf(value)
  local id = 1
  for i, t in ipairs(R.THRESH) do if value >= t then id = i end end
  return id
end

function R.ValueOf(standing) return R.THRESH[standing] end

-- Zielwert eines RestedXP-Farmschritts „.reputation Fraktion,Stufe[,Wert]“ (functions.lua reputation):
-- Wert 0 = Stufe erreichen, >= 1 = so weit in die Stufe, < 0 = so weit davor, 0..1 = Anteil der Stufe
function R.GrindTarget(standing, value)
  local base = standing and R.THRESH[standing]
  if not base then return nil end
  value = tonumber(value) or 0
  if value > 0 and value < 1 then
    local span = (R.THRESH[standing + 1] or (base + 1000)) - base
    return base + math.floor(value * span + 0.5)
  end
  return base + value
end

-- „Gelkisklan: Neutral / Freundlich“ → "Gelkisklan", 5 (Stufe, die erreicht werden muss)
function R.ParseObjective(text, labels, alt)
  if type(text) ~= "string" then return nil end
  local name, _, need = text:match("^%s*(.-):%s*(.-)%s*/%s*(.-)%s*$")
  if not name or name == "" then return nil end
  for i = 1, 8 do
    if need == labels[i] or (alt and need == alt[i]) then return name, i end
  end
  return nil
end

-- req = { value }, cur = { value, standing? } oder nil (unbekannt) → { met, need, have, left }
function R.Evaluate(req, cur)
  local out = { need = R.StandingOf(req.value) }
  if not (cur and cur.value) then
    out.met = false
    return out
  end
  out.met = cur.value >= req.value
  out.have = cur.standing or R.StandingOf(cur.value)
  out.left = math.max(0, req.value - cur.value)
  -- Stand innerhalb der aktuellen Stufe, wie im Rufbalken des Spiels
  if cur.barMin and cur.barMax and cur.barMax > cur.barMin then
    out.into, out.span = cur.value - cur.barMin, cur.barMax - cur.barMin
  end
  return out
end

-- Anzeige unter der Abgabe/Annahme, zwei Zustände:
--   fehlt:    { met = false, title = "Abgabe erst mit …", detail = "Dein Ruf: Neutral 1200/3000 · noch 1800",
--               progress = 0.4 (Stand in der aktuellen Stufe, für die Leiste) }
--   erreicht: { met = true, title = "Gelkisklan: Freundlich erreicht" }
-- kind "grind" (Farmschritt, Rufziel in der Quest): die Aufgabe nennt das Ziel schon, fehlt → ohne Titel
function R.Lines(kind, faction, res, labels)
  if not res then return nil end
  local need = labels[res.need] or "?"
  if res.met then return { met = true, title = string.format(L("REP_REACHED"), faction, need) } end
  local out = { met = false }
  if kind ~= "grind" then
    out.title = string.format(L(kind == "accept" and "REP_ACCEPT" or "REP_TURNIN"), need, faction)
  end
  if res.have and res.left then
    local standing = labels[res.have] or "?"
    if res.into and res.span then
      standing = standing .. " " .. res.into .. "/" .. res.span
      out.progress = math.max(0, math.min(1, res.into / res.span))
    end
    out.detail = string.format(L("REP_YOU"), standing, res.left)
  end
  if not (out.title or out.detail) then return nil end
  return out
end

-- „Neutral 1200/3000“: Stufe und Stand darin, wie der Rufbalken des Spiels
local function standingText(f, labels)
  local s = labels[f.standing or R.StandingOf(f.value)] or "?"
  if f.barMin and f.barMax and f.barMax > f.barMin then
    s = s .. " " .. (f.value - f.barMin) .. "/" .. (f.barMax - f.barMin)
  end
  return s
end

-- Spiel ------------------------------------------------------------------------------------------
local function labels(female)
  local out = {}
  for i = 1, 8 do
    out[i] = _G["FACTION_STANDING_LABEL" .. i .. (female and "_FEMALE" or "")] or (not female and tostring(i) or nil)
  end
  return out
end

-- Forever ist ein moderner Client: Ruf über C_Reputation (Datensatz), die alten Einzelfunktionen nur als
-- Rückfall – jeder Aufruf abgesichert (Spieltest: nach Neustart gar kein Hinweis)
local function fromData(d)
  if type(d) ~= "table" or type(d.name) ~= "string" or d.name == "" then return nil end
  return { name = d.name, standing = d.reaction, value = d.currentStanding,
           barMin = d.currentReactionThreshold, barMax = d.nextReactionThreshold }
end

local function fromLegacy(ok, name, _, standing, barMin, barMax, value)
  if not (ok and type(name) == "string" and name ~= "") then return nil end
  return { name = name, standing = standing, value = value, barMin = barMin, barMax = barMax }
end

local function factionById(id)
  if not id then return nil end
  local C = C_Reputation
  if C and C.GetFactionDataByID then
    local ok, d = pcall(C.GetFactionDataByID, id)
    local f = ok and fromData(d)
    if f then return f end
  end
  if GetFactionInfoByID then return fromLegacy(pcall(GetFactionInfoByID, id)) end
  return nil
end

local function factionByName(name)
  local C = C_Reputation
  if C and C.GetNumFactions and C.GetFactionDataByIndex then
    local okN, n = pcall(C.GetNumFactions)
    for i = 1, (okN and tonumber(n) or 0) do
      local ok, d = pcall(C.GetFactionDataByIndex, i)
      if ok and type(d) == "table" and d.name == name then return fromData(d) end
    end
  end
  if GetNumFactions and GetFactionInfo then
    local okN, n = pcall(GetNumFactions)
    for i = 1, (okN and tonumber(n) or 0) do
      local f = fromLegacy(pcall(GetFactionInfo, i))
      if f and f.name == name then return f end
    end
  end
  return nil
end

-- offenes Ruf-Ziel einer Quest im Log (RestedXPs Questziele, Spielsprache)
-- obj: nur dieses Ziel (Index wie bei RestedXPs „.complete Quest,Ziel“)
local function objectiveRep(questId, obj)
  local A = ns.Adapter
  local ok, list = pcall(A.GetQuestObjectives, A, questId)
  for i, o in ipairs(ok and list or {}) do
    if o.type == "reputation" and (not obj or obj == i) then
      local name, need = R.ParseObjective(o.text, labels(), labels(true))
      if name then return name, need, o.finished end
    end
  end
  return nil
end

-- Alle Stationen für eine Aufgabe (Abgabe/Annahme): Questie-Paar, Questziel des Spiels, Fraktion, Ergebnis
local function trace(task)
  local t = { kind = task and task.kind, questId = task and task.questId }
  if task and (task.completed or task.skipped) then t.skip = "erledigt"; return t end
  -- RestedXP-Farmschritt „.reputation“ („Farme bis Freundlich bei Gelkisklan“)
  local goal = task and task.repGoal
  if type(goal) == "table" then
    if goal.below then t.skip = "Bedingung (unter Stufe)"; return t end
    t.faction = factionById(tonumber(goal.faction))
    local target = R.GrindTarget(tonumber(goal.standing), goal.value)
    if t.faction and t.faction.name and target then
      t.req = { value = target }
      t.res = R.Evaluate(t.req, t.faction.value and t.faction or nil)
      t.status = R.Lines("grind", t.faction.name, t.res, labels())
    end
    return t
  end
  if not (task and task.questId) then t.skip = "keine Quest"; return t end
  -- Rufziel während der Quest („.complete Quest,Ziel“ auf ein Ziel „Gelkisklan: Neutral / Freundlich“)
  if t.kind == "complete" then
    local obj = task.ref and tonumber(task.ref.obj)
    if not obj then t.skip = "Ziel ohne Index"; return t end
    local name, need, finished = objectiveRep(math.abs(tonumber(task.questId) or 0), obj)
    t.objName, t.objNeed, t.objFinished = name, need, finished
    if not name or finished then return t end
    t.faction = factionByName(name) or { name = name }
    t.req = { value = R.ValueOf(need) }
    t.res = R.Evaluate(t.req, t.faction.value and t.faction or nil)
    t.status = R.Lines("grind", name, t.res, labels())
    return t
  end
  if t.kind ~= "turnin" and t.kind ~= "accept" then t.skip = "keine Abgabe/Annahme"; return t end
  local id = math.abs(tonumber(task.questId) or 0)
  t.questId = id
  if ns.QuestData and ns.QuestData.GetQuest then
    local ok, r = pcall(ns.QuestData.GetQuest, ns.QuestData, id)
    t.q = ok and r or nil
  end
  local pair = t.q and (t.kind == "turnin" and t.q.repObjective or t.q.minRep)
  if type(pair) == "table" and tonumber(pair[1]) and tonumber(pair[2]) then
    t.pair = pair
    t.faction, t.req = factionById(tonumber(pair[1])), { value = tonumber(pair[2]) }
  end
  if t.kind == "turnin" then
    local name, need, finished = objectiveRep(id)
    t.objName, t.objNeed, t.objFinished = name, need, finished
    if name and not t.req then t.req = { value = R.ValueOf(need) } end
    if name and not t.faction then t.faction = factionByName(name) or { name = name } end
  end
  if t.req and t.faction and t.faction.name then
    t.res = R.Evaluate(t.req, t.faction.value and t.faction or nil)
    -- das Spiel sagt „Ziel erfüllt“: zählt, auch wenn der eigene Ruf nicht lesbar war
    if t.objFinished then t.res.met = true end
    t.status = R.Lines(t.kind, t.faction.name, t.res, labels())
  end
  -- Annahme nur bis zu einer Stufe (Questie requiredMaxRep): nur melden, wenn der Ruf schon zu hoch ist
  local max = t.kind == "accept" and t.q and t.q.maxRep
  if not t.status and type(max) == "table" and tonumber(max[1]) and tonumber(max[2]) then
    local f = factionById(tonumber(max[1]))
    t.maxPair = max
    if f and f.name and f.value and f.value >= tonumber(max[2]) then
      local lab = labels()
      t.faction = f
      t.status = { met = false,
        title = string.format(L("REP_BELOW"), lab[R.StandingOf(tonumber(max[2]))] or "?", f.name),
        detail = string.format(L("REP_YOU_NOW"), standingText(f, lab)) }
    end
  end
  return t
end

-- Zeile(n) für eine Aufgabe (Abgabe/Annahme) mit Ruf-Bedingung (R.Lines) oder nil
function R:ForTask(task)
  return trace(task).status
end

-- /rui debug: jede Station in einer Zeile
function R:Diagnose(task)
  local t = trace(task)
  local f = t.faction
  local s = t.status
  return string.format("rep %s q=%s skip=%s questie=%s ziel=%s/%s/%s fraktion=%s wert=%s/%s-%s braucht=%s text=%s",
    tostring(t.kind), tostring(t.questId), tostring(t.skip),
    t.pair and (tostring(t.pair[1]) .. ":" .. tostring(t.pair[2])) or "-",
    tostring(t.objName), tostring(t.objNeed), tostring(t.objFinished),
    f and tostring(f.name) or "-", f and tostring(f.value) or "-", f and tostring(f.barMin) or "-",
    f and tostring(f.barMax) or "-", t.req and tostring(t.req.value) or "-",
    s and (tostring(s.title) .. (s.detail and (" | " .. s.detail) or "")) or "nil")
end

-- Ruf geändert: Fenster neu zeichnen (gebündelt)
function R:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  local f = CreateFrame("Frame")
  f:RegisterEvent("UPDATE_FACTION")
  f:SetScript("OnEvent", function()
    if self.pending or not C_Timer then return end
    self.pending = true
    C_Timer.After(0.5, function()
      self.pending = false
      if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
    end)
  end)
end
