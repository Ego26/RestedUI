local ADDON, ns = ...

-- Reines Ansichtsmodell des Guide-Fensters (ohne WoW-API).
local VM = {}
ns.ViewModel = VM

VM.H = {
  header = 44, tabs = 26, progress = 27, task = 30,
  nextRow = 24, footer = 44, noguideBody = 96, previewBar = 56, flightBar = 30,
  maxHeight = 620,
}
VM.MAX_NEXT = 3
VM.MIN_W, VM.MAX_W, VM.MIN_H, VM.DEFAULT_W = 280, 600, 220, 330

-- TOPLEFT-Versatz zu UIParent in Fenster-Einheiten. scaleRatio = Fenster-Effektivskalierung
-- / UIParent-Effektivskalierung (sonst springt das Fenster bei Skalierung ≠ 100 %).
function VM.TopLeftOffset(left, top, uiParentHeight, scaleRatio)
  return left, top - uiParentHeight / scaleRatio
end

-- „Ruhestein in 6:12 bereit – Schritt 18 nutzt ihn“, nil ohne laufende Abklingzeit
function VM.HearthHint(cooldownLeft, stepIndex)
  if not (cooldownLeft and cooldownLeft > 0 and stepIndex) then return nil end
  local sec = math.ceil(cooldownLeft)
  local time = string.format("%d:%02d", math.floor(sec / 60), sec % 60)
  return string.format(ns.L.HEARTH_HINT, time, stepIndex)
end

-- Name einer Kreatur, wie das Spiel ihn zeigt (Forever weicht von Questie/RestedXP ab), sonst wie übergeben
function VM.GameName(id, name)
  local CC = ns.CreatureCache
  return (CC and id and CC.NameOr(id, name)) or name
end

-- Questgeber: nur NPCs (Gegenstände und Objekte haben keine Kreatur-Nummer)
local function starterName(s)
  if not s then return nil end
  return s.kind == "npc" and VM.GameName(s.id, s.name) or s.name
end

-- „Clugfist in Flusslande“ (als Satz: bricht im schmalen Fenster sauber um, Spieltest 08.12.);
-- ohne Zone nur der Name, ohne Namen nil
local function placeText(s, zone)
  local name = starterName(s)
  if not name then return nil end
  return zone and string.format(ns.L.PRESTEP_WAIT_PLACE, name, zone) or name
end

-- Wartekarte: die Quest gibt es erst nach Abgabe der Vorquests im Log (TouchyCat, Riverglades II).
-- Aufgebaut wie ein kleiner Schritt: Kopf „Noch nicht verfügbar“, Questname, je Abgabe-NPC eine Gruppe
-- (Zwischenzeile mit Ort, je Quest eine Zeile mit Symbol und Status rechts), zuletzt die Annahme.
-- items: { name, badge (Aufgaben-Art), badgeTone (gedämpft = noch offen), status, statusTone }
local function waitView(p, zoneText, zoneOf)
  local L = ns.L
  local name = p.missingName or (p.quest and p.quest.name) or "?"
  local out = { wait = true, kicker = L.PRESTEP_WAIT, title = name, groups = {}, worth = false }
  local byPlace = {}
  for _, w in ipairs(p.waitFor or {}) do
    local f = w.finisher
    local place = placeText(f, f and f.uiMap and zoneOf and zoneOf(f.uiMap))
    local key = place or ""
    local g = byPlace[key]
    if not g then
      g = { head = place and string.format(L.PRESTEP_WAIT_TURNIN_AT, place) or L.PRESTEP_WAIT_TURNIN, items = {} }
      byPlace[key] = g
      out.groups[#out.groups + 1] = g
    end
    if w.ready then
      g.items[#g.items + 1] = { name = w.name or "?", badge = "done", status = L.PRESTEP_WAIT_READY,
                                statusTone = "turnin" }
    else
      g.items[#g.items + 1] = { name = w.name or "?", badge = "turnin", badgeTone = "muted",
                                status = L.PRESTEP_WAIT_OPEN, statusTone = "muted" }
    end
  end
  local place = placeText(p.starter, zoneText)
  out.groups[#out.groups + 1] = {
    head = place and string.format(L.PRESTEP_WAIT_ACCEPT_AT, place) or L.PRESTEP_WAIT_ACCEPT,
    items = { { name = name, badge = "accept" } },
  }
  return out
end

-- Knöpfe der Vorschritt-Karte: Hinführen (sichtbar?, Text, Hauptknopf?) und der zweite Knopf
function VM.PrestepButtons(p)
  local guideLabel = p.guided and "PRESTEP_UNGUIDE" or "PRESTEP_GUIDE"
  if p.kind == "wait" then
    -- Hinführen nur zum Abnehmer einer fertigen Vorquest; sonst ist „Später annehmen“ die Empfehlung
    -- „Später annehmen“ ist die Ausweich-Aktion: leise Textaktion statt Knopf
    local guide = p.goal ~= nil
    return { guide = guide, guideLabel = guideLabel, guidePrimary = guide and not p.guided,
             second = "PRESTEP_LATER", secondPrimary = false, secondLink = true }
  end
  -- optionale Hinweis-Quest: Überspringen ist die Empfehlung
  return { guide = p.location ~= nil, guideLabel = guideLabel, guidePrimary = not (p.guided or p.breadcrumb),
           second = "PRESTEP_SKIP", secondPrimary = (p.breadcrumb and not p.guided) and true or false,
           secondLink = false }
end

-- Texte der Vorschritt-Karte. zoneText = Zonenname des Questgebers oder nil; zoneOf(uiMap) für die
-- Abnehmer der Wartekarte.
function VM.PrestepLines(p, zoneText, zoneOf)
  if p.kind == "wait" then return waitView(p, zoneText, zoneOf) end
  local L = ns.L
  local name = p.missingName or (p.quest and p.quest.name) or "?"
  local out = { title = string.format(p.breadcrumb and L.PRESTEP_BREADCRUMB or L.PRESTEP_MISSING, name),
                lines = {}, worth = (p.worth and not p.breadcrumb) and true or false }
  local starterName = starterName(p.starter) or "?"
  if p.location then
    if p.starter and p.starter.name then
      out.where = string.format(L.PRESTEP_ACCEPT_AT, starterName, zoneText or "?")
    else
      out.where = string.format(L.PRESTEP_ACCEPT_IN, zoneText or "?") -- Questgeber aus Guide ohne Namen
    end
  else
    out.where = string.format(L.PRESTEP_NO_LOCATION, starterName)
  end
  out.lines[#out.lines + 1] = out.where
  local names = p.chainNames or {}
  if #names > 1 then
    local before = {}
    for i = 1, #names - 1 do before[i] = names[i] end
    -- gleichnamige Kettenteile zusammenfassen („Der vermisste Diplomat (6 Teile)“)
    local parts = {}
    for _, name in ipairs(before) do
      local last = parts[#parts]
      if last and last.name == name then last.n = last.n + 1 else parts[#parts + 1] = { name = name, n = 1 } end
    end
    local shown = {}
    for i, pt in ipairs(parts) do shown[i] = pt.n > 1 and string.format(L.PRESTEP_PARTS, pt.name, pt.n) or pt.name end
    out.chain = string.format(L.PRESTEP_CHAIN, table.concat(shown, ", "))
    out.lines[#out.lines + 1] = out.chain
  end
  -- Bewertung mit Farbton: lohnt = grün, lieber überspringen = orange, nur Zeit/anderer Kontinent = gedämpft
  if p.breadcrumb then
    -- optionale Hinweis-Quest: keine XP-Rechnung, keine Folgequests – sie blockiert nichts
    out.verdict, out.verdictTone = string.format(L.PRESTEP_BREADCRUMB_NOTE, p.breadcrumbName or name), "muted"
    out.lines[#out.lines + 1] = out.verdict
    return out
  elseif p.otherContinent then
    out.verdict, out.verdictTone = L.NAV_OTHER_CONTINENT, "muted"
  elseif p.minutes then
    local min = math.ceil(p.minutes)
    if p.timeOnly then
      out.verdict, out.verdictTone = string.format(L.PRESTEP_TIME_ONLY, min), "muted"
    elseif p.worth then
      out.verdict, out.verdictTone = string.format(L.PRESTEP_WORTH, p.xp or 0, min), "turnin"
    else
      out.verdict, out.verdictTone = string.format(L.PRESTEP_NOT_WORTH, min, p.xp or 0), "warn"
    end
  end
  if out.verdict then out.lines[#out.lines + 1] = out.verdict end
  -- ohne Questie: dezent sagen, was Questie genauer machen würde
  if p.noQuestie and p.timeOnly then out.basis = L.PRESTEP_QUESTIE_HINT end
  -- Grundlage: woraus die Zeit besteht und wie sie gegen das eigene Tempo steht
  if not p.timeOnly and not p.otherContinent and p.minutes and p.minutes > 0 and p.rate and p.rate > 0 and p.xp then
    local perMin = math.floor(p.xp / p.minutes + 0.5)
    local rate = math.floor(p.rate + 0.5)
    if p.questCount == 1 then
      out.basis = string.format(L.PRESTEP_BASIS_ONE, math.ceil(p.travelMin or 0), math.ceil(p.questMin or 0), perMin, rate)
    elseif (p.questCount or 0) > 1 then
      out.basis = string.format(L.PRESTEP_BASIS, math.ceil(p.travelMin or 0), p.questCount,
        math.ceil(p.questMin or 0), perMin, rate)
    else
      out.basis = string.format(L.PRESTEP_BASIS_TRAVEL, math.ceil(p.travelMin or p.minutes), perMin, rate)
    end
  end
  local here, later = p.followCount or 0, p.followLater or 0
  if here > 0 then
    out.follow = string.format(L.PRESTEP_FOLLOW, here)
    if later > 0 then out.follow = out.follow .. " " .. string.format(L.PRESTEP_FOLLOW_LATER, later) end
  elseif later > 0 then
    out.follow = string.format(L.PRESTEP_FOLLOW_NEXT, later)
  end
  if out.follow then out.lines[#out.lines + 1] = out.follow end
  return out
end

-- Kartenvorschau: Kachelraster einer Kartenebene (C_Map.GetMapArtLayers()[1])
function VM.MapTiles(layer)
  if type(layer) ~= "table" then return nil end
  local lw, lh = tonumber(layer.layerWidth) or 1002, tonumber(layer.layerHeight) or 668
  local tw, th = tonumber(layer.tileWidth) or 256, tonumber(layer.tileHeight) or 256
  return { cols = math.max(1, math.ceil(lw / tw)), rows = math.max(1, math.ceil(lh / th)),
           tileW = tw, tileH = th, layerW = lw, layerH = lh }
end

-- Routenkarte: erste Karte in der Kette des Spielers (Zone → Kontinent → Welt),
-- die auch in der Kette des Ziels vorkommt
function VM.CommonMap(chainA, chainB)
  if not (chainA and chainB) then return nil end
  local inB = {}
  for _, id in ipairs(chainB) do inB[id] = true end
  for _, id in ipairs(chainA) do
    if inB[id] then return id end
  end
  return nil
end
-- Ausschnitt, in den alle Punkte (0–1) mit Rand pad (oben padTop, z. B. für eine Kopfzeile)
-- passen: nie näher als maxZoomFrac der Kartenbreite, nie kleiner als die Ansicht, nie über den
-- Rand. Passt nicht alles hinein, steht das Ziel (erster Punkt) in der Mitte.
-- Rückgabe: scale, x, y (SetPoint-Versatz, y oben positiv), fits
function VM.FitViewport(layerW, layerH, viewW, viewH, pts, pad, maxZoomFrac, padTop)
  if not (pts and pts[1]) then return nil end
  padTop = padTop or pad
  local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
  for _, p in ipairs(pts) do
    minX, maxX = math.min(minX, p.x), math.max(maxX, p.x)
    minY, maxY = math.min(minY, p.y), math.max(maxY, p.y)
  end
  local availW, availH = viewW - 2 * pad, viewH - padTop - pad
  local bw, bh = (maxX - minX) * layerW, (maxY - minY) * layerH
  local fit = math.huge
  if bw > 0 then fit = math.min(fit, availW / bw) end
  if bh > 0 then fit = math.min(fit, availH / bh) end
  local maxScale = viewW / (layerW * (maxZoomFrac or 0.35))
  local minScale = math.max(viewW / layerW, viewH / layerH)
  local scale = math.max(minScale, math.min(maxScale, fit))
  local mapW, mapH = layerW * scale, layerH * scale
  local fits = bw * scale <= availW + 1e-6 and bh * scale <= availH + 1e-6
  local cx, cy = (minX + maxX) / 2, (minY + maxY) / 2
  if not fits then cx, cy = pts[1].x, pts[1].y end
  local offX = math.max(viewW - mapW, math.min(0, viewW / 2 - cx * mapW))
  local offY = math.max(viewH - mapH, math.min(0, (padTop + viewH - pad) / 2 - cy * mapH))
  return scale, offX, -offY, fits
end

-- Ort für Karte und Zone in der Schrittkarte: beim aktuellen Schritt der Ort, zu dem der Pfeil gerade führt
-- (Spieltest Flusslande 110: erster Ort des Schritts lag bei Rog'mar, Riftan stand im Westen); in der Vorschau
-- oder wenn der Pfeil zu einem anderen Schritt gehört der Ort des Schritts. target wie Adapter:GetArrowTarget.
function VM.CardLocation(loc, index, target, isPreview)
  if isPreview or not (target and index and target.stepIndex == index and target.zone and target.x and target.y) then
    return loc
  end
  return { mapID = target.zone, x = target.x * 100, y = target.y * 100 }
end

-- NPC-Porträt: SetCreature nur bei anderem NPC oder solange das Modell leer ist (kein FileID).
-- Abfrage-Fehler oder fehlende API zählen als geladen – lieber kein Nachladen als Blinken.
function VM.ModelNeedsLoad(prevId, id, okFile, fileId, hasApi)
  if prevId ~= id then return true end
  if not hasApi or okFile == false then return false end
  return not fileId or fileId == 0
end

-- Erkundungsgrafik (C_MapExplorationInfo.GetExploredMapTextures) in Kacheln wie die Weltkarte:
-- Raster tileW×tileH; Randkacheln liegen in Dateien mit Zweierpotenz-Größe → Koordinaten kürzen
local function pow2(n)
  local p = 1
  while p < n do p = p * 2 end
  return p
end

function VM.OverlayTiles(info, tileW, tileH)
  local out = {}
  if type(info) ~= "table" or info.isShownByMouseOver then return out end
  local w, h = info.textureWidth or 0, info.textureHeight or 0
  local wide, tall = math.ceil(w / tileW), math.ceil(h / tileH)
  local ids = info.fileDataIDs or {}
  for j = 1, tall do
    local ph = (j < tall) and tileH or (h - tileH * (tall - 1))
    local fh = (j < tall) and tileH or pow2(ph)
    for k = 1, wide do
      local pw = (k < wide) and tileW or (w - tileW * (wide - 1))
      local fw = (k < wide) and tileW or pow2(pw)
      local id = ids[(j - 1) * wide + k]
      if id then
        out[#out + 1] = { file = id, x = (info.offsetX or 0) + tileW * (k - 1), y = (info.offsetY or 0) + tileH * (j - 1),
                          w = pw, h = ph, right = pw / fw, bottom = ph / fh }
      end
    end
  end
  return out
end

-- Aufdeck-Tabelle (ns.RevealData, { Breite, Höhe, x, y, Datei-IDs … }) → Einträge im Format
-- von C_MapExplorationInfo.GetExploredMapTextures
function VM.RevealInfos(list)
  local out = {}
  for _, e in ipairs(list or {}) do
    local ids = {}
    for i = 5, #e do ids[#ids + 1] = e[i] end
    out[#out + 1] = { textureWidth = e[1], textureHeight = e[2], offsetX = e[3], offsetY = e[4], fileDataIDs = ids }
  end
  return out
end

-- Tooltip-Texte für Kartenpunkte (wie Zygor/RestedXP): Titel + Zeilen
local function shortPlace(node)
  local name = node and node.name or "?"
  return name:match("^([^,]+)") or name
end
local plainText = ns.Text.Plain
local TRANSPORT_TIP = { ship = "NAV_SHIP_TO", zeppelin = "NAV_ZEPPELIN_TO", tram = "NAV_TRAM_TO", portal = "NAV_PORTAL_TO" }
local HINT_KINDS = { fly = "NAV_FLY_TO", ship = "NAV_SHIP_TO", zeppelin = "NAV_ZEPPELIN_TO", tram = "NAV_TRAM_TO",
  portal = "NAV_PORTAL_TO", hearth = "NAV_HEARTH" }

-- Art des Weg-Hinweises (fürs Icon): Präfix der Vorlage vor "%s"
local function hintKind(hint)
  for kind, key in pairs(HINT_KINDS) do
    local prefix = ns.L[key] and ns.L[key]:match("^(.-)%%s")
    if prefix and prefix ~= "" and hint:sub(1, #prefix) == prefix then return kind end
  end
  return "goto"
end

-- Entfernung · Zeit genau wie der Pfeil (Geo)
local function distFooter(dist, eta, unit)
  if not dist then return nil end
  local Geo = ns.Geo
  local s = Geo.FormatDistance(dist, unit)
  local t = eta and Geo.FormatTime(eta)
  return t and (s .. " · " .. t) or s
end

-- Aufgaben als Tooltip-Zeilen { text, kind } an out anhängen (Text ohne Farbcodes; leere und noch ladende weg)
local function taskLines(tasks, out)
  for _, task in ipairs(tasks or {}) do
    local isTable = type(task) == "table"
    local s = plainText(isTable and task.text or task or "")
    if s ~= "" and not (isTable and task.loading) then out[#out + 1] = { text = s, kind = isTable and task.kind or "goto" } end
  end
  return out
end

-- Tooltip-Inhalt eines Kartenpunkts: Titel, Zeilen { text, kind }, Fußzeile (Entfernung · Zeit)
function VM.PinTip(kind, d)
  local L = ns.L
  d = d or {}
  local lines = {}
  if kind == "target" then
    -- Schritt-Inhalt wie bei Zygor: offene Aufgaben, dann Weg-Hinweis, unten Entfernung · Zeit
    taskLines(d.tasks, lines)
    -- Reiseplan Etappe für Etappe (aktuelle in Gold), dann der Hinweis des Pfeils
    for _, p in ipairs(d.plan or {}) do
      -- aktuelle Etappe: Symbol und Text in Gold (Fußabschnitte haben schon ein goldenes Symbol)
      lines[#lines + 1] = { text = p.text, kind = p.kind, color = p.current and "gold" or nil,
                            textColor = p.current and "gold" or nil }
    end
    if d.hint and d.hint ~= "" then lines[#lines + 1] = { text = d.hint, kind = hintKind(d.hint) } end
    local t = plainText(d.title or d.text or "")
    return (t ~= "" and t or L.MAP_TIP_TARGET), lines, distFooter(d.dist, d.eta, d.unit)
  elseif kind == "fly" then
    lines[1] = { text = string.format(L.NAV_FLY_TO, shortPlace(d.to)), kind = "fly" }
    return string.format(L.MAP_TIP_FLIGHTMASTER, shortPlace(d.from)), lines
  elseif TRANSPORT_TIP[kind] then
    lines[1] = { text = string.format(L[TRANSPORT_TIP[kind]], shortPlace(d.to)), kind = kind }
    -- über Kontinente: wohin es weitergeht (Klick öffnet die Karte dort)
    if d.next then lines[2] = { text = string.format(L.MAP_TIP_CONTINUE, d.next), kind = "goto" } end
    return string.format(L.MAP_TIP_DOCK, shortPlace(d.from)), lines
  elseif kind == "arrival" then
    return string.format(L.MAP_TIP_ARRIVAL, shortPlace(d.from)), lines
  elseif kind == "group" then
    -- zusammengelegter Kartenpunkt (wie RestedXP; Spieltest: Schritte getrennt zeigen): je Schritt eine Kopfzeile
    -- „Schritt 86 · Titel“, darunter seine Aufgaben. choice = Eintrag der Auswahlliste: die erste Aufgabe, die
    -- kein Gespräch ist (Spieltest: 86 und 89 hießen beide „Sprich mit Kravel Kohlebart“)
    local n = 0
    for _, st in ipairs(d.steps or {}) do
      n = n + 1
      local sd = st.data or {}
      local tasks = taskLines(sd.tasks, {})
      local title = plainText(sd.title or "")
      if title == "" then title = plainText(sd.text or "") end
      if title == "" then title = L.MAP_TIP_WAYPOINT end
      local pick = tasks[1]
      for _, t in ipairs(tasks) do if t.kind ~= "talk" then pick = t break end end
      local num = st.step and (st.step .. "  ") or ""
      lines[#lines + 1] = { header = true, text = st.step and string.format(L.MAP_TIP_STEP, st.step, title) or title,
                            choice = num .. (pick and pick.text or title) }
      for _, t in ipairs(tasks) do lines[#lines + 1] = t end
    end
    return string.format(L.MAP_TIP_GROUP, n), lines
  elseif kind == "waypoint" then
    -- Spieltest: nur „Wegpunkt“ war unverständlich → Schritt, seine offenen Aufgaben, Nummer
    taskLines(d.tasks, lines)
    local t = plainText(d.text or "")
    if t == "" then t = plainText(d.title or "") end
    local foot = (d.total and d.total > 1) and string.format(L.MAP_TIP_WAYPOINT_N, d.n or 1, d.total) or nil
    return (t ~= "" and t or L.MAP_TIP_WAYPOINT), lines, foot
  end
  -- Fundgebiet: welche Aufgaben hier zu erledigen sind
  for _, task in ipairs(d.tasks or {}) do
    local s = plainText(task.text or "")
    if s ~= "" then lines[#lines + 1] = { text = s, kind = task.kind or "kill", color = task.color } end
  end
  return L.MAP_TIP_AREA, lines
end

-- Reiseplan für den Ziel-Tooltip: je Abschnitt „Nr Text · Zeit“, ab zwei Abschnitten (sonst {}).
-- current = Abschnitt, auf den der Pfeil gerade führt.
function VM.RoutePlan(legs, current, speed)
  local L, out = ns.L, {}
  if not (legs and #legs > 1) then return out end
  local overhead = ns.Route and ns.Route.DEFAULTS.flyOverheadSec or 20
  for i, leg in ipairs(legs) do
    local text, sec
    if leg.kind == "walk" then
      text = (i == #legs) and L.PLAN_WALK_TARGET or string.format(L.PLAN_WALK, shortPlace(leg.to))
      if speed and speed > 0 and leg.from and leg.to and leg.from.wx and leg.to.wx then
        sec = ns.Geo.Distance(leg.from.wx, leg.from.wy, leg.to.wx, leg.to.wy) / speed
      end
    elseif leg.kind == "hearth" then
      text, sec = string.format(L.NAV_HEARTH, leg.name or "?"), leg.sec
    elseif leg.kind == "fly" then
      text, sec = string.format(L.NAV_FLY_TO, shortPlace(leg.to)), leg.sec and (leg.sec + overhead)
    else
      local key = TRANSPORT_TIP[leg.kind]
      text, sec = string.format(key and L[key] or "%s", shortPlace(leg.to)), leg.sec
    end
    local t = sec and ns.Geo.FormatTime(sec)
    out[#out + 1] = { text = i .. " " .. text .. (t and (" · " .. t) or ""),
                      kind = leg.kind == "walk" and "goto" or leg.kind, current = i == current }
  end
  return out
end

-- Höhe des Kartenkopfs (NPC-Name, Titel/Zone, Porträt): Porträt nur, wenn ein Modell da ist;
-- Texte beginnen 6 px tiefer, 5 px zwischen Name und Zeile darunter
function VM.HeaderHeight(hasModel, nameH, chipH, portrait)
  local text = 6 + (nameH and (nameH + 5) or 0) + (chipH or 0)
  return math.max(hasModel and portrait or 0, text)
end

-- „Im Gebäude“-Hinweis der Kartenvorschau (Spieltest; Zygor schreibt es von Hand in die Schritte):
-- o = { inn, indoor (gelernt), nearInside (Spieler drinnen und nah), eta } → Text oder nil
function VM.IndoorLabel(o)
  local L = ns.L
  local place = (o.inn and L.MAP_INN) or ((o.indoor or o.nearInside) and L.MAP_INSIDE) or nil
  if not place then return nil end
  if o.nearInside then return place .. " · " .. L.MAP_VERY_CLOSE end
  local t = o.eta and ns.Geo.FormatTime(o.eta)
  return t and (place .. " · " .. t) or place
end

-- Gasthaus-Schritt: Heimat setzen oder der NPC ist Gastwirt (Name oder Titel, Englisch/Deutsch)
local INN_WORDS = { "innkeeper", "gastwirt" }
function VM.IsInn(step, npcSub)
  if not step then return false end
  for _, t in ipairs(step.tasks or {}) do
    if t.kind == "home" then return true end
  end
  for _, s in ipairs({ step.npc and step.npc.name or "", npcSub or "" }) do
    local lower = s:lower()
    for _, w in ipairs(INN_WORDS) do
      if lower:find(w, 1, true) then return true end
    end
  end
  return false
end

-- Schritt, um den es am Ziel geht: der des Pfeilziels, sonst der aktuelle, sonst der erste nicht
-- angeheftete (angeheftete „Nebenbei“-Hinweise stehen bei RestedXP vorn in der Liste)
function VM.TargetStep(steps, targetIndex, currentIndex)
  steps = steps or {}
  for _, want in ipairs({ targetIndex, currentIndex }) do
    for _, s in ipairs(steps) do
      if want and s.index == want then return s end
    end
  end
  for _, s in ipairs(steps) do
    if not s.sticky then return s end
  end
  return steps[1]
end

-- Zonen, in denen Fundgebiete gesucht werden: die des Spielers und die der aktiven Schritte (Spieltest:
-- Quests im Nachbargebiet fehlten auf der Karte), jede einmal
function VM.AreaMaps(playerMap, steps)
  local out, seen = {}, {}
  local function add(id) if id and not seen[id] then seen[id] = true; out[#out + 1] = id end end
  add(playerMap)
  for _, s in ipairs(steps or {}) do add(s.location and s.location.mapID) end
  return out
end

-- Steht der Spieler nah an einem Fundort einer der Quests (questSet[questId])? Gleiche Instanz, Weltkoordinaten in Yards.
function VM.InQuestArea(areas, questSet, player, radius)
  if not (player and player.wx and questSet) then return false end
  local r2 = (radius or 0) * (radius or 0)
  for _, a in ipairs(areas or {}) do
    if a.questId and questSet[a.questId] and a.instance == player.instance and a.wx then
      local dx, dy = a.wx - player.wx, a.wy - player.wy
      if dx * dx + dy * dy <= r2 then return true end
    end
  end
  return false
end

-- Fundgebiete: je Aufgabe eine eigene Farbe (Spieltest: zwei Ziele unterscheiden), reihum
-- kontrastreiche Farben zuerst (Spieltest: Orange verschwand auf den braun-orangen Karten)
local AREA_COLORS = { "areaRed", "areaBlue", "areaViolet", "warn", "areaLime" }
function VM.AreaColor(i)
  return AREA_COLORS[((i - 1) % #AREA_COLORS) + 1]
end

-- Farbe je Quest (Spieltest: Liste und Karte zeigen dieselbe Farbe): Quests mit Fundgebiet-Aufgaben
-- (Töten/Erledigen/Sammeln) in Reihenfolge der aktiven Schritte → questId → Farb-Token
local AREA_TASK = { complete = true, kill = true, collect = true }
function VM.QuestColors(steps)
  local out, n = {}, 0
  for _, s in ipairs(steps or {}) do
    for _, t in ipairs(s.tasks or {}) do
      if t.questId and AREA_TASK[t.kind] and not out[t.questId] then
        n = n + 1
        out[t.questId] = VM.AreaColor(n)
      end
    end
  end
  return out
end

-- Quest eines Schritts: erste Aufgabe mit Quest
local function stepQuest(step)
  for _, t in ipairs(step.tasks or {}) do
    if t.questId then return t.questId end
  end
  return nil
end

-- „Nebenbei“ nach Quest gruppiert: aufeinanderfolgende Schritte derselben Quest unter einem Namen.
-- → { { questId, title, color, items = { { text, kind, icon, stepIndex, task } } } }
-- Schrittnummern (Nutzer-Kommentar: „mit RestedUI verschwinden die Nummern“): Zeilen unter „Danach“
-- („39 · Sprecht mit …“); der aktuelle Schritt steht schon im Fortschrittsbalken
function VM.Numbered(text, stepIndex, numbers)
  if not (numbers and stepIndex) then return text end
  return stepIndex .. " · " .. (text or "")
end

-- Questname unter einer Aufgabe (Nutzer-Kommentar: „RXP sagt, was zu tun ist, aber nicht für welche Quest“).
-- Annahme und Abgabe nennen die Quest schon im Text. → { questId, title } oder nil
local OWN_NAME = { accept = true, turnin = true }
function VM.QuestLine(task, titleOf)
  if type(task) ~= "table" or OWN_NAME[task.kind] then return nil end
  local id = tonumber(task.questId)
  if not id or id == 0 then return nil end
  id = math.abs(id)
  local ok, title = pcall(titleOf, id)
  if not (ok and type(title) == "string" and title ~= "") then return nil end
  return { questId = id, title = title }
end

-- Aufbau Jetzt / Nebenbei / Danach (Nutzerwunsch: „besser erkennen, was zueinander gehört“): Zeilen eines
-- Schritts (wie VM.ObjectiveRows) in Blöcke je Quest. Nur Nachbarn derselben Quest kommen zusammen – RestedXPs
-- Reihenfolge bleibt. Titel einmal je Quest (showNames: Schalter „Questnamen“), Farbe wie auf der Karte.
-- → { { questId?, title?, color?, rows = { … } } }
local function rowQuest(row)
  local id = not row.summary and type(row.task) == "table" and tonumber(row.task.questId)
  if not id or id == 0 then return nil end
  return math.abs(id)
end

function VM.QuestBlocks(rows, titleOf, colors, showNames)
  local blocks, cur, named = {}, nil, {}
  for _, row in ipairs(rows or {}) do
    local q = rowQuest(row)
    if not cur or cur.questId ~= q then
      cur = { questId = q, color = q and colors and (colors[q] or colors[-q]) or nil, rows = {} }
      blocks[#blocks + 1] = cur
    end
    cur.rows[#cur.rows + 1] = row
    if q and showNames and titleOf and not cur.title and not named[q] then
      local line = VM.QuestLine(row.task, titleOf)
      if line then cur.title, named[q] = line.title, true end
    end
  end
  return blocks
end

-- Überschrift über dem aktuellen Schritt; in der Vorschau nur die Nummer (das ist nicht „jetzt“)
function VM.NowHeading(index, isPreview)
  local L = ns.L
  if not index then return L.NOW end
  return string.format(isPreview and L.STEP_HEAD or L.NOW_HEAD, index)
end

-- Überschrift „Nebenbei“ mit Anzahl der offenen Aufgaben
function VM.SideHeading(count)
  local L = ns.L
  return L.ON_THE_SIDE .. "  ·  " .. (count == 1 and L.SIDE_COUNT_ONE or string.format(L.SIDE_COUNT, count))
end

-- keep: {[task] = true} – in „Nebenbei“ von Hand abgehakt, bleibt bis zum Schrittwechsel stehen
-- (Fehlklick zurücknehmbar)
local function sideTasks(s, keep)
  local out = {}
  for _, t in ipairs(s and s.tasks or {}) do
    if not (t.completed or t.skipped) or (keep and keep[t]) then out[#out + 1] = t end
  end
  return out
end

function VM.SideGroups(steps, titleOf, colors, keep)
  local groups, cur = {}, nil
  for _, s in ipairs(steps or {}) do
    local open = sideTasks(s, keep)
    if #open > 0 then
      local q = stepQuest(s)
      if not cur or cur.questId ~= q then
        cur = { questId = q, title = q and titleOf and titleOf(q) or nil, color = q and colors and colors[q] or nil,
                items = {} }
        groups[#groups + 1] = cur
      end
      for _, t in ipairs(open) do
        cur.items[#cur.items + 1] = { text = t.text or "", kind = t.kind, icon = t.icon, stepIndex = s.index, task = t }
      end
    end
  end
  return groups
end

-- „Nebenbei“ oben als schmale Leiste (Nutzer-Kommentar): eingeklappt je Quest nur der Name, dazu die
-- Aufgabe, zu der der Pfeil führt; Gruppen ohne Quest zeigen ihre erste Aufgabe. Liefert auch die Anzahl.
function VM.SideCollapsed(groups, open, arrowStep)
  local count = 0
  for _, g in ipairs(groups or {}) do count = count + #g.items end
  if open then return groups, count end
  local out = {}
  for _, g in ipairs(groups or {}) do
    local keep
    for _, it in ipairs(g.items) do
      if arrowStep ~= nil and it.stepIndex == arrowStep then keep = it break end
    end
    if not keep and not g.title then keep = g.items[1] end
    out[#out + 1] = { questId = g.questId, title = g.title, color = g.color, items = { keep } }
  end
  return out, count
end

-- Ansicht „Kompakt“ (Nutzer-Kommentar, Mockup): Kopf, Balken, „Danach“ und Knöpfe nur bei Maus, dann
-- außerhalb des Fensters (darüber/darunter), damit der Schritt nicht springt.
-- chrome: "inside" (normal), "hidden" (Kompakt ohne Maus), "outside" (Kompakt mit Maus)
-- top = Kopf und Balken, bottom = „Danach“ und Knöpfe: im Fenster, außen in einer Leiste oder versteckt;
function VM.CompactParts(view, hovered)
  if view ~= "compact" then return { top = "inside", bottom = "inside", next = true } end
  if hovered then return { top = "outside", bottom = "outside", next = true } end
  return { top = "hidden", bottom = "hidden", next = false }
end

-- gespeicherte Höhe (Normal mit Kopf und Knöpfen im Fenster) → Höhe des Fensters bei diesen Teilen;
-- dims = { top = Kopf+Balken, footer = Knöpfe, pad = Rand statt dessen }
function VM.ChromeFixed(stored, parts, dims)
  if not stored then return nil end
  local h = stored
  if parts.top ~= "inside" then h = h - dims.top + dims.pad end
  if parts.bottom ~= "inside" then h = h - dims.footer + dims.pad end
  return h
end

-- Umkehrung für das Ziehen an der Ecke
function VM.ChromeStored(height, parts, dims)
  local h = height
  if parts.top ~= "inside" then h = h + dims.top - dims.pad end
  if parts.bottom ~= "inside" then h = h + dims.footer - dims.pad end
  return h
end

-- Flugleiste im Fenster (Nutzer-Kommentar: Fluguhr fehlte): „Flug nach Ratschet · 1:42“, bei Schätzung
-- „ca.“; frac = Anteil geflogen, nur mit bekannter Gesamtdauer. fmt: Sekunden → Text (Geo.FormatTime)
function VM.FlightLine(cur, fmt)
  -- weder Ziel noch Restzeit (Reload im Flug): keine Leiste – „Im Flug“ allein sagt nichts (Nutzer)
  if not (cur and (cur.name or cur.left)) then return nil end
  local L = ns.L
  local text = cur.name and string.format(L.FLIGHT_TO, cur.name) or L.FLIGHT_UNKNOWN
  local t = cur.left and (fmt or ns.Geo.FormatTime)(cur.left)
  if t then
    if cur.approx then t = string.format(L.APPROX_TIME, t) end
    text = text .. " · " .. t
  end
  local frac = (cur.left and cur.total and cur.total > 0) and math.min(1, math.max(0, 1 - cur.left / cur.total)) or nil
  return text, frac
end

-- aufgeklapptes „Nebenbei“ oben klappt beim Schrittwechsel wieder zu (Spieltest: schob den neuen Schritt
-- aus dem Fenster); nach dem Laden (kein letzter Schritt) gilt der gespeicherte Zustand
function VM.SideOpenAfter(open, lastStep, curStep)
  if not open then return false end
  return lastStep == nil or lastStep == curStep
end

-- Was am Ziel zu tun ist (Pfeil und Kartentooltip): hingeführter Vorschritt (Questgeber +
-- „Annehmen: Quest“) vor dem aktiven Schritt (NPC als Titel, bis zu 4 offene Aufgaben, wie Zygor)
function VM.TargetInfo(presteps, step)
  for _, p in ipairs(presteps or {}) do
    if p.guided and p.location then
      local name = p.missingName or (p.quest and p.quest.name) or "?"
      return starterName(p.starter), { { text = string.format(ns.L.MAP_TIP_ACCEPT, name), kind = "accept" } }
    end
  end
  if not step then return nil, {} end
  local tasks = {}
  for _, t in ipairs(step.tasks or {}) do
    if not (t.completed or t.skipped or t.loading) and #tasks < 4 then tasks[#tasks + 1] = { text = t.text, kind = t.icon or t.kind } end
  end
  return (step.npc and VM.GameName(step.npc.id, step.npc.name)) or step.title, tasks
end

-- eine Zeile unter dem Pfeil: erste offene Aufgabe (ohne Farbcodes), sonst der Titel
function VM.ArrowGoal(title, tasks, side)
  local first = tasks and tasks[1]
  local s = first and plainText(first.text or "") or ""
  if s == "" then s = title and plainText(title) or "" end
  if s == "" then return nil end
  return side and string.format(ns.L.ARROW_SIDE, s) or s
end

-- Fokus-Modus: die Pille zeigt schon die Aufgabe → die Zeile unter dem Pfeil nur, wenn sie etwas anderes
-- sagt (Nebenbei-Ziel, „Hin“, Weiterreise nach dem Flug); Farbcodes zählen nicht
function VM.FocusGoal(goal, pillText)
  if not goal or goal == "" then return nil end
  if pillText and plainText(goal) == plainText(pillText) then return nil end
  return goal
end

-- Pfeilziel in einem Nebenbei-Schritt? RestedXP stellt Nebenbei-Schritte vor den aktuellen und gibt
-- dem ersten offenen Wegpunkt den Pfeil (GuideWindow.lua:855ff, map.lua:1112ff) – so will es der
-- Guide (der Autor kann Wegpunkte mit Radius 0 nachrangig machen). RestedUI folgt dem und sagt es nur
-- dazu. Rückgabe: Schrittnummer des Nebenbei-Schritts oder nil
function VM.SideTarget(steps, targetIndex, currentIndex)
  if not targetIndex or targetIndex == currentIndex then return nil end
  for _, s in ipairs(steps or {}) do
    if s.index == targetIndex then return s.sticky and targetIndex or nil end
  end
  return nil
end

-- Flugziel auf der Flugkarte. nodes = { slot, id, name (Spielname), reachable }; want = { nodeId
-- (eigene Route), location (Großbuchstaben aus „.fly Ort“) }; fpdbNames = id → RestedXP-Name.
-- Liefert Platz auf der Karte und „Flieg nach <Ort>“ oder nil.
function VM.TaxiDestination(nodes, want, fpdbNames)
  want, fpdbNames = want or {}, fpdbNames or {}
  local function hit(n)
    if want.nodeId then return n.id == want.nodeId end
    local loc = want.location
    if not loc then return false end
    local function has(name) return type(name) == "string" and name:upper():find(loc, 1, true) ~= nil end
    return has(fpdbNames[n.id]) or has(n.name)
  end
  local full = want
  for _, pass in ipairs({ "route", "guide" }) do
    if pass == "guide" then want = { location = full.location } end
    for _, n in ipairs(nodes or {}) do
      if n.reachable and hit(n) then
        return n.slot, string.format(ns.L.NAV_FLY_TO, shortPlace(n))
      end
    end
  end
  -- Ziel des Guides noch nicht gelernt (Spieltest Feathermoon): der Ersatz, den der Guide-Text nennt
  -- („fliegt stattdessen nach Thalanaar“), sonst der Flugpunkt der eigenen Planung zum unbekannten Ziel
  if not full.location then return nil end
  local text = type(full.hint) == "string" and full.hint:lower() or nil
  local function named(n)
    for _, name in ipairs({ n.name, fpdbNames[n.id] }) do
      local short = type(name) == "string" and (name:match("^([^,]+)") or name):lower()
      if short and #short >= 4 and text:find(short, 1, true) then return true end
    end
    return false
  end
  for _, pass in ipairs({ "hint", "planned" }) do
    for _, n in ipairs(nodes or {}) do
      if n.reachable and ((pass == "hint" and text and named(n)) or (pass == "planned" and full.planned and n.id == full.planned)) then
        return n.slot, string.format(ns.L.NAV_FLY_INSTEAD, shortPlace(n))
      end
    end
  end
  return nil
end

-- Popover am Zahnrad: rechtsbündig darunter, wenn es links genug Platz hat, sonst linksbündig
-- Angeheftetes Seitenfenster (Schnell-Einstellungen): rechts neben dem Fenster, wenn es dort auf den
-- Bildschirm passt, sonst links; passt es nirgends, rechts (der Bildschirmrand klemmt es fest)
local DOCK_GAP = 8
VM.DOCK_GAP = DOCK_GAP
function VM.DockSide(winLeft, winRight, width, screenW)
  if winRight + DOCK_GAP + width <= screenW then return "right" end
  if winLeft - DOCK_GAP - width >= 0 then return "left" end
  return "right"
end

function VM.PopoverSide(anchorLeft, anchorRight, width, screenW)
  if anchorRight - width >= 0 then return "right" end
  return "left"
end

-- Kartenvorschau mit Route (Spieler + Linie) nur nah oder im Zielgebiet, sonst nur der Zielort
-- (Spieltest). Nachbargebiet in ein paar Minuten Fußweg zählt als nah (Southshore → Alterac ~850 yd).
-- Puffer gegen Hin- und Herspringen: rein ≤ 1500 yd, raus erst > 1700 yd.
VM.PREVIEW_NEAR_IN, VM.PREVIEW_NEAR_OUT = 1500, 1700
function VM.PreviewNear(wasNear, sameZone, dist)
  if sameZone then return true end
  if not dist then return false end
  return dist <= (wasNear and VM.PREVIEW_NEAR_OUT or VM.PREVIEW_NEAR_IN)
end

-- Vorschau selbst zoomen/verschieben (Spieltest). v = { scale, offX, offY } wie in MP.Show:
-- Bildpunkt = (lx·scale + offX, ly·scale − offY). Die Karte füllt immer den Ausschnitt.
local function clampView(scale, offX, offY, viewW, viewH, layerW, layerH)
  local mapW, mapH = layerW * scale, layerH * scale
  offX = math.max(viewW - mapW, math.min(0, offX))
  offY = math.max(0, math.min(mapH - viewH, offY))
  return { scale = scale, offX = offX, offY = offY, mapW = mapW, mapH = mapH }
end

-- Mausrad: factor > 1 hinein; der Kartenpunkt unter (cx, cy) bleibt stehen
function VM.ZoomView(v, factor, cx, cy, viewW, viewH, layerW, layerH, maxScale)
  local minScale = math.max(viewW / layerW, viewH / layerH)
  local scale = math.max(minScale, math.min(maxScale, v.scale * factor))
  local lx, ly = (cx - v.offX) / v.scale, (cy + v.offY) / v.scale
  return clampView(scale, cx - lx * scale, ly * scale - cy, viewW, viewH, layerW, layerH)
end

-- Ziehen: dx nach rechts, dy nach unten (Bildpunkte); die Karte folgt der Maus
function VM.PanView(v, dx, dy, viewW, viewH)
  local mapW, mapH = v.mapW, v.mapH
  local offX = math.max(viewW - mapW, math.min(0, v.offX + dx))
  local offY = math.max(0, math.min(mapH - viewH, v.offY - dy))
  return { scale = v.scale, offX = offX, offY = offY, mapW = mapW, mapH = mapH }
end

-- Zielkoordinaten (0–1) wie auf der Weltkarte: „42.3, 67.1“
function VM.Coords(x, y)
  if not (x and y) then return nil end
  return string.format("%.1f, %.1f", x * 100, y * 100)
end

-- Welche Karte die Routenkarte zeigt: kurze Wege über eine Zonengrenze bleiben auf einer
-- Zone (Zonenrechtecke überlappen); erst sonst die gemeinsame Karte (Kontinent)
function VM.ChooseMap(o)
  if o.playerOnTarget then return o.targetMap end
  if o.targetOnPlayer and o.playerMap then return o.playerMap end
  return o.common or o.targetMap
end

-- Größter Zoom als Anteil der Kartenbreite: mindestens minYards sichtbar (Zone wie Kontinent)
function VM.ZoomFrac(widthYards, minYards, default)
  if not (widthYards and widthYards > 0) then return default end
  return math.min(1, minYards / widthYards)
end

-- Guide kurz weg (RestedXP lädt ihn neu, z. B. beim Profilwechsel): so lange die letzte Anzeige halten
VM.GAP_HOLD = 1.5
function VM.HoldGap(lastOkAt, now)
  return (lastOkAt ~= nil and now - lastOkAt < VM.GAP_HOLD) and true or false
end

-- Kein Guide: Fensterhöhe und Lage des Blocks („Kein Guide geladen“ + Knopf) von oben.
-- stored = gezogene Höhe (nil = automatisch), top = Kopf (der Balken ist ohne Guide unsichtbar und zählt
-- nicht), hint = Karte darüber, block = Höhe von Text und Knopf. Gezogene Höhe bleibt (Spieltest: das
-- Fenster schrumpfte beim Loslassen), der Block sitzt genau mittig im freien Platz (Spieltest: saß zu tief).
VM.EMPTY_PAD = 24
function VM.EmptyLayout(stored, top, hint, block)
  local free = top + hint
  local natural = free + 2 * VM.EMPTY_PAD + block
  local h = math.max(natural, stored or 0)
  return h, free + math.floor((h - free - block) / 2)
end

-- Scrollbalken: Daumenhöhe und Abstand von oben; nil, wenn nichts überläuft
function VM.ScrollThumb(contentH, viewH, offset, trackH)
  if not (contentH and viewH and contentH > viewH and viewH > 0) then return nil end
  local h = math.max(24, trackH * viewH / contentH)
  local maxOff = contentH - viewH
  local t = math.max(0, math.min(1, (offset or 0) / maxOff))
  return h, t * (trackH - h)
end

-- Fensterhöhe: automatisch (wächst mit Inhalt bis maxHeight) oder fest
-- (vom Spieler gezogen; Inhalt scrollt). Liefert Höhe und Höhe des Scrollbereichs.
-- Abstand oben, der Inhalt der Höhe contentH im Bereich scrollH senkrecht mittig setzt (Abschluss eines Guides)
function VM.CenterPad(scrollH, contentH)
  local free = (tonumber(scrollH) or 0) - (tonumber(contentH) or 0)
  return free > 0 and math.floor(free / 2) or 0
end

function VM.WindowHeight(contentH, opts)
  local height
  if opts.fixedHeight then
    height = math.max(VM.MIN_H, opts.fixedHeight)
    -- fit: feste Höhe nur als Obergrenze (kein leerer Platz bei kurzen Schritten)
    if opts.fit then height = math.min(height, opts.top + contentH + opts.footer) end
  else
    height = math.min(opts.top + contentH + opts.footer, opts.maxHeight)
  end
  return height, height - opts.top - opts.footer
end

local function isOpen(task)
  return not (task.completed or task.skipped)
end

function VM.OpenTasks(step)
  local out = {}
  for _, t in ipairs(step and step.tasks or {}) do
    if isOpen(t) then out[#out + 1] = t end
  end
  return out
end

-- Ziele zuerst (wie Zygor): Questziel mit Fortschritt als Hauptzeile, der Guide-Text dazu klein darunter,
-- erledigte Ziele zusammengefasst. RestedXP sagt nicht, welche Textzeile zu welchem Ziel gehört:
-- zugeordnet wird über die farbig markierten Namen im Text („Knochen“ → „Hohler Geierknochen“).
-- Was nicht eindeutig passt, bleibt, wo es war.
local MIN_TOKEN = 4

-- „Hohler Geierknochen: 4/10“ → "Hohler Geierknochen", "4/10"
function VM.ObjectiveName(text)
  local plain = plainText(text):gsub("^%s+", ""):gsub("%s+$", "")
  local name, count = plain:match("^(.-):%s*(%d+%s*/%s*%d+)$")
  if name then return name, (count:gsub("%s", "")) end
  return plain, nil
end

local function isObjective(t)
  return (t.kind == "complete" or t.kind == "collect") and not t.info
end

-- farbig markierte Namen im Guide-Text (klein, ohne Farbcodes)
local function colorTokens(text)
  local out = {}
  for seg in tostring(text or ""):gmatch("|c%x%x%x%x%x%x%x%x(.-)|r") do
    seg = plainText(seg):gsub("^%s+", ""):gsub("%s+$", ""):lower()
    if #seg >= MIN_TOKEN then out[#out + 1] = seg end
  end
  return out
end

local function matches(tokens, objName)
  local name = objName:lower()
  for _, tok in ipairs(tokens) do
    if name:find(tok, 1, true) or tok:find(name, 1, true) then return true end
  end
  return false
end

-- Haken vor der Aufgabe: nil (Anweisung, kein Haken), "done" (vom Spiel erledigt), "ticked" (von Hand
-- abgehakt, zurücknehmbar) oder "open"
function VM.TickState(task)
  if not task or task.info then return nil end
  if task.completed then return "done" end
  if task.skipped then return "ticked" end
  return "open"
end

-- Haken eines ganzen Schritts („Danach“): nil ohne abhakbare Aufgabe, "open" solange eine offen ist,
-- "done" wenn das Spiel alle erledigt hat, sonst "ticked"
function VM.StepTickState(tasks)
  local any, ticked = false, false
  for _, t in ipairs(tasks or {}) do
    local s = VM.TickState(t)
    if s == "open" then return "open" end
    if s then any = true end
    if s == "ticked" then ticked = true end
  end
  if not any then return nil end
  return ticked and "ticked" or "done"
end

-- Aufgaben, die ein Klick trifft: abhaken (on) nur offene, zurücknehmen nur von Hand abgehakte
function VM.TickTargets(tasks, on)
  local out = {}
  for _, t in ipairs(tasks or {}) do
    if VM.TickState(t) == (on and "open" or "ticked") then out[#out + 1] = t end
  end
  return out
end

-- rows: offene Zeilen in Reihenfolge ({task} oder Ziel {task, name, count, notes});
-- done: erledigte Ziele ({task, name, count, notes}) für die Sammelzeile;
-- keepDone: erledigte Ziele bleiben abgehakt an ihrer Stelle (done bleibt leer)
function VM.ObjectiveRows(tasks, keepDone)
  local objs, byTask = {}, {}
  for _, t in ipairs(tasks or {}) do
    if isObjective(t) then
      local name, count = VM.ObjectiveName(t.text)
      local o = { task = t, name = name, count = count, notes = {} }
      objs[#objs + 1] = o
      byTask[t] = o
    end
  end
  -- Guide-Text zum ersten offenen passenden Ziel, sonst zum ersten erledigten
  local moved = {}
  if #objs > 0 then
    for _, t in ipairs(tasks) do
      if t.info then
        local tokens = colorTokens(t.text)
        local open, closed
        for _, o in ipairs(objs) do
          if matches(tokens, o.name) then
            local done = o.task.completed or o.task.skipped
            if not done and not open then open = o end
            if done and not closed then closed = o end
          end
        end
        local target = open or closed
        if target then
          target.notes[#target.notes + 1] = t
          moved[t] = true
        end
      end
    end
  end
  local rows, done = {}, {}
  for _, t in ipairs(tasks or {}) do
    local o = byTask[t]
    if o then
      if (t.completed or t.skipped) and not keepDone then done[#done + 1] = o else rows[#rows + 1] = o end
    elseif not moved[t] then
      rows[#rows + 1] = { task = t }
    end
  end
  return rows, done
end

function VM.Build(guide, activeSteps, currentIndex, upcoming, opts)
  local L = ns.L
  local nextCount = opts and opts.nextCount or VM.MAX_NEXT
  local showSide = not (opts and opts.showSide == false)
  local vm = { state = "noguide", side = {}, next = {}, progress = 0 }
  if not guide or guide.isEmpty then return vm end
  vm.state = "ok"
  vm.title = guide.displayName

  -- Vorschau eines früheren Schritts: nur dieser Schritt, kein „Nebenbei“
  if opts and opts.preview then
    vm.main, vm.isPreview = opts.preview, true
    for i = 1, math.min(nextCount, #(upcoming or {})) do vm.next[i] = upcoming[i] end
    local total = guide.stepCount or 0
    if total > 0 then
      vm.stepLabel = string.format(L.STEP_X_OF_Y, opts.preview.index, total)
      vm.progress = math.max(0, math.min(1, opts.preview.index / total))
    end
    return vm
  end

  local main
  for _, s in ipairs(activeSteps or {}) do
    if s.index == currentIndex then main = s end
  end
  if not main then
    for _, s in ipairs(activeSteps or {}) do
      if not main or (s.index or 0) > (main.index or 0) then main = s end
    end
  end
  vm.main = main

  for _, s in ipairs(activeSteps or {}) do
    if showSide and s ~= main and #sideTasks(s, opts and opts.sideKeep) > 0 then vm.side[#vm.side + 1] = s end
  end

  for i = 1, math.min(nextCount, #(upcoming or {})) do
    vm.next[i] = upcoming[i]
  end

  local total = guide.stepCount or 0
  local cur = currentIndex or (main and main.index) or 0
  if total > 0 then
    vm.stepLabel = string.format(L.STEP_X_OF_Y, cur, total)
    vm.progress = math.max(0, math.min(1, cur / total))
    -- am letzten Schritt (auch wenn die Karte einen übrig gebliebenen Nebenbei-Schritt zeigt)
    vm.atLast = cur == total
    -- selbst geöffneter, fertiger Guide bleibt am Ende stehen (Adapter:OpenGuide): sagen, dass er fertig ist
    if guide.heldAtEnd then
      vm.stepLabel, vm.progress, vm.atLast = L.GUIDE_FINISHED, 1, true
      -- Abschlusskarte statt des letzten Schritts (Nutzerwunsch, wie Zygor); „Danach“ gibt es nicht mehr
      vm.finished = { title = guide.displayName, nextTitle = guide.nextTitle }
      vm.main, vm.next = nil, {}
    end
  end
  return vm
end
