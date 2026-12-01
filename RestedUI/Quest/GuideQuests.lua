local ADDON, ns = ...

-- Questgeber und Ort aus RestedXP-Guide-Texten (Teil 7: ohne Questie voll nutzbar).
-- Je Schritt: `.accept <id> >>…` + Questgeber + letztes `.goto` desselben Schritts (das `.goto`
-- steht oft nach dem `.accept`). Questgeber: der NPC aus der Textzeile direkt vor dem `.accept`
-- („Sprecht mit |cRXP_FRIENDLY_Name|r“), sonst das einzige `.target` des Schritts.
-- Rein, ohne WoW-Funktionen; den Ort löst resolve(zone, x, y) auf (Adapter: RestedXP GetMapInfo).
local GQ = {}
ns.GuideQuests = GQ

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local function plain(t)
  return (t:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c[%w_]+", ""):gsub("|r", ""))
end

-- Text nach „>>“ ohne Farbcodes und ohne führendes „Accept“ / „Annehmen:“
local function questName(rest)
  local t = rest:match(">>(.*)$")
  if not t then return nil end
  t = trim(plain(t))
  t = trim((t:gsub("^[Aa]ccept%s+", ""):gsub("^[Aa]nnehmen:?%s+", "")))
  return t ~= "" and t or nil
end

-- erster freundlicher NPC einer Textzeile (|cRXP_FRIENDLY_Name|r); nil bei mehreren
local function friendlyOf(line)
  local names = {}
  for n in line:gmatch("|cRXP_FRIENDLY_(.-)|r") do names[#names + 1] = trim(n) end
  return (#names == 1) and names[1] or nil
end

local function flush(step, index, resolve)
  if not step.accepts[1] then return end
  local loc = step.goto and resolve(step.goto.zone, step.goto.x, step.goto.y) or nil
  local single = (#step.targets == 1) and step.targets[1] or nil
  -- Kurzname aus dem Text („Vincent“) → voller Name aus .target („Vincent Hyal“)
  local function full(giver)
    if not giver then return single end
    for _, t in ipairs(step.targets) do
      if t == giver or t:sub(1, #giver + 1) == giver .. " " then return t end
    end
    return giver
  end
  for _, a in ipairs(step.accepts) do
    local q = index[a.id] or { id = a.id, starters = {} }
    q.name = q.name or a.name
    q.starters[#q.starters + 1] = {
      kind = "npc", name = full(a.giver),
      uiMap = loc and loc.uiMap, x = loc and loc.x, y = loc and loc.y, world = loc and loc.world,
    }
    index[a.id] = q
  end
end

-- text: Guide-Text; resolve(zone, x, y) → { uiMap, x, y } oder { uiMap, world = { wx, wy, instance } }
-- Rückgabe: { [questId] = { id, name, starters = { { kind, name, uiMap, x, y, world } } } }
function GQ.Parse(text, resolve)
  local index = {}
  local step = { accepts = {}, targets = {} }
  local lastFriendly
  for line in (text or ""):gmatch("[^\r\n]+") do
    line = trim(line)
    if line:match("^step") then
      flush(step, index, resolve)
      step, lastFriendly = { accepts = {}, targets = {} }, nil
    else
      local id, rest = line:match("^%.accept%s+(%d+)(.*)$")
      if id then
        step.accepts[#step.accepts + 1] = { id = tonumber(id), name = questName(rest), giver = lastFriendly }
      else
        local zone, x, y = line:match("^%.goto%s+([^,]+),%s*([%-%d%.]+),%s*([%-%d%.]+)")
        if zone then
          step.goto = { zone = trim(zone), x = x, y = y }
        else
          local target = line:match("^%.target%s+(.+)$")
          if target then
            for name in (target:gsub("^%+", "")):gmatch("[^,]+") do
              name = trim((name:gsub("^%+", "")))
              if name ~= "" then step.targets[#step.targets + 1] = name end
            end
          elseif line:match("^>>") then
            lastFriendly = friendlyOf(line)
          end
        end
      end
    end
  end
  flush(step, index, resolve)
  return index
end

local function sameStarter(a, b)
  local aw, bw = a.world, b.world
  return a.name == b.name and a.uiMap == b.uiMap and a.x == b.x and a.y == b.y
    and (aw and aw.wx) == (bw and bw.wx) and (aw and aw.wy) == (bw and bw.wy)
end

-- Index b in a übernehmen (mehrere Guides); gleiche Questgeber nur einmal
function GQ.Merge(a, b)
  for id, q in pairs(b or {}) do
    local t = a[id]
    if not t then
      a[id] = { id = id, name = q.name, starters = {} }
      t = a[id]
    end
    t.name = t.name or q.name
    for _, s in ipairs(q.starters) do
      local dup = false
      for _, o in ipairs(t.starters) do if sameStarter(o, s) then dup = true break end end
      if not dup then t.starters[#t.starters + 1] = s end
    end
  end
  return a
end
