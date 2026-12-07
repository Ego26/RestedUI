local ADDON, ns = ...

-- „Bevor du gehst“: Verlässt man einen Ort mit Gasthaus (IsResting) und das nächste Ziel liegt weit weg,
-- zeigt RestedUI, was vorher noch fehlt – Reparatur, Taschenplatz, Essen und Trinken, Munition, Ausbilder.
-- Fehlendes in Orange mit „Hin“ (der Pfeil führt kurz zum passenden NPC), was hier nicht geht in Grau,
-- was schon passt in einer grünen Zeile. Weder RestedXP noch Zygor prüfen das laufend.
local D = {}
ns.Departure = D

D.REPAIR_BELOW = 0.6   -- Haltbarkeit (Summe aller Teile) darunter: reparieren
D.BAGS_MIN = 2         -- so wenige freie Plätze oder weniger: melden
D.FOOD_MIN = 10        -- Essen und Trinken (Stück) darunter: melden
D.FOOD_FROM_LEVEL = 6  -- vorher regeneriert man ohne Essen schnell genug
D.AMMO_MIN = 600       -- Jäger: drei Stapel
D.FAR = 300            -- yd: so weit weg ist das nächste Ziel „außerhalb des Ortes“
D.HUB_RADIUS = 250     -- yd: NPCs in diesem Umkreis gehören zum Ort
D.ERRAND_REACHED = 6   -- yd: beim NPC angekommen
D.ERRAND_TALK = 20     -- yd: Händler-/Lehrerfenster so nah am Ziel-NPC geöffnet: Besorgung erledigt
D.TOWN_RADIUS = 200    -- yd: so weit von der letzten Ausruh-Stelle gilt man noch als im Ort
D.EVERY = 2            -- s: im Ort so oft neu prüfen

-- NPC-Kennungen (QuestieDB, Classic)
D.FLAGS = { VENDOR = 4, TRAINER = 16, INNKEEPER = 128, REPAIR = 16384 }

local ORDER = { "repair", "bags", "food", "ammo", "trainer" }
local NPC_FOR = { repair = "repair", bags = "vendor", food = "inn", ammo = "ammo", trainer = "trainer" }

local function L(k) return ns.L[k] end

function D.Money(copper)
  copper = math.floor(copper or 0)
  if GetCoinTextureString then return GetCoinTextureString(copper) end
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = g .. "g" end
  if s > 0 then parts[#parts + 1] = s .. "s" end
  if c > 0 and g == 0 then parts[#parts + 1] = c .. "c" end
  return #parts > 0 and table.concat(parts, " ") or "0c"
end

local function number(n)
  if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
  return tostring(n)
end

-- Neue Zauber gibt es in Classic auf jeder geraden Stufe: die höchste gerade Stufe seit dem letzten
-- Besuch beim Klassenlehrer, oder nil (nichts Neues, oder Besuch unbekannt)
function D.TrainerDue(level, trainedAt)
  if not (level and trainedAt) then return nil end
  local even = level - level % 2
  if even > trainedAt and even >= 2 then return even end
  return nil
end

local function npcSub(npc, unitFn)
  if not npc then return nil end
  local dist = npc.dist and ns.Geo and ns.Geo.FormatDistance and ns.Geo.FormatDistance(npc.dist, unitFn and unitFn())
  local name = npc.route and (npc.name .. " · " .. L("PATROL_WANDERS")) or npc.name
  return dist and (name .. " · " .. dist) or name
end

-- s: Momentaufnahme (siehe D:Snapshot) → { items = {kind, warn, text, sub, npc}, ok = Text|nil }
function D.Evaluate(s, unitFn)
  local near = s.near or {}
  local found = {}
  if s.durability and s.durability < D.REPAIR_BELOW then
    found.repair = { text = string.format(L("DEP_REPAIR"), math.floor(s.durability * 100 + 0.5)) }
  end
  if s.freeSlots and s.freeSlots <= D.BAGS_MIN then
    local text = s.freeSlots == 1 and L("DEP_BAGS_ONE") or string.format(L("DEP_BAGS"), s.freeSlots)
    local junk = (s.junkCount or 0) > 0 and string.format(L("DEP_JUNK"), s.junkCount, D.Money(s.junkValue)) or nil
    found.bags = { text = text, extra = junk }
  end
  if s.food and (s.level or 0) >= D.FOOD_FROM_LEVEL and s.food < D.FOOD_MIN then
    found.food = { text = string.format(L("DEP_FOOD"), s.food) }
  end
  if s.class == "HUNTER" and s.ammo and s.ammo < D.AMMO_MIN then
    found.ammo = { text = string.format(L("DEP_AMMO"), s.ammo) }
  end
  local due = D.TrainerDue(s.level, s.trainedAt)
  if due then
    found.trainer = { text = string.format(L("DEP_TRAINER"), due), away = not near.trainer }
  end

  local items = {}
  for _, kind in ipairs(ORDER) do
    local f = found[kind]
    if f then
      local npc = near[NPC_FOR[kind]] or (kind == "food" and near.vendor) or nil
      local sub = f.extra
      if f.away then sub = L("DEP_TRAINER_AWAY")
      elseif npc then sub = sub and (sub .. " · " .. npcSub(npc, unitFn)) or npcSub(npc, unitFn) end
      items[#items + 1] = { kind = kind, warn = not f.away, text = f.text, sub = sub, extra = f.extra,
        npc = (not f.away) and npc or nil }
    end
  end

  local ok = {}
  if s.hub and s.hearth and s.hearth == s.hub then ok[#ok + 1] = string.format(L("DEP_OK_HEARTH"), D.Place(s.hearth, "dat")) end
  if s.class == "HUNTER" and s.ammo and s.ammo >= D.AMMO_MIN then
    ok[#ok + 1] = string.format(L("DEP_OK_AMMO"), number(s.ammo))
  end
  return { items = items, ok = #ok > 0 and table.concat(ok, " · ") or nil }
end

function D.WarnCount(items)
  local n = 0
  for _, it in ipairs(items or {}) do if it.warn then n = n + 1 end end
  return n
end

-- o = { enabled, resting, targetDist (yd, math.huge: anderer Kontinent, nil: kein Ziel), warnCount, dismissed,
--       held (Karte steht schon) }
-- Nutzerwunsch: einmal gezeigt, verschwindet die Karte nicht von selbst (Ort verlassen, Ziel nah) – nur wenn
-- alles erledigt ist, mit „Passt so“ oder über den Schalter
function D.Visible(o)
  if not (o.enabled and (o.warnCount or 0) > 0 and not o.dismissed) then return false end
  if o.held then return true end
  return (o.resting and o.targetDist and o.targetDist > D.FAR) and true or false
end

-- Aufbau der Karte ohne Entfernungen: ändert sich nur eine Entfernung, werden die Texte ersetzt statt das
-- Fenster neu aufzubauen (Spieltest: es „zitterte“ alle zwei Sekunden)
function D.Signature(st)
  if not (st and st.visible) then return "-" end
  local parts = { st.hub or "", st.away and "away" or "", st.ok or "", st.reason and "r" or "" }
  for _, it in ipairs(st.items or {}) do
    parts[#parts + 1] = it.kind .. (it.warn and "!" or "") .. (it.text or "") .. (it.extra or "")
      .. (it.npc and ("@" .. (it.npc.name or "")) or (it.sub or ""))
  end
  return table.concat(parts, "|")
end

-- die Texte mit Entfernungen (Grund, NPC-Zeilen)
function D.Live(st)
  if not (st and st.visible) then return "-" end
  local parts = { st.reason or "" }
  for _, it in ipairs(st.items or {}) do parts[#parts + 1] = it.sub or "" end
  return table.concat(parts, "|")
end

-- Besorgung („Hin“) zu Ende? Nur beim NPC selbst: angekommen, oder dessen Fenster geöffnet (interacted).
-- Spieltest: vorher endete sie nach 3 Minuten, beim Verlassen des Orts und bei jedem Gespräch.
-- npcId: Nummer des NPCs, dessen Fenster offen ist (wenn bekannt) – dann zählt nur er.
-- Herumläufer: ein Wegpunkt ist nicht der NPC, nur sein Fenster beendet die Besorgung.
function D.ErrandEnds(e, player, interacted, npcId)
  if interacted and npcId and e and e.id then return npcId == e.id end
  if e and e.route then return false end
  local p = e and e.point
  if not (p and player and player.wx and p.instance == player.instance) then return false end
  local d = ns.Geo.Distance(player.wx, player.wy, p.wx, p.wy)
  if d <= D.ERRAND_REACHED then return true end
  return (interacted and d <= D.ERRAND_TALK) and true or false
end

-- Ortsname mitten im Satz: das Spiel liefert ihn mit Artikel („Die Nijelspitze“, „The Crossroads“).
-- case "acc" („Bevor du die Nijelspitze verlässt“) oder "dat" („Noch 1 Sache in der Nijelspitze“);
-- die Artikel stehen je Sprache in ARTICLE_ACC/ARTICLE_DAT als „Die=die,Der=den“.
function D.Place(name, case)
  if type(name) ~= "string" then return name end
  local art, rest = name:match("^(%S+)%s+(.+)$")
  if not art then return name end
  local list = L(case == "dat" and "ARTICLE_DAT" or "ARTICLE_ACC")
  for from, to in tostring(list):gmatch("([^=,]+)=([^,]+)") do
    if from == art then return to .. " " .. rest end
  end
  return name
end

-- Pfeil-Hinweis: „Noch 3 Dinge in Nijel's Point · Reparieren, Taschen, Essen“
function D.Summary(items, hub)
  local n, words = 0, {}
  for _, it in ipairs(items or {}) do
    if it.warn then
      n = n + 1
      words[#words + 1] = L("DEP_SHORT_" .. it.kind)
    end
  end
  if n == 0 then return nil end
  local place = D.Place(hub, "dat") or ""
  local head = n == 1 and string.format(L("DEP_PILL_ONE"), place) or string.format(L("DEP_PILL"), n, place)
  return head .. " · " .. table.concat(words, ", ")
end

-- Nächster passender NPC im Ort je Zweck. npcs: { name, flags, faction ("A"/"H"/"AH"/nil), sub (englisch), wx, wy }
local function friendly(npc, faction)
  local f = npc.faction
  if not f or f == "" then return true end
  return f:find(faction == "Horde" and "H" or "A", 1, true) ~= nil
end

local AMMO_SUBS = { "Bowyer", "Gunsmith", "Arrow", "Bullet", "Ammunition", "General Goods", "Trade Supplies" }
local function sellsAmmo(npc)
  for _, w in ipairs(AMMO_SUBS) do if npc.sub and npc.sub:find(w, 1, true) then return true end end
  return false
end

-- center: Mitte des Orts (Umkreis HUB_RADIUS); from: von dort wird die Entfernung gemessen (Spieler
-- unterwegs), sonst von center
function D.NearNpcs(npcs, center, faction, classToken, from)
  local out = {}
  local player = center
  if not (player and player.wx) then return out end
  if from and not from.wx then from = nil end
  local trainerSub = classToken and (classToken:sub(1, 1) .. classToken:sub(2):lower() .. " Trainer")
  local F = D.FLAGS
  local function offer(kind, npc, d)
    if not out[kind] or d < out[kind].dist then
      out[kind] = { name = npc.name, dist = d, wx = npc.wx, wy = npc.wy, instance = npc.instance, id = npc.id,
                    route = npc.route }
    end
  end
  local P = ns.Patrol
  for _, npc in ipairs(npcs or {}) do
    if npc.wx and friendly(npc, faction) then
      -- Herumläufer: gehört zum Ort, wenn sein Weg hindurchführt; Entfernung bis zum Weg
      local route = npc.route and P and npc.route or nil
      local d = route and P.Dist(route, player) or ns.Geo.Distance(player.wx, player.wy, npc.wx, npc.wy)
      if d <= D.HUB_RADIUS then
        if from then
          d = route and P.Dist(route, from) or ns.Geo.Distance(from.wx, from.wy, npc.wx, npc.wy)
        end
        local fl = npc.flags or 0
        local function has(b) return math.floor(fl / b) % 2 == 1 end
        if has(F.REPAIR) then offer("repair", npc, d) end
        if has(F.VENDOR) then offer("vendor", npc, d) end
        if has(F.INNKEEPER) then offer("inn", npc, d) end
        if has(F.VENDOR) and sellsAmmo(npc) then offer("ammo", npc, d) end
        if has(F.TRAINER) and trainerSub and npc.sub == trainerSub then offer("trainer", npc, d) end
      end
    end
  end
  return out
end

-- Spiel ----------------------------------------------------------------------------------------

local function readable(v)
  if v ~= nil and issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function durability()
  if not GetInventoryItemDurability then return nil end
  local cur, max = 0, 0
  for slot = 1, 19 do
    local c, m = GetInventoryItemDurability(slot)
    if c and m and m > 0 then cur, max = cur + c, max + m end
  end
  return max > 0 and cur / max or nil
end

local function containerApi()
  local C = C_Container
  return {
    slots = (C and C.GetContainerNumSlots) or GetContainerNumSlots,
    free = (C and C.GetContainerNumFreeSlots) or GetContainerNumFreeSlots,
    info = C and C.GetContainerItemInfo,
  }
end

-- freie Plätze (nur normale Taschen), graue Sachen (Anzahl, Verkaufswert), Essen und Trinken (Stück)
function D.ScanBags()
  local api = containerApi()
  local free, junk, value, food, incomplete = 0, 0, 0, 0, false
  if not (api.slots and api.free) then return nil end
  local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  for bag = 0, 4 do
    local f, bagType = api.free(bag)
    if f and (bagType == nil or bagType == 0) then free = free + f end
    for slot = 1, api.slots(bag) or 0 do
      local it = api.info and api.info(bag, slot)
      if it and it.itemID then
        local count = it.stackCount or 1
        if it.quality == 0 and not it.hasNoValue then
          junk = junk + 1
          local price = getInfo and select(11, getInfo(it.itemID))
          if price == nil then incomplete = true end -- Gegenstand noch nicht im Cache des Spiels
          value = value + (tonumber(price) or 0) * count
        end
        local classID, subclassID = nil, nil
        if instant then classID, subclassID = select(6, instant(it.itemID)) end
        if classID == 0 and subclassID == 5 then food = food + count end
      end
    end
  end
  return { free = free, junk = junk, value = value, food = food, incomplete = incomplete }
end

-- Taschen nur nach einer Änderung neu lesen (BAG_UPDATE_DELAYED); im Ort lief der Scan sonst alle 2 s.
-- Fehlt noch ein Verkaufspreis, nicht merken: beim nächsten Mal steht er bereit
local bags
function D.BagsChanged() bags = nil end
function D.Bags()
  if bags then return bags end
  local scan = D.ScanBags()
  if scan and not scan.incomplete then bags = scan end
  return scan
end

local function ammo()
  if not GetInventoryItemCount then return nil end
  local ok, n = pcall(GetInventoryItemCount, "player", 0)
  return ok and tonumber(n) or nil
end

local function hubName()
  local sub = GetSubZoneText and GetSubZoneText()
  if sub and sub ~= "" then return sub end
  return GetZoneText and GetZoneText() or nil
end

local HBD
local function hbd()
  HBD = HBD or (LibStub and LibStub("HereBeDragons-2.0", true))
  return HBD
end

-- NPCs mit Diensten auf der aktuellen Karte, einmal je Karte in Weltkoordinaten umgerechnet
local npcCache = {}
local function mapNpcs(uiMapID)
  if not (uiMapID and ns.QuestieData and ns.QuestieData.ServiceNpcs) then return {} end
  local cached = npcCache[uiMapID]
  if cached then return cached end
  local list = ns.QuestieData:ServiceNpcs(uiMapID)
  if not list then return {} end -- Verzeichnis wird noch gebaut
  local h = hbd()
  local out = {}
  for _, n in ipairs(list) do
    local p = h and ns.Geo.ZonePoint(h, uiMapID, n.x, n.y)
    if p then
      local route = n.wanders and ns.QuestieData.NpcRoute and ns.QuestieData:NpcRoute(n.id) or nil
      out[#out + 1] = { id = n.id, name = n.name, flags = n.flags, faction = n.faction, sub = n.sub,
                        wx = p.wx, wy = p.wy, instance = p.instance, route = route }
    end
  end
  npcCache[uiMapID] = out
  return out
end

-- held: Karte steht schon für diesen Ort ({ hub, point, map }) – NPCs und Name von dort, auch unterwegs
function D:Snapshot(player, held)
  local bags = D.Bags() or {}
  local _, class = UnitClass and UnitClass("player")
  local cdb = ns.cdb or {}
  cdb.departure = cdb.departure or {}
  local level = UnitLevel and UnitLevel("player") or nil
  -- Besuch beim Klassenlehrer unbekannt (frisch installiert): ab jetzt zählen
  if level and not cdb.departure.trainedAt then cdb.departure.trainedAt = level end
  local uiMap = held and held.map or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local near
  if held and held.point then
    near = (player and player.instance == held.point.instance)
      and D.NearNpcs(mapNpcs(uiMap), held.point, faction, class, player) or {}
  else
    near = D.NearNpcs(mapNpcs(uiMap), player, faction, class)
  end
  return {
    durability = durability(), freeSlots = bags.free, junkCount = bags.junk, junkValue = bags.value,
    food = bags.food, level = level, class = class, ammo = class == "HUNTER" and ammo() or nil,
    trainedAt = cdb.departure.trainedAt, hub = held and held.hub or hubName(),
    hearth = GetBindLocation and GetBindLocation() or nil, near = near, map = uiMap,
  }
end

local function targetDist(player)
  local t = ns.Adapter and ns.Adapter.GetArrowTarget and ns.Adapter:GetArrowTarget()
  if not (player and player.wx and t and t.wx) then return nil end
  if t.instance ~= player.instance then return math.huge end
  return ns.Geo.Distance(player.wx, player.wy, t.wx, t.wy)
end

local function enabled()
  return not (ns.db and ns.db.window and ns.db.window.departure == false)
end

-- Zustand für Fenster und Pfeil: { visible, items, ok, hub, reason, summary }
D.state = { visible = false }

-- Im Ort? Der Ausruhbereich ist in Classic oft nur das Gasthaus (Spieltest Nijelspitze: ein paar Schritte
-- vor die Tür, Karte weg). Wer ausgeruht war, bleibt im Ort, solange er in derselben Unterzone oder nah an
-- der letzten Ausruh-Stelle ist; einmal verlassen, zählt erst wieder das Ausruhen.
function D:TrackTown(resting, sub, player)
  if sub == "" then sub = nil end
  if resting then
    self.town = { sub = sub, point = player }
    return true
  end
  local t = self.town
  if not t then return false end
  local p = t.point
  local near = player and p and p.instance == player.instance
    and ns.Geo.Distance(player.wx, player.wy, p.wx, p.wy) <= D.TOWN_RADIUS
  local sameSub = sub ~= nil and sub == t.sub and (not (player and p) or p.instance == player.instance)
  if near or sameSub then return true end
  self.town = nil
  return false
end

function D:Update()
  local player = ns.Geo.PlayerPoint(hbd())
  local sub = GetSubZoneText and GetSubZoneText() or nil
  local resting = self:TrackTown(readable(IsResting and IsResting()) and true or false, sub, player)
  if not resting then self.dismissed = nil end
  local st = { visible = false }
  local held = self.held
  if enabled() and player then
    -- in einem anderen Ort ausgeruht: dessen Karte gilt
    if held and readable(IsResting and IsResting()) and hubName() ~= held.hub then held = nil end
    local dist = targetDist(player)
    if held or (resting and dist and dist > D.FAR) then
      local away = not resting
      local s = self:Snapshot(player, held)
      local r = D.Evaluate(s, ns.Geo.Unit)
      local warn = D.WarnCount(r.items)
      st.visible = D.Visible({ enabled = true, resting = resting, targetDist = dist, warnCount = warn,
        held = held ~= nil, dismissed = self.dismissed ~= nil and self.dismissed == s.hub })
      if st.visible then
        self.held = held or { hub = s.hub, point = (self.town and self.town.point) or player, map = s.map }
        st.items, st.ok, st.hub, st.away = r.items, r.ok, s.hub, away
        if not away and dist then
          st.reason = dist == math.huge and L("DEP_REASON_FAR")
            or string.format(L("DEP_REASON"), ns.Geo.FormatDistance(dist, ns.Geo.Unit()))
        end
        st.summary = D.Summary(r.items, s.hub)
      end
    end
  end
  if not st.visible then self.held = nil end
  -- Besorgung: endet beim NPC oder wenn sich die Sache anders erledigt hat
  local e = self.errand
  if e then
    local open = false
    for _, it in ipairs(st.items or {}) do if it.warn and it.kind == e.kind then open = true end end
    if not open or D.ErrandEnds(e, player) then self:EndErrand() else self:FollowRoute(player) end
  end
  self.state = st
  local sig = D.Signature(st) .. (self.errand and ("@" .. self.errand.kind) or "")
  local live = D.Live(st)
  local GW = ns.GuideWindow
  if sig ~= self.sig then
    self.sig, self.live = sig, live
    if GW and GW.frame then GW:Refresh() end
  elseif live ~= self.live then
    self.live = live
    if GW and GW.frame and GW.UpdateDepartureLive then GW:UpdateDepartureLive(st) end
  end
end

-- „Hin“: der Pfeil führt zum NPC der Zeile, bis man dort ist (oder mit ihm spricht)
function D:Go(item)
  if item and self.errand and self.errand.kind == item.kind then -- nochmal geklickt: zurück zum Guide
    self:EndErrand()
    self:Update()
    return
  end
  local npc = item and item.npc
  if not (npc and npc.wx) then return end
  self.errand = { kind = item.kind, name = npc.name, id = npc.id,
    point = { wx = npc.wx, wy = npc.wy, instance = npc.instance, radius = D.ERRAND_REACHED } }
  -- Herumläufer: zum nächsten Punkt seines Wegs, dann den Weg entlang (FollowRoute)
  local route = npc.route
  if route and ns.Patrol then
    local idx = ns.Patrol.Nearest(route, ns.Geo.PlayerPoint(hbd())) or 1
    local p = route.points[idx]
    self.errand.route, self.errand.idx, self.errand.dir = route, idx, 1
    self.errand.point = { wx = p.wx, wy = p.wy, instance = route.instance, radius = ns.Patrol.STEP }
  end
  if ns.Navigator then ns.Navigator:Invalidate() end
  self.sig = nil
  self:Update()
end

-- Besorgung beendet (angekommen, Händler offen, erledigt, „Passt so“, nochmal geklickt): Pfeil wieder zum Guide
function D:EndErrand()
  if not self.errand then return end
  self.errand = nil
  self.sig = nil
  if ns.Navigator then ns.Navigator:Invalidate() end
end

function D:GetNavTarget()
  return self.errand and self.errand.point or nil
end

-- Herumläufer: am Wegpunkt angekommen → der nächste (er ist irgendwo auf dem Weg)
function D:FollowRoute(player)
  local e = self.errand
  if not (e and e.route and player and player.wx and e.point.instance == player.instance) then return end
  if ns.Geo.Distance(player.wx, player.wy, e.point.wx, e.point.wy) > ns.Patrol.STEP then return end
  e.idx, e.dir = ns.Patrol.Next(e.route, e.idx, e.dir)
  local p = e.route.points[e.idx]
  e.point = { wx = p.wx, wy = p.wy, instance = e.route.instance, radius = ns.Patrol.STEP }
  if ns.Navigator then ns.Navigator:Invalidate() end
end

-- Ziel-Zeile am Pfeil während einer Besorgung: „Reparieren: Christi Galvanis“ (+ „läuft herum“/„in Sichtweite“)
function D:ErrandGoal()
  local e = self.errand
  if not e then return nil end
  local text = string.format(L("DEP_ERRAND"), L("DEP_SHORT_" .. e.kind), e.name or "")
  if e.route and ns.Patrol then
    text = text .. " · " .. ns.Patrol.Hint(true, ns.Patrol.Sighted(e.id, UnitGUID))
  end
  return text
end

function D:Dismiss()
  self.dismissed = self.state and self.state.hub or hubName()
  self:EndErrand()
  self:Update()
end

function D:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  if ns.QuestieData and ns.QuestieData.StartServiceIndex then ns.QuestieData:StartServiceIndex() end
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_UPDATE_RESTING", "BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY",
    "PLAYER_LEVEL_UP", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "TRAINER_SHOW", "MERCHANT_SHOW", "GOSSIP_SHOW",
    "UNIT_INVENTORY_CHANGED" }) do
    f:RegisterEvent(ev)
  end
  f:SetScript("OnEvent", function(_, event, unit)
    -- nur die eigene Ausrüstung (Gruppenmitglieder lösen das Ereignis auch aus)
    if event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then return end
    if event == "BAG_UPDATE_DELAYED" then D.BagsChanged() end
    if event == "TRAINER_SHOW" then
      -- beim Klassenlehrer (nicht Berufe): ab dieser Stufe nichts Neues mehr offen
      local trade = IsTradeskillTrainer and IsTradeskillTrainer()
      if not trade and ns.cdb and UnitLevel then
        ns.cdb.departure = ns.cdb.departure or {}
        ns.cdb.departure.trainedAt = UnitLevel("player")
      end
    end
    if (event == "MERCHANT_SHOW" or event == "TRAINER_SHOW" or event == "GOSSIP_SHOW") and self.errand
      and D.ErrandEnds(self.errand, ns.Geo.PlayerPoint(hbd()), true,
        ns.Patrol and UnitGUID and ns.Patrol.IdFromGUID(UnitGUID("npc"))) then
      self:EndErrand()
    end
    local ok, err = pcall(self.Update, self)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end)
  local elapsed = 0
  f:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < D.EVERY then return end
    elapsed = 0
    local resting = readable(IsResting and IsResting())
    if resting or self.town or self.state.visible or self.errand then
      local ok, err = pcall(self.Update, self)
      if not ok and ns.ReportError then ns.ReportError(err) end
    end
  end)
end
