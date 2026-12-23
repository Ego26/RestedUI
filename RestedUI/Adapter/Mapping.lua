local ADDON, ns = ...

-- Reine Übersetzung von RestedXP-Elementen/-Schritten in RestedUI-Modelle.
-- Kein Zugriff auf WoW-Globals; alles Nötige kommt über `deps`.

local Mapping = {}
ns.Mapping = Mapping

local KIND = {
  accept = "accept",
  turnin = "turnin",
  complete = "complete",
  collect = "collect",
  buy = "collect",
  target = "talk",
  unitscan = "talk",
  mob = "kill",
  fly = "fly",
  hs = "hearth",
  home = "home",
  vendor = "vendor",
  trainer = "train",
  use = "use",
  xp = "xp",
  ["goto"] = "goto",
}

local UNIT_LISTS = { "targets", "unitscan", "mobs" }

function Mapping.TaskKind(tag)
  return (tag and KIND[tag]) or "note"
end

-- RestedXP setzt vor viele Zeilen ein Symbol (functions.lua addon.icons). Ein bekanntes
-- Symbol am Textanfang bestimmt die Art und fällt weg (wir zeigen eigene Symbole);
-- Gegenstands- und unbekannte Symbole bleiben stehen.
-- Vergleich kleingeschrieben (die Guides schreiben „interface/…“); die ersten zwei stehen in
-- den echten Guide-Texten, die übrigen sind RestedXPs addon.icons.
local ICON_KIND = {
  { "chatbubble", "talk" }, { "crosshair/interact", "interact" },
  { "GossipGossipIcon", "talk" }, { "AvailableQuestIcon", "accept" }, { "DailyQuestIcon", "accept" },
  { "DailyActiveQuestIcon", "turnin" }, { "ActiveQuestIcon", "turnin" }, { "VendorGossipIcon", "collect" },
  { "BattleMasterGossipIcon", "kill" }, { "HealerGossipIcon", "complete" }, { "BankerGossipIcon", "vendor" },
  { "TaxiGossipIcon", "fly" }, { "Textures/fp", "fly" }, { "TRACKING/Innkeeper", "hearth" },
  { "TrainerGossipIcon", "train" }, { "MINIMAP/POIICONS", "goto" }, { "MinimapArrow", "goto" },
  { "ColumnIcon-FlagCapture", "goto" }, { "BattleBar-AbilityBadge", "xp" },
}

function Mapping.IconKind(text)
  if type(text) ~= "string" then return nil, text end
  local path, rest = text:match("^%s*|T([^|]*)|t%s*(.*)$")
  if not path then return nil, text end
  local lower = path:lower()
  for _, e in ipairs(ICON_KIND) do
    if lower:find(e[1]:lower(), 1, true) then return e[2], rest end
  end
  return nil, text
end

local function hasText(text)
  return type(text) == "string" and text ~= "" and text ~= " "
end

local function isMarkerOnly(el)
  -- Wegpunkte sind Marker – außer sie tragen Text („.goto … >> Head to …“), den zeigt RestedXP an
  if el.tag == "goto" then return not hasText(el.text) end
  -- text == nil heißt bei RestedXP „keine Anzeigezeile“ (GuideWindow.lua:1354-1360),
  -- z. B. .isOnQuest, .xp, .itemStat. Nur " " heißt „noch nicht geladen“.
  if el.text == nil then return true end
  if el.tag == "target" or el.tag == "mob" or el.tag == "unitscan" then
    return not hasText(el.text)
  end
  return false
end

-- Anzeige-Symbol eines „.complete“ nach Zielart (RestedXPs Questziele): Gegner/Gegenstand/Objekt
local OBJECTIVE_ICON = { monster = "kill", item = "collect", object = "interact" }

-- „.zone“-Schritt nennt im Text eine andere Zone als die, zu der er führt (RestedXPs deutsche Übersetzung:
-- „.zone Duskwood >> Lauf zum Teufelswald“): den Namen durch den der Zielzone ersetzen. Längere Namen
-- zuerst; steht die richtige Zone schon da, bleibt alles.
function Mapping.FixZoneName(text, right, zoneNames)
  if type(text) ~= "string" or type(right) ~= "string" or right == "" or text:find(right, 1, true) then
    return text
  end
  local list = {}
  for _, n in ipairs(zoneNames or {}) do
    if type(n) == "string" and #n >= 4 and n ~= right and not right:find(n, 1, true) then list[#list + 1] = n end
  end
  table.sort(list, function(a, b) return #a > #b end)
  for _, n in ipairs(list) do
    local i, j = text:find(n, 1, true)
    if i then return text:sub(1, i - 1) .. right .. text:sub(j + 1) end
  end
  return text
end

-- ctx: Kontext des Schritts für Namen in Spielsprache (GuideNames.StepContext)
-- Gegenstands-Symbole im Guide-Text (`|T134711:0|t[Name]`) in Reihenfolge: Symbol-ID und, falls direkt dahinter in
-- Klammern, der Name ohne Farbmarken. Pfade (Sprechblase) zählen nicht.
function Mapping.TextItemRefs(text)
  local out = {}
  if type(text) ~= "string" then return out end
  for id, pos in text:gmatch("|T(%d+)[^|]*|t()") do
    local name = text:match("^%[(.-)%]", pos)
    if name then name = ns.Text.Trim(ns.Text.Plain(name)) end
    out[#out + 1] = { icon = tonumber(id), name = (name and name ~= "") and name or nil }
  end
  return out
end

local BANK_TAGS = { bankdeposit = true, bankwithdraw = true }

-- Gegenstand einer Sammel-Zeile (`.collect id,menge`), sonst nil

local function collectItem(el)
  if el.tag ~= "collect" or not tonumber(el.id) then return nil end
  return { id = tonumber(el.id), qty = tonumber(el.qty) or 1, name = type(el.itemName) == "string" and el.itemName or nil }
end

function Mapping.MapElement(el, deps, ctx)
  if type(el) ~= "table" then return nil end
  local item = collectItem(el)
  local text, loading, logDone
  local kind = Mapping.TaskKind(el.tag)
  -- RestedXP füllt den Zieltext nur für aktive Schritte; sonst (Vorschau, Danach) Stand aus dem Questlog
  -- (Spieltest: „Lädt …“ blieb in der Vorschau für immer stehen)
  if not hasText(el.text) and el.tag == "complete" and el.questId and el.obj and deps.questObjective then
    local ok, t, finished = pcall(deps.questObjective, el.questId, el.obj)
    if ok and hasText(t) then text, logDone = t, finished and true or false end
  end
  -- Annahme/Abgabe wie RestedXPs eigenes Fenster: Spielwort + Questname aus dem Spiel (Spieltest Tanaris)
  if not text and deps.questActionText then
    local okQ, q = pcall(deps.questActionText, el)
    if okQ and hasText(q) then text = q end
  end
  if text then
    -- schon gesetzt (Questlog oder Questname)
  elseif hasText(el.text) then
    text = deps.formatText(el.text, ctx)
    if el.tag == "zone" and el.map and deps.mapName then
      local okN, right = pcall(deps.mapName, el.map)
      local okZ, names = pcall(function() return deps.zoneNames and deps.zoneNames() or nil end)
      if okN and okZ then text = Mapping.FixZoneName(text, right, names) end
    end
    local iconKind, stripped = Mapping.IconKind(text)
    if iconKind then
      text = stripped
      if kind == "note" then kind = iconKind end
    end
  else
    -- RestedXP füllt den Text erst, wenn der Schritt dran ist; Kartentipps lassen das weg (loading)
    text, loading = deps.L.LOADING, true
  end
  return {
    kind = kind,
    text = text,
    loading = loading,
    questId = el.questId,
    -- RestedXP setzt completed=true auf jeder textOnly-Zeile, nur um die Checkbox
    -- auszublenden (GuideWindow.lua:1346-1349). Das sind Anweisungen, nie „erledigt“.
    completed = ((el.completed or logDone) and not el.textOnly) and true or false,
    info = el.textOnly and true or false,
    skipped = el.skip and true or false,
    canToggle = (el.tag == nil and not el.textOnly) and true or false,
    -- Abgabe mit negativer Quest-ID im Guide: optional (functions.lua:1415)
    optional = el.skipIfMissing and true or false,
    icon = (el.tag == "complete" and el.obj and deps.objectiveType)
      and OBJECTIVE_ICON[deps.objectiveType(el.questId, el.obj) or ""] or nil,
    hidden = isMarkerOnly(el),
    -- Farmschritt „.reputation Fraktion,Stufe[,Wert]“: Ziel für ns.RepCheck (Leiste + eigener Stand);
    -- operator == false heißt „unter der Stufe“, eine Bedingung statt eines Ziels
    repGoal = (el.tag == "reputation" and el.faction and el.standing)
      and { faction = el.faction, standing = el.standing, value = el.repValue or 0, below = el.operator == false }
      or nil,
    -- Farmschritt „.xp 37+57500“: Ziel für ns.XPGoal (Leiste + eigener Stand). Bedingungen (überspringen,
    -- springen, „unter Stufe“) sind keine Ziele
    xpGoal = (el.tag == "xp" and el.level and not (el.skipstep or el.ref or el.reverseLogic))
      and { level = el.level, xp = el.xp or 0 } or nil,
    -- „Click here …“-Zeile (RestedXPs .link): Klick öffnet RestedXPs Fenster zum Kopieren der Adresse
    -- (Reddit: ohne die Adresse lief der Klick mit RestedUI ins Leere)
    url = (el.tag == "link" and type(el.url) == "string" and el.url ~= "") and el.url or nil,
    -- Gegenstand anklicken (Spec 2026-12-11): Tooltip, Chat-Link, Suche im Auktionshaus
    itemId = item and item.id or nil,
    qty = item and item.qty or nil,
    itemName = item and item.name or nil,
    items = item and { item } or nil,
    ref = el,
  }
end

local function firstUnit(el)
  for _, key in ipairs(UNIT_LISTS) do
    local list = el[key]
    if type(list) == "table" and list[1] ~= nil then
      return list[1]
    end
  end
end

-- Name aus dem Guide (englisch) in Spielsprache, wie RestedXPs Zielmakro (Spieltest: der Stern fand
-- „Trackmaster Zherin“ im deutschen Spiel nicht); ohne Übersetzung bleibt der Guide-Name
local function localName(name, deps)
  if not deps.creatureName then return name end
  local ok, out = pcall(deps.creatureName, name)
  return (ok and type(out) == "string" and out ~= "") and out or name
end

local function toNpc(entry, deps)
  local id = tonumber(entry)
  if id then
    local name = deps.npcName and deps.npcName(id) or nil
    return { id = id, name = name }
  end
  local guide = tostring(entry)
  local name = localName(guide, deps)
  -- ohne Questie: selbst gelernte Nummer zum Namen. Guide-Name dazu: Questie nennt den NPC
  -- oft so, wenn RestedXPs Übersetzung abweicht (Spieltest „Prospector Stormpike“/„Sturmlanze“)
  -- Nummer erst nach der Quest-Zuordnung (MapStep: Questie hat Vorrang vor der Namenssuche)
  return { name = name, alt = guide ~= name and guide or nil }
end

-- Namen aus RestedXPs Ziel-Listen (für den Stern auf dem NPC): targets/unitscan freundlich, mobs Gegner
local UNIT_ENEMY = { targets = false, unitscan = false, mobs = true }
local function collectUnits(out, el, deps, seen)
  for _, key in ipairs(UNIT_LISTS) do
    local list = el[key]
    if type(list) == "table" then
      for _, entry in ipairs(list) do
        local name = tonumber(entry) and (deps.npcName and deps.npcName(tonumber(entry))) or nil
        -- Guide-Name als zweiter Name: Forever übersetzt nicht jeden NPC (Spieltest „Captain Garran Mumm“)
        local alt
        if not tonumber(entry) then
          alt = tostring(entry)
          name = localName(alt, deps)
          if alt == name then alt = nil end
        end
        if name and name ~= "" and not seen[name] then
          seen[name] = true
          out[#out + 1] = { name = name, alt = alt, enemy = UNIT_ENEMY[key] }
        end
      end
    end
  end
end

function Mapping.MapStep(step, deps)
  local out = {
    index = step.index,
    title = step.title,
    completed = step.completed and true or false,
    sticky = step.sticky and true or false,
    tasks = {},
    npc = nil,
    location = nil,
    units = {},
    -- Kauf im Auktionshaus (`#ah`, RestedXP speichert einen leeren Text) und die Gegenstände des Schritts
    ah = step.ah ~= nil,
    items = {},
  }
  local textOf = {}
  local seenUnits = {}
  local elements = step.elements or {}
  local bankItems = {}
  local okC, ctx = pcall(function() return deps.stepContext and deps.stepContext(step) or nil end)
  ctx = okC and ctx or nil
  for i = 1, #elements do
    local el = elements[i]
    if type(el) == "table" then
      collectUnits(out.units, el, deps, seenUnits)
      if not out.npc then
        local unit = firstUnit(el)
        if unit ~= nil then out.npc = toNpc(unit, deps) end
      end
      if not out.location and el.tag == "goto" and el.zone then
        out.location = { mapID = el.zone, x = el.x, y = el.y }
      end
      -- Rundweg (`#loop` mit `.waypoint`, ohne `.goto`): erster Wegpunkt als Gebiet, nur für Zone und
      -- Kartenausschnitt im Fenster (Spieltest Schlingendorntal II); Pfeil und Karten-Punkte nutzen ihn nicht
      if not out.area and el.tag == "waypoint" and el.zone and el.x and el.y then
        out.area = { mapID = el.zone, x = el.x, y = el.y }
      end
      local item = collectItem(el)
      if item then out.items[#out.items + 1] = item end
      -- „.bankdeposit/.bankwithdraw“: Gegenstände nur für Tooltips der Textzeilen (Spieltest Gimblethorn), nicht für
      -- die Einkaufsliste
      if BANK_TAGS[el.tag] and type(el.items) == "table" then
        for _, id in ipairs(el.items) do
          if tonumber(id) then bankItems[#bankItems + 1] = { id = tonumber(id), qty = 1, bank = true } end
        end
      end
      local task = Mapping.MapElement(el, deps, ctx)
      if task and not task.hidden then
        out.tasks[#out.tasks + 1] = task
        textOf[task] = el.text
      end
    end
  end
  Mapping.LinkTextItems(out, textOf, deps.itemIcon, bankItems)
  Mapping.GameItemNames(out, textOf, deps)
  Mapping.BankItemState(out, deps.bagCount)
  Mapping.StranglethornPages(out, textOf, deps.itemIcon)
  if deps.npcResolver and not (out.npc and out.npc.id) then
    Mapping.ResolveNpc(out, deps.npcResolver)
  end
  -- sonst über den Namen: Guide-Name zuerst (englisch wie QuestieDB, und Forever lässt viele Namen
  -- englisch), dann RestedXPs Übersetzung (Spieltest: „Caylais Moonfeather“ → „Teldira Mondfeder“)
  if out.npc and not out.npc.id then
    out.npc.id = Mapping.IdByName(deps, out.npc.alt, out.npc.name, Mapping.OnlyFriendlyName(elements))
  end
  Mapping.UnitIds(out, deps)
  if out.location then out.area = nil end
  return out
end

-- Textzeilen mit Gegenstandssymbol („|T134711:0|t[Schwaches Zauberöl] und …“) bekommen die Gegenstände des
-- Schritts, deren Symbol darin steht – über die Symbol-ID, nicht den (übersetzten) Namen. „[Zauberstab]“ ist eine
-- Gruppe ohne .collect und bleibt Text.
-- Mehrere Gegenstände mit demselben Symbol (Review: Eber- und Wolfsfleisch, 133970): der Name hinter dem Symbol
-- entscheidet; passt er zu keinem, kommen alle zur Auswahl – nie stillschweigend der falsche.
local function sameName(a, b) return a and b and a:lower() == b:lower() end

-- Bank-Zeilen (Gegenstände der „.bankdeposit“-Zeile): nicht in den Taschen → abgehakt (Nutzerwunsch Gimblethorn:
-- „habe ich das überhaupt dabei?“)
function Mapping.BankItemState(out, bagCount)
  if not bagCount then return end
  for _, task in ipairs(out.tasks) do
    local items = task.items
    if items and #items > 0 then
      local bank, none = true, true
      for _, item in ipairs(items) do
        if not item.bank then bank = false end
        local ok, n = pcall(bagCount, item.id)
        if not ok or (tonumber(n) or 0) > 0 then none = false end
      end
      if bank and none then task.completed, task.info = true, false end
    end
  end
end

-- „[Name]“ hinter einem Gegenstandssymbol → Name aus dem Spiel (Nutzerwunsch: kein Deutsch-Englisch-Gemisch wie
-- „[Roc Gizzard]“). Nur wenn genau ein Gegenstand der Zeile dieses Symbol hat und das Spiel den Namen kennt.
function Mapping.GameItemNames(out, textOf, deps)
  if not (deps.gameItemName and deps.itemIcon) then return end
  for _, task in ipairs(out.tasks) do
    if task.items and type(task.text) == "string" then
      for _, ref in ipairs(Mapping.TextItemRefs(textOf[task])) do
        local match, n = nil, 0
        for _, item in ipairs(task.items) do
          local ok, icon = pcall(deps.itemIcon, item.id)
          if ok and icon == ref.icon then match, n = item, n + 1 end
        end
        if ref.name and n == 1 then
          local ok, game = pcall(deps.gameItemName, match.id)
          if ok and type(game) == "string" and game ~= "" and game ~= ref.name then
            local from = "[" .. ref.name .. "]"
            local a, b = task.text:find(from, 1, true)
            if a then task.text = task.text:sub(1, a - 1) .. "[" .. game .. "]" .. task.text:sub(b + 1) end
          end
        end
      end
    end
  end
end

function Mapping.LinkTextItems(out, textOf, itemIcon, extra)
  if not itemIcon or #out.items + #(extra or {}) == 0 then return end
  local byIcon = {}
  for _, list in ipairs({ out.items, extra or {} }) do
    for _, item in ipairs(list) do
      local ok, icon = pcall(itemIcon, item.id)
      if ok and icon then
        byIcon[icon] = byIcon[icon] or {}
        table.insert(byIcon[icon], item)
      end
    end
  end
  for _, task in ipairs(out.tasks) do
    if not task.items then
      local list, seen = nil, {}
      local function add(item)
        if seen[item] then return end
        seen[item] = true
        list = list or {}
        list[#list + 1] = item
      end
      for _, ref in ipairs(Mapping.TextItemRefs(textOf[task])) do
        local candidates = byIcon[ref.icon] or {}
        local match
        for _, item in ipairs(candidates) do
          if sameName(item.name, ref.name) then match = item end
        end
        if match then add(match) else for _, item in ipairs(candidates) do add(item) end end
      end
      task.items = list
    end
  end
end

-- Seiten von „Die grünen Hügel des Schlingendorntals“: Gegenstand 2724 + N (Seite 1 = 2725 … Seite 27 = 2751).
-- Der Bank-Schritt nennt sie nur als Text („Kapitel.1 erfordert: Seiten 1,4,6,8“), ohne `.collect` (Spieltest
-- 42-44, Bankier Newton Burnside). Nur wenn der Schritt die Seiten selbst zeigt (Symbol oder Name); die Zahlenliste
-- hinter dem letzten Doppelpunkt, sprachunabhängig. → out.pages (Einkaufsliste, Bank zählt mit), Kapitelzeilen
-- bekommen ihre Seiten zum Anklicken.
local PAGE_BASE, PAGE_MAX = 2724, 27
function Mapping.StranglethornPages(out, textOf, itemIcon)
  local okI, icon = pcall(function() return itemIcon and itemIcon(PAGE_BASE + 1) end)
  icon = okI and icon or nil
  local shown = false
  for _, task in ipairs(out.tasks) do
    for _, ref in ipairs(Mapping.TextItemRefs(textOf[task])) do
      if (icon and ref.icon == icon) or (ref.name and ref.name:find("Hills of Stranglethorn", 1, true)) then shown = true end
    end
  end
  if not shown then return end
  local pages, seen = {}, {}
  for _, task in ipairs(out.tasks) do
    local text = type(textOf[task]) == "string" and ns.Text.Plain(textOf[task]) or ""
    local list = text:match(":[^:]-(%d+[%d%s,]*,[%d%s,]*%d)[%s%.]*$")
    if list then
      -- Kapitel: erste Zahl vor dem Doppelpunkt („Kapitel.1 erfordert:“)
      local chapter = tonumber((text:match("^(.*):") or ""):match("(%d+)"))
      local items = {}
      for n in list:gmatch("%d+") do
        n = tonumber(n)
        if n >= 1 and n <= PAGE_MAX then
          local id = PAGE_BASE + n
          if not seen[id] then
            seen[id] = { id = id, qty = 1, bank = true, page = n, chapter = chapter }
            pages[#pages + 1] = seen[id]
          end
          items[#items + 1] = seen[id]
        end
      end
      if #items > 0 and not task.items then task.items = items end
    end
  end
  if #pages > 0 then out.pages = pages end
end

local function plain(s) return ns.Text.Trim(ns.Text.Plain(s)):lower() end

-- Nummern für die Ziel-Namen: damit fragen Stern und Totenkopf den Namen beim Spiel ab (Forever nennt
-- NPCs und Gegner oft anders als RestedXPs Übersetzung). NPC des Schritts; Gegner der Quest aus Questie,
-- passend zum Guide-Namen; sonst selbst gelernt (Spiel- oder Guide-Name)
function Mapping.UnitIds(out, deps)
  local creatures
  local function questCreatures()
    if creatures then return creatures end
    creatures = {}
    if not deps.questCreatures then return creatures end
    for _, t in ipairs(out.tasks) do
      if t.questId and (t.kind == "complete" or t.kind == "kill") then
        local ok, list = pcall(deps.questCreatures, t.questId)
        for _, c in ipairs(ok and type(list) == "table" and list or {}) do
          local key = c.name and plain(c.name)
          if key and c.id and not creatures[key] then creatures[key] = c.id end
        end
      end
    end
    return creatures
  end
  for _, u in ipairs(out.units) do
    if not u.id and out.npc and out.npc.id and u.name == out.npc.name then u.id = out.npc.id end
    if not u.id and u.enemy then
      local c = questCreatures()
      u.id = (u.alt and c[plain(u.alt)]) or c[plain(u.name)]
    end
    if not u.id then u.id = Mapping.IdByName(deps, u.alt, u.name) end
  end
end

-- Der eine NPC-Name im Text des Schritts („Sprich mit |cRXP_FRIENDLY_Caylais Mondfeder|r“) – so heißt er
-- in QuestieDBs deutscher Übersetzung meist. Nennt der Schritt mehrere, nil (nicht raten).
function Mapping.OnlyFriendlyName(elements)
  local found
  for _, el in ipairs(elements or {}) do
    if type(el) == "table" and type(el.text) == "string" then
      for n in el.text:gmatch("|cRXP_FRIENDLY_(.-)|r") do
        n = n:gsub("^%s+", ""):gsub("%s+$", "")
        if n ~= "" then
          if found and found ~= n then return nil end
          found = n
        end
      end
    end
  end
  return found
end

-- NPC-Nummer über Namen (QuestieDB-Namenssuche oder selbst gelernt), Namen der Reihe nach
function Mapping.IdByName(deps, ...)
  if not deps.npcIdByName then return nil end
  for i = 1, select("#", ...) do
    local n = select(i, ...)
    if type(n) == "string" and n ~= "" then
      local ok, id = pcall(deps.npcIdByName, n)
      if ok and id then return id end
    end
  end
  return nil
end

-- NPC-ID über die Quest: Questgeber/Abnehmer/Ziel-Gegner. Hat RestedXP einen Namen,
-- muss er passen (sonst lieber kein Modell als ein falsches).
local NPC_KINDS = { "talk", "turnin", "accept", "complete", "kill" }
function Mapping.ResolveNpc(out, resolver)
  for _, kind in ipairs(NPC_KINDS) do
    for _, t in ipairs(out.tasks) do
      if t.kind == kind and t.questId then
        local id, name = resolver(t)
        if id then
          if out.npc and out.npc.name then
            if plain(name) == plain(out.npc.name) or (out.npc.alt and plain(name) == plain(out.npc.alt)) then
              out.npc.id = id
              return
            end
          else
            out.npc = { id = id, name = name }
            return
          end
        end
      end
    end
  end
end
