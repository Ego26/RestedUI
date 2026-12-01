local ADDON, ns = ...

-- NPC-Nummer und -Titel selbst lernen (Teil 7: ohne Questie voll nutzbar). Beim Anvisieren oder
-- Mausberühren: Name → { id, sub } in RestedUIDB.npcs (für alle Charaktere). Questie hat Vorrang.
local B = {}
ns.NpcBook = B

-- „Creature-0-<server>-<instanz>-<zone>-<npcID>-<spawn>“ → npcID; andere Arten (Spieler, Pet) → nil
function B.IdFromGUID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind == "Creature" then return tonumber(id) end
  return nil
end

-- Zeile 2 des Tooltips: Titel („<Gastwirt>“ oder „Gastwirt“), aber nicht die Stufenzeile.
-- levelFmt: Stufen-Vorlage des Clients (z. B. TOOLTIP_UNIT_LEVEL „Stufe %s“)
function B.Subtitle(line, levelFmt)
  if type(line) ~= "string" or line == "" then return nil end
  local prefix = (levelFmt or ""):match("^(.-)%%") or ""
  prefix = prefix:gsub("%s+$", "")
  if prefix ~= "" and line:sub(1, #prefix) == prefix then return nil end
  local t = line:match("^<(.+)>$") or line
  return t ~= "" and t or nil
end

function B.Learn(store, name, id, sub)
  if not (store and name and id) then return end
  local e = store[name]
  if not e then
    store[name] = { id = id, sub = sub }
  else
    e.id = id
    if sub then e.sub = sub end
  end
end

function B.IdByName(store, name)
  local e = store and name and store[name]
  return e and e.id or nil
end

function B.SubByName(store, name)
  local e = store and name and store[name]
  return e and e.sub or nil
end

-- Im Spiel: Ziel/Maus beobachten (fehlertolerant, nur außerhalb von Kampfdaten-Sperren nötig)
function B.Start()
  if not (CreateFrame and ns.db) then return end
  ns.db.npcs = ns.db.npcs or {}
  local function learn(unit)
    if not (UnitExists and UnitExists(unit)) or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
    local id = B.IdFromGUID(UnitGUID and UnitGUID(unit))
    local name = UnitName and UnitName(unit)
    if not (id and name) then return end
    local sub
    if unit == "mouseover" and GameTooltip and GameTooltip:IsShown() then
      local line = _G.GameTooltipTextLeft2
      sub = B.Subtitle(line and line:GetText(), _G.TOOLTIP_UNIT_LEVEL or _G.UNIT_LEVEL_TEMPLATE)
    end
    B.Learn(ns.db.npcs, name, id, sub)
  end
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_TARGET_CHANGED")
  f:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
  f:SetScript("OnEvent", function(_, event)
    pcall(learn, event == "PLAYER_TARGET_CHANGED" and "target" or "mouseover")
  end)
end
