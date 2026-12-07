local ADDON, ns = ...

-- XP-Farmschritt („.xp 37+57500“: „Farmt, bis ihr 57.500/76.100 Erfahrungspunkte in Stufe 37 seid“): eigener
-- Stand als Leiste und wie viele Gegner noch fehlen, gemessen am Mittel der letzten Kills (Nutzerwunsch).
-- RestedXPs Text bleibt; die Zeile kommt darunter wie beim Ruf-Farmschritt (ns.RepCheck).
local X = {}
ns.XPGoal = X

X.KILLS = 5 -- so viele letzte Kills ergeben das Mittel

local function L(k) return ns.L[k] end

local function number(n)
  if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
  return tostring(n)
end

-- Ziel eines RestedXP-Farmschritts (functions.lua xp) → Stufe, in der es liegt, und XP darin.
-- xp >= 1: so viel in die Stufe; 0 < xp < 1: Anteil der Stufe; xp < 0: so weit vor der Stufe; 0: Stufe
-- erreichen. max = XP der Zielstufe (nur bekannt, wenn man in ihr ist; sonst nil → need nil)
function X.Need(goal, max)
  local level, xp = goal.level, goal.xp or 0
  if xp >= 1 then return level, xp end
  if xp > 0 then return level, max and math.floor(max * xp) end
  if xp < 0 then return level - 1, max and (max + xp) end
  return level - 1, max
end

-- Gegner, die noch fehlen: left XP, rested = Erholungspool des Spiels (doppelte XP, bis so viel verdient ist;
-- der Bonus ist die Hälfte davon), avg = mittlere Kill-XP ohne Bonus
function X.KillsLeft(left, rested, avg)
  if not (avg and avg > 0) then return nil end
  local bonus = math.min((rested or 0) / 2, left / 2)
  return math.max(1, math.ceil((left - bonus) / avg))
end

-- p = { level, cur, max, rested } des Spielers → Zeile für das Fenster oder nil (erreicht: RestedXP hakt ab)
--   { met = false, progress = 0..1, detail = "41.230 / 57.500 XP · noch ~14 Mobs", tone = "gold" }
function X.Status(goal, p, avg)
  local target = X.Need(goal, nil)
  if p.level > target then return nil end
  if p.level < target then
    -- frühere Stufe: Stand in ihr; was danach kommt, kennt das Spiel noch nicht
    if not (p.max and p.max > 0) then return nil end
    return { met = false, tone = "gold", progress = math.min(1, p.cur / p.max),
             detail = string.format(L("XP_LEVEL_NOW"), p.level, number(p.cur), number(p.max)) }
  end
  local _, need = X.Need(goal, p.max)
  if not (need and need > 0) or p.cur >= need then return nil end
  local detail = string.format(L("XP_NOW"), number(p.cur), number(need))
  local kills = X.KillsLeft(need - p.cur, p.rested, avg)
  if kills then
    detail = detail .. " · " .. (kills == 1 and L("XP_KILL_ONE") or string.format(L("XP_KILLS"), kills))
  end
  return { met = false, tone = "gold", progress = math.max(0, math.min(1, p.cur / need)), detail = detail }
end

-- Chat-Meldungen ------------------------------------------------------------------------------------
local function escape(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end

-- Formatstring des Spiels → Lua-Muster ab Zeilenanfang (%s → Text, %d → Zahl; „%1$s“ wie „%s“)
local function pattern(fmt)
  if type(fmt) ~= "string" then return nil end
  fmt = fmt:gsub("%%%d+%$", "%%")
  local out, i = { "^" }, 1
  while true do
    local s, e, kind = fmt:find("%%([sd])", i)
    if not s then out[#out + 1] = escape(fmt:sub(i)); break end
    out[#out + 1] = escape(fmt:sub(i, s - 1))
    out[#out + 1] = kind == "s" and "(.-)" or "(%d+)"
    i = e + 1
  end
  return table.concat(out)
end

-- plain: „%s dies, you gain %d experience.“, rested: dasselbe mit „(%s exp %s bonus)“
function X.Patterns(plain, rested)
  return { plain = pattern(plain), rested = pattern(rested) }
end

-- Meldung → XP des Kills ohne Erholungsbonus, nil wenn es kein Kill ist (Quest-XP, Entdecken)
function X.ParseKill(msg, pats)
  if type(msg) ~= "string" or not pats.plain then return nil end
  if pats.rested then
    local _, total, bonus = msg:match(pats.rested)
    local t, b = tonumber(total), bonus and tonumber(bonus:match("%d+"))
    if t and b then return t - b end
  end
  local _, total = msg:match(pats.plain)
  return tonumber(total)
end

-- letzte Kills (nur diese Sitzung: bis zum ersten Kill keine geratene Zahl)
local Proto = {}
Proto.__index = Proto

function X.New() return setmetatable({ kills = {} }, Proto) end

function Proto:AddKill(xp)
  local k = self.kills
  table.insert(k, 1, xp)
  k[X.KILLS + 1] = nil
end

function Proto:Average()
  local k = self.kills
  if #k == 0 then return nil end
  local sum = 0
  for _, v in ipairs(k) do sum = sum + v end
  return sum / #k
end

X.track = X.New()

-- Spiel ---------------------------------------------------------------------------------------------
function X:ForTask(task)
  local goal = task and task.xpGoal
  if type(goal) ~= "table" or task.completed or task.skipped or not (UnitLevel and UnitXP and UnitXPMax) then
    return nil
  end
  local p = { level = UnitLevel("player"), cur = UnitXP("player"), max = UnitXPMax("player"),
              rested = GetXPExhaustion and GetXPExhaustion() or 0 }
  if not (p.level and p.cur) then return nil end
  return X.Status(goal, p, self.track:Average())
end

-- XP oder Erholung geändert, Kill gemeldet: Fenster neu zeichnen (gebündelt)
function X:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  local pats = X.Patterns(_G.COMBATLOG_XPGAIN_FIRSTPERSON, _G.COMBATLOG_XPGAIN_EXHAUSTION1)
  local refresh = ns.Coalesce(function()
    if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
  end)
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_XP_UPDATE")
  f:RegisterEvent("UPDATE_EXHAUSTION")
  f:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN")
  f:SetScript("OnEvent", function(_, event, msg)
    if event == "CHAT_MSG_COMBAT_XP_GAIN" then
      -- im Kampf kann die Meldung geheim sein (Forever): dann zählt dieser Kill nicht
      local ok, xp = pcall(X.ParseKill, msg, pats)
      if ok and xp and xp > 0 then self.track:AddKill(xp) end
    end
    refresh()
  end)
end
