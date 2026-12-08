local ADDON, ns = ...

-- NPC-Nummer und -Titel selbst lernen (ohne Questie voll nutzbar). Beim Anvisieren oder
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

-- Beim Ansprechen drinnen/draußen merken (für „Im Gebäude“); names = Spiel- und Guide-Name
function B.LearnIndoor(store, names, indoors)
  if not store then return end
  for i = 1, 2 do
    local n = names and names[i]
    if type(n) == "string" and n ~= "" then
      store[n] = store[n] or {}
      store[n].indoor = indoors and true or false
    end
  end
end

function B.IndoorByName(store, name)
  local e = store and name and store[name]
  if e then return e.indoor end
  return nil
end

function B.IdByName(store, name)
  local e = store and name and store[name]
  return e and e.id or nil
end

function B.SubByName(store, name)
  local e = store and name and store[name]
  return e and e.sub or nil
end

-- Spielname zum Guide-Namen (Spieltest Booty Bay: Guide „Captain Aransas“, Spiel „Kapitänin Aransas“, keine
-- NPC-Nummer; /target sucht nur Namensanfänge). Gelernt, wenn ein NPC mit gleichem Nachnamen angeklickt,
-- berührt oder angesprochen wird. Nachname ab 4 Zeichen, Guide-Name mindestens zweiteilig.
local function lastWord(name)
  local w = type(name) == "string" and name:match("(%S+)%s*$")
  if not w or w == name or #w < 4 then return nil end
  return w:lower()
end

function B.LearnGameName(store, guideNames, unitName)
  if not (store and guideNames and type(unitName) == "string") then return false end
  local new = false
  for _, g in ipairs(guideNames) do
    local w = lastWord(g)
    if w and g ~= unitName and lastWord(unitName) == w then
      store[g] = store[g] or {}
      if store[g].game ~= unitName then
        store[g].game = unitName
        new = true
      end
    end
  end
  return new
end

-- Namen des aktuellen Stern-Ziels (NpcMarker); nicht bei Gegnern: ein Nachname träfe womöglich den falschen Mob
function B.StarNames(pick)
  if not (pick and pick.name and pick.marker == 1) then return nil end
  local names = { pick.name }
  if pick.alt then names[#names + 1] = pick.alt end
  if pick.alt2 then names[#names + 1] = pick.alt2 end
  return names
end

function B.GameName(store, guideName)
  local e = store and guideName and store[guideName]
  return e and e.game or nil
end

-- Angesprochener NPC (Gespräch/Quest-Fenster): Nummer unter dem Spiel-Namen und unter dem Namen,
-- den der aktuelle Guide-Schritt nennt (Guides sind meist englisch, der Client deutsch).
-- true, wenn etwas Neues gelernt wurde
function B.LearnInteraction(store, guid, unitName, stepName)
  local id = B.IdFromGUID(guid)
  if not (store and id) then return false end
  local new = false
  for _, n in ipairs({ unitName, stepName }) do
    if n and n ~= "" and B.IdByName(store, n) ~= id then
      B.Learn(store, n, id)
      new = true
    end
  end
  return new
end

-- Guide-Name des Schritt-NPCs, der zum angesprochenen NPC gehören darf: nur ohne Nummer und nur bei
-- Gesprächs-Schritten (Annehmen, Abgeben, Ansprechen, Gasthaus, Händler, Lehrer, Flugmeister). Bei
-- Töte-/Sammel-Schritten ist es ein Gegner (Spieltest: Gegner galt nach Gespräch mit dem Gastwirt als drinnen).
local TALK_KINDS = { accept = true, turnin = true, talk = true, home = true, vendor = true, train = true, fly = true }
local FIELD_KINDS = { kill = true, complete = true, collect = true }
function B.FieldStep(step)
  for _, t in ipairs(step and step.tasks or {}) do
    if FIELD_KINDS[t.kind] then return true end
  end
  return false
end

function B.TalkNpcName(step)
  local npc = step and step.npc
  if not (npc and npc.name and not npc.id) or B.FieldStep(step) then return nil end
  for _, t in ipairs(step.tasks or {}) do
    if TALK_KINDS[t.kind] then return npc.name end
  end
  return nil
end

-- Gerade angesprochener NPC: drinnen/draußen merken, unter Spiel-Namen und – wenn es der NPC des
-- Schritts ist – unter dem Guide-Namen. true, wenn sich etwas geändert hat
function B.LearnIndoorNow()
  local unitName = UnitName and UnitName("npc")
  if not unitName or (UnitIsPlayer and UnitIsPlayer("npc")) then return false end
  local names = { unitName }
  local vm = ns.GuideWindow and ns.GuideWindow.vm
  local gn = vm and vm.main and vm.main.npc
  local id = B.IdFromGUID(UnitGUID and UnitGUID("npc"))
  if gn and gn.name and gn.id and gn.id == id then names[2] = gn.name
  else names[2] = B.TalkNpcName(vm and vm.main) end
  local inside = IsIndoors and ns.Geo.Readable(IsIndoors()) and true or false
  local key = names[2] or names[1]
  local before = B.IndoorByName(ns.gdb.npcs, key)
  B.LearnIndoor(ns.gdb.npcs, names, inside)
  return before ~= inside
end

-- Im Spiel beobachten: Ziel, Maus (mit Titel aus dem Tooltip) und Gespräche mit NPCs
function B.Start()
  if not (CreateFrame and ns.gdb) then return end
  ns.gdb.npcs = ns.gdb.npcs or {}
  local function refresh()
    if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
  end
  local function stepNpcName()
    local vm = ns.GuideWindow and ns.GuideWindow.vm
    return B.TalkNpcName(vm and vm.main)
  end
  -- Spielname des Stern-Ziels gelernt → Karte neu zeichnen; der Stern bekommt das neue Makro
  -- (im Kampf erst danach, NpcMarker)
  local function learnStarName(name)
    local pick = ns.NpcMarker and ns.NpcMarker.pick
    if B.LearnGameName(ns.gdb.npcs, B.StarNames(pick), name) then refresh() end
  end
  local function learn(unit)
    if not (UnitExists and UnitExists(unit)) or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
    local id = B.IdFromGUID(UnitGUID and UnitGUID(unit))
    local name = UnitName and UnitName(unit)
    if not (id and name) then return end
    learnStarName(name)
    local sub
    -- Titel nur, wenn der Tooltip wirklich diese Einheit zeigt (sonst alter Inhalt)
    if unit == "mouseover" and GameTooltip and GameTooltip:IsShown() and GameTooltip.GetUnit then
      local _, tipUnit = GameTooltip:GetUnit()
      if tipUnit and UnitIsUnit and UnitIsUnit(tipUnit, unit) then
        local line = _G.GameTooltipTextLeft2
        sub = B.Subtitle(line and line:GetText(), _G.TOOLTIP_UNIT_LEVEL or _G.UNIT_LEVEL_TEMPLATE)
      end
    end
    local known = B.IdByName(ns.gdb.npcs, name) == id and (not sub or B.SubByName(ns.gdb.npcs, name) == sub)
    B.Learn(ns.gdb.npcs, name, id, sub)
    if not known and stepNpcName() == name then refresh() end
  end
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "GOSSIP_SHOW", "QUEST_DETAIL",
                       "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_GREETING" }) do
    pcall(f.RegisterEvent, f, e)
  end
  f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_TARGET_CHANGED" then
      pcall(learn, "target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
      pcall(learn, "mouseover")
    else
      local ok, new = pcall(B.LearnInteraction, ns.gdb.npcs, UnitGUID and UnitGUID("npc"),
        UnitName and UnitName("npc"), stepNpcName())
      if ok and new then refresh() end
      if B.IdFromGUID(UnitGUID and UnitGUID("npc")) then pcall(learnStarName, UnitName and UnitName("npc")) end
      local okI, changed = pcall(B.LearnIndoorNow)
      if okI and changed then refresh() end
    end
  end)
end
