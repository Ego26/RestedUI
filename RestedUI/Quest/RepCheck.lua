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

function R.Text(kind, faction, res, labels)
  if not res or res.met then return nil end
  local text = string.format(L(kind == "accept" and "REP_ACCEPT" or "REP_TURNIN"), labels[res.need] or "?", faction)
  if res.have and res.left then
    local standing = labels[res.have] or "?"
    if res.into and res.span then standing = standing .. " " .. res.into .. "/" .. res.span end
    text = text .. "\n" .. string.format(L("REP_YOU"), standing, res.left)
  end
  return text
end

-- Spiel ------------------------------------------------------------------------------------------
local function labels(female)
  local out = {}
  for i = 1, 8 do
    out[i] = _G["FACTION_STANDING_LABEL" .. i .. (female and "_FEMALE" or "")] or (not female and tostring(i) or nil)
  end
  return out
end

local function factionById(id)
  if not (id and GetFactionInfoByID) then return nil end
  local ok, name, _, standing, barMin, barMax, value = pcall(GetFactionInfoByID, id)
  if ok and type(name) == "string" and name ~= "" then
    return { name = name, standing = standing, value = value, barMin = barMin, barMax = barMax }
  end
  return nil
end

local function factionByName(name)
  if not (GetNumFactions and GetFactionInfo) then return nil end
  for i = 1, GetNumFactions() do
    local n, _, standing, barMin, barMax, value = GetFactionInfo(i)
    if n == name then return { name = n, standing = standing, value = value, barMin = barMin, barMax = barMax } end
  end
  return nil
end

-- offenes Ruf-Ziel einer Quest im Log (RestedXPs Questziele, Spielsprache)
local function objectiveRep(questId)
  local A = ns.Adapter
  local ok, list = pcall(A.GetQuestObjectives, A, questId)
  for _, o in ipairs(ok and list or {}) do
    if o.type == "reputation" then
      local name, need = R.ParseObjective(o.text, labels(), labels(true))
      if name then return name, need, o.finished end
    end
  end
  return nil
end

-- Hinweistext für eine Aufgabe (Abgabe/Annahme) oder nil, wenn nichts fehlt
function R:ForTask(task)
  if not (task and task.questId) or task.completed or task.skipped then return nil end
  local kind = task.kind
  if kind ~= "turnin" and kind ~= "accept" then return nil end
  local id = task.questId
  local q
  if ns.QuestData and ns.QuestData.GetQuest then
    local ok, r = pcall(ns.QuestData.GetQuest, ns.QuestData, id)
    q = ok and r or nil
  end
  local pair = q and (kind == "turnin" and q.repObjective or q.minRep)
  local faction, req
  if type(pair) == "table" and tonumber(pair[1]) and tonumber(pair[2]) then
    faction, req = factionById(tonumber(pair[1])), { value = tonumber(pair[2]) }
  end
  if kind == "turnin" then
    local name, need, finished = objectiveRep(id)
    if finished then return nil end -- das Spiel sagt: erfüllt
    if name and not req then req = { value = R.ValueOf(need) } end
    if name and not faction then faction = factionByName(name) or { name = name } end
  end
  if not (req and faction and faction.name) then return nil end
  return R.Text(kind, faction.name, R.Evaluate(req, faction.value and faction or nil), labels())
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
