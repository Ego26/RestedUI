local ADDON, ns = ...

-- Fortschritt je Guide fürs Guide-Menü (Spieltest 45-46 Tanaris: „bin ich wirklich fertig?“ – RestedXP lädt beim
-- Öffnen eines fertigen Guides sofort den nächsten). Offen = Quests, die der Guide abgibt und die noch nicht
-- abgegeben sind (Spec 2026-12-23). Quest-Listen einmal je Sitzung, ein Guide pro Bild (Process).
local GP = { lists = {}, queue = {}, queued = {} }
ns.GuideProgress = GP

local function key(group, name) return tostring(group) .. "\001" .. tostring(name) end

-- turnins { { id, text } } → { state = "done" | "open" | "none", open = { … }, total }; ohne Abgaben nil
function GP.Status(turnins, isDone)
  if type(turnins) ~= "table" or #turnins == 0 then return nil end
  local open, done = {}, 0
  for _, q in ipairs(turnins) do
    if isDone(q.id) then done = done + 1 else open[#open + 1] = q end
  end
  local state = (#open == 0 and "done") or (done == 0 and "none") or "open"
  return { state = state, open = open, total = #turnins }
end

function GP:Enabled()
  return not (ns.db and ns.db.window and ns.db.window.guideProgress == false)
end

local function isDone(id) return ns.QuestState and ns.QuestState:IsCompleted(id) or false end

-- Status oder nil (noch nicht geladen, nicht lesbar, ohne Abgaben, Schalter aus); reiht ungeladene Guides ein
function GP:Get(group, name)
  if not (self:Enabled() and group and name) then return nil end
  local k = key(group, name)
  local list = self.lists[k]
  if list == nil then
    if not self.queued[k] then
      self.queued[k] = true
      self.queue[#self.queue + 1] = { k = k, group = group, name = name }
      self:Drive()
    end
    return nil
  end
  return list and GP.Status(list, isDone) or nil
end

-- einen Guide aus der Warteschlange lesen (false = nicht lesbar, nicht noch einmal versuchen)
function GP:Process()
  local job = table.remove(self.queue, 1)
  if not job then return false end
  local ok, list = pcall(ns.Adapter.GetGuideTurnins, ns.Adapter, job.group, job.name)
  if not ok and ns.ReportError then ns.ReportError(list) end
  self.lists[job.k] = (ok and type(list) == "table") and list or false
  self.queued[job.k] = nil
  if self.onReady then pcall(self.onReady) end
  return true
end

-- ein Guide pro Bild, solange etwas wartet (Parsen der Guides kostet Zeit)
function GP:Drive()
  if not CreateFrame then return end
  local f = self.driver
  if not f then
    f = CreateFrame("Frame")
    self.driver = f
  end
  f:SetScript("OnUpdate", function(frame)
    if not GP:Process() or #GP.queue == 0 then frame:SetScript("OnUpdate", nil) end
  end)
end

-- Questname für den Tooltip: Spielname, sonst der Abgabe-Text ohne „Turn in“/„Abgeben“
local PREFIXES = { "^[Tt]urn in%s+", "^[Aa]bgeben:?%s+", "^[Gg]ebt%s+", "^[Gg]ib%s+" }
function GP.QuestName(q)
  local quest = ns.QuestData and ns.QuestData.GetQuest and ns.QuestData:GetQuest(q.id)
  if quest and type(quest.name) == "string" and quest.name ~= "" then return quest.name end
  if type(q.text) == "string" then
    local t = ns.Text.Trim(ns.Text.Plain(q.text))
    for _, p in ipairs(PREFIXES) do t = ns.Text.Trim((t:gsub(p, ""))) end
    if t ~= "" then return t end
  end
  return "#" .. tostring(q.id)
end
