local ADDON, ns = ...

-- Gruppe (Party Steps): RestedXP schickt in der Gruppe Klasse, Stufe, XP, Guide-Namen und die aktiven
-- Schritte jedes Mitglieds (Communications.lua). RestedUI zeigt das als Karte „Gruppe“ im Guide-Fenster
-- und – auf demselben Schritt – den Stand der anderen unter den eigenen Aufgaben. Gesendet wird nichts
-- Eigenes; alles kommt über ns.Adapter.
local P = {}
ns.Party = P

local function L(k) return ns.L[k] end

local strip, trim = ns.Text.Plain, ns.Text.Trim

-- Zählerzeilen aus dem Schritttext eines Mitglieds: „Untoter Verheerer getötet: 15/30“
function P.Lines(text)
  local out = {}
  if type(text) ~= "string" then return out end
  for line in (strip(text) .. "\n"):gmatch("(.-)\n") do
    local name, have, need = trim(line):match("^(.-):%s*(%d+)%s*/%s*(%d+)$")
    if name then
      have, need = tonumber(have), tonumber(need)
      out[#out + 1] = { name = name, have = have, need = need, done = have >= need }
    end
  end
  return out
end

-- erste Zeile ohne Zähler: die Anweisung („Holt den Brief ab“)
local function firstText(text)
  for line in (strip(text) .. "\n"):gmatch("(.-)\n") do
    line = trim(line)
    if line ~= "" and not line:match(":%s*%d+%s*/%s*%d+$") then return line end
  end
  return nil
end

-- Aktueller Schritt: kleinster, der nicht nur „klebt“ (Nebenbei-Schritte von früher)
function P.CurrentStep(steps)
  local best, sticky
  for _, s in ipairs(steps or {}) do
    if type(s) == "table" and type(s.index) == "number" then
      if s.sticky then
        if not sticky or s.index < sticky.index then sticky = s end
      elseif not best or s.index < best.index then
        best = s
      end
    end
  end
  return best or sticky
end

-- Zeile für ein Mitglied. m = { name, class, level, xp, isRxp, guide, steps }, me = { guide, index }
-- status: same | behind | ahead | other (anderer Guide) | unknown (Guide nicht gemeldet) |
--         silent (RestedXP, teilt aber keine Schritte) | noRxp
function P.Row(m, me)
  local row = { name = m.name, class = m.class, level = m.level, xp = m.xp, guide = m.guide, lines = {} }
  local step = P.CurrentStep(m.steps)
  if not step then
    row.status = m.isRxp and "silent" or "noRxp"
    return row
  end
  row.index = step.index
  row.text = firstText(step.text) or step.title
  row.lines = P.Lines(step.text)
  if not (m.guide and me and me.guide and me.index) then
    row.status = "unknown"
  elseif m.guide ~= me.guide then
    row.status = "other"
  elseif step.index == me.index then
    row.status = "same"
  elseif step.index < me.index then
    row.status, row.diff = "behind", me.index - step.index
  else
    row.status, row.diff = "ahead", step.index - me.index
  end
  return row
end

function P.Label(row)
  local s = row.status
  if s == "same" then return L("PARTY_SAME") end
  if s == "behind" then return row.diff == 1 and L("PARTY_BEHIND_ONE") or string.format(L("PARTY_BEHIND"), row.diff) end
  if s == "ahead" then return row.diff == 1 and L("PARTY_AHEAD_ONE") or string.format(L("PARTY_AHEAD"), row.diff) end
  if s == "other" then return L("PARTY_OTHER_GUIDE") end
  if s == "noRxp" then return L("PARTY_NO_RXP") end
  if s == "silent" then return L("PARTY_SILENT") end
  return nil
end

-- „2 von 3 mit RestedXP“ (ohne einen selbst)
function P.Count(rows)
  local n = 0
  for _, r in ipairs(rows) do if r.status ~= "noRxp" then n = n + 1 end end
  return string.format(L("PARTY_COUNT"), n, #rows)
end

-- Je eigener Aufgabe (Zielnamen in Reihenfolge) der Stand der Mitglieder auf demselben Schritt:
-- { [i] = { { name, class, have, need, done }, … } }. Zuordnung über den Namen; spricht das
-- Mitglied eine andere Sprache, bei gleicher Anzahl Ziele über die Reihenfolge.
function P.TaskProgress(rows, objectiveNames)
  local out = {}
  for i = 1, #objectiveNames do out[i] = {} end
  for _, r in ipairs(rows) do
    if r.status == "same" and #r.lines > 0 then
      local byName = {}
      for _, l in ipairs(r.lines) do byName[l.name] = l end
      local sameCount = #r.lines == #objectiveNames
      for i, objName in ipairs(objectiveNames) do
        local l = byName[objName] or (sameCount and r.lines[i]) or nil
        if l then
          out[i][#out[i] + 1] = { name = r.name, class = r.class, have = l.have, need = l.need, done = l.done }
        end
      end
    end
  end
  return out
end

-- Zeile unter einer eigenen Aufgabe: „Uranov 15/30    Mira 30/30“ (Namen in Klassenfarbe, fertig grün)
function P.ProgressText(list, classHex, doneHex)
  if not (list and #list > 0) then return nil end
  local parts = {}
  for _, e in ipairs(list) do
    local count = e.have .. "/" .. e.need
    if e.done then count = "|c" .. doneHex .. count .. "|r" end
    parts[#parts + 1] = "|c" .. classHex(e.class) .. e.name .. "|r " .. count
  end
  return table.concat(parts, "    ")
end

-- Zweite Zeile in der Gruppen-Karte: gleicher Schritt → seine Zähler; sonst „Schritt 28 · Text“;
-- anderer Guide → „37-39 Hinterland · Schritt 4“
function P.StepLine(row)
  local s = row.status
  if s == "noRxp" or s == "silent" or not row.index then return nil end
  if s == "same" and #(row.lines or {}) > 0 then
    local out = {}
    for _, l in ipairs(row.lines) do out[#out + 1] = l.name .. "  " .. l.have .. "/" .. l.need end
    return table.concat(out, "\n")
  end
  local step = string.format(L("PARTY_STEP"), row.index)
  if s == "other" and row.guide then return row.guide .. " · " .. step end
  return row.text and (step .. " · " .. row.text) or step
end

-- Klassenfarbe als Farbcode (Spiel), sonst gedämpft
function P.ClassHex(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if not c then return ns.Theme and ns.Theme.Hex and ns.Theme.Hex("muted") or "ff8b8b98" end
  if c.colorStr then return c.colorStr end
  return string.format("ff%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5),
    math.floor(c.b * 255 + 0.5))
end

-- Spiel ------------------------------------------------------------------------------------------
P.guides, P.steps = {}, {}

local function shortName(name)
  return type(name) == "string" and (name:gsub("%-.*$", "")) or nil
end

local function enabled()
  return not (ns.db and ns.db.window and ns.db.window.party == false)
end
P.Enabled = enabled

-- Mitglieder der Gruppe (ohne einen selbst); im Schlachtzug schickt RestedXP nichts
function P:Members()
  local out = {}
  if not (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return out end
  local A = ns.Adapter
  for i = 1, 4 do
    local unit = "party" .. i
    local name = UnitName and UnitName(unit)
    if name and name ~= "" and name ~= UNKNOWNOBJECT then
      local info = A.GetPartyPlayer and A:GetPartyPlayer(name) or nil
      local steps = self.steps[name] or (A.GetPartySteps and A:GetPartySteps(name)) or nil
      local _, class = UnitClass(unit)
      out[#out + 1] = {
        name = name, class = class, level = UnitLevel(unit),
        xp = info and info.xp, isRxp = (info and info.isRxp) or steps ~= nil,
        guide = self.guides[name] or (info and info.guide), steps = steps,
      }
    end
  end
  return out
end

function P:Rows()
  if not enabled() then return {} end
  local g = ns.Adapter:GetGuide()
  local me = { guide = g and g.name, index = ns.Adapter:GetCurrentIndex() }
  local rows = {}
  for _, m in ipairs(self:Members()) do rows[#rows + 1] = P.Row(m, me) end
  return rows
end

-- Neu zeichnen gebündelt (Schritte kommen höchstens alle 0,2 s je Mitglied)
function P:Changed()
  if self.pending or not C_Timer then return end
  self.pending = true
  C_Timer.After(0.3, function()
    self.pending = false
    if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
  end)
end

function P:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  local me = UnitName and UnitName("player")
  ns.Adapter:HookParty(function(kind, sender, data)
    local name = shortName(sender)
    if not name or name == me then return end
    if kind == "announce" then
      self.guides[name] = data.guide
    elseif kind == "steps" then
      self.steps[name] = data
    end
    if enabled() then self:Changed() end
  end)
  local f = CreateFrame("Frame")
  f:RegisterEvent("GROUP_ROSTER_UPDATE")
  f:RegisterEvent("GROUP_LEFT")
  f:RegisterEvent("UNIT_LEVEL")
  f:SetScript("OnEvent", function(_, event, unit)
    -- Stufe: nur Gruppenmitglieder in einer Gruppe (sonst löste jedes Level-Up in der Nähe einen Neuaufbau aus)
    if event == "UNIT_LEVEL" and not (IsInGroup and IsInGroup() and type(unit) == "string" and unit:find("^party")) then
      return
    end
    if event == "GROUP_LEFT" then self.guides, self.steps = {}, {} end
    if enabled() then self:Changed() end
  end)
end
