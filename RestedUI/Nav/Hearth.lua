local ADDON, ns = ...

-- Ruhestein (Reiseart wie bei Zygor). Das Spiel nennt nur den Namen des Heimatorts (GetBindLocation),
-- keine Koordinaten: RestedUI merkt sich den Ort je Charakter beim Setzen (am Gastwirt) und nach jeder
-- Ruhestein-Reise (Ankunft). Ob der Guide ihn gerade vorsieht, steht in RestedXPs „.hs“-Schritten.
local H = {}
ns.Hearth = H

H.ITEM, H.SPELL = 6948, 8690
H.ARRIVE_WINDOW = 90 -- s nach dem Zauber: Ankunft lernen

function H.Learn(store, name, point)
  if not (store and type(name) == "string" and name ~= "" and point and point.wx and not point.stale) then
    return false
  end
  store[name] = { wx = point.wx, wy = point.wy, instance = point.instance }
  return true
end

function H.Point(store, name)
  local p = store and name and store[name]
  if p and p.wx then return { wx = p.wx, wy = p.wy, instance = p.instance } end
  return nil
end

-- offene „Ruhestein benutzen“-Aufgabe (RestedXP .hs) in einem aktiven Schritt
function H.GuideWants(steps)
  for _, s in ipairs(steps or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if t.kind == "hearth" and not t.info and t.ref and t.ref.tag == "hs" and not (t.completed or t.skipped) then
        return true
      end
    end
  end
  return false
end

-- Ruhestein im Gepäck und nicht abklingend
function H.Ready()
  if GetItemCount and (GetItemCount(H.ITEM) or 0) == 0 then return false end
  local getCD = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not getCD then return false end
  local ok, start, duration = pcall(getCD, H.ITEM)
  if not ok then return false end
  start, duration = ns.Geo.Readable(start), ns.Geo.Readable(duration)
  return not (start and duration and duration > 1.5 and start + duration > GetTime())
end

local function bindName()
  local name = GetBindLocation and GetBindLocation()
  return (type(name) == "string" and name ~= "") and name or nil
end

local function learnHere()
  local hbd = LibStub and LibStub("HereBeDragons-2.0", true)
  local p = hbd and ns.Geo.PlayerPoint(hbd)
  if ns.cdb and H.Learn(ns.cdb.hearth, bindName(), p) and ns.Navigator then ns.Navigator:Invalidate() end
end

-- Was der Navigator braucht: nil, wenn der Ruhestein nicht bereit ist
function H.Info()
  local name = bindName()
  if not (name and H.Ready()) then return nil end
  local A = ns.Adapter
  local okS, steps = pcall(A.GetActiveSteps, A)
  local guide = okS and H.GuideWants(steps) or false
  local reserved = false
  if not guide then
    local okC, cur = pcall(A.GetCurrentIndex, A)
    local okU, up = pcall(A.FindUpcomingHearth, A, ((okC and cur) or 1) - 1, 9)
    reserved = okU and up ~= nil
  end
  return { ready = true, name = name, guide = guide, reserved = reserved,
           point = H.Point(ns.cdb and ns.cdb.hearth, name) }
end

function H:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  local f = CreateFrame("Frame")
  f:RegisterEvent("HEARTHSTONE_BOUND")
  f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "HEARTHSTONE_BOUND" then
      -- am Gastwirt gesetzt: hier ist der Heimatort
      C_Timer.After(0.5, function() pcall(learnHere) end)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
      if unit == "player" and spellID == H.SPELL then
        H.pending = GetTime()
        C_Timer.After(3, function() H.Arrive() end)
      end
    elseif event == "PLAYER_ENTERING_WORLD" and H.pending then
      -- Ruhestein auf einen anderen Kontinent: nach dem Ladebildschirm
      C_Timer.After(2, function() H.Arrive() end)
    end
  end)
end

function H.Arrive()
  if not (H.pending and GetTime() - H.pending < H.ARRIVE_WINDOW) then return end
  H.pending = nil
  pcall(learnHere)
end
