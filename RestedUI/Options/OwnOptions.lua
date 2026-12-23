local ADDON, ns = ...

-- RestedUIs eigene Einstellungen als Modell (für das Optionsfenster).
-- item: key, label (Locale-Schlüssel), kind = toggle|cycle|range|action, path in ns.db,
-- values/display (cycle), min/max/step/format (range), onChange(value) bzw. run() (action).
-- needs: ausgegraut, solange es nichts bewirkt – "arrow" nur mit Pfeil, "route" mit Pfeil oder Weg auf der Karte.
local OO = {}
ns.OwnOptions = OO

local function percent(v) return math.floor((v or 0) * 100 + 0.5) .. " %" end

-- Einstellungen ändern die Übersetzung der Schritte (Spielnamen, Haken …): zwischengespeicherte verwerfen
local function invalidate()
  if ns.Adapter and ns.Adapter.InvalidateSteps then ns.Adapter:InvalidateSteps() end
end
local function refreshWindow()
  invalidate()
  if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:Refresh() end
end
local function appearance()
  invalidate()
  if ns.GuideWindow and ns.GuideWindow.frame then ns.GuideWindow:ApplyAppearance() end
end
local function mapRefresh()
  if ns.MapOverlay and ns.MapOverlay.Schedule then ns.MapOverlay:Schedule() end
end
local function questRefresh()
  if ns.QuestService and ns.QuestService.deps then ns.QuestService:Refresh() end
end

function OO.Sections()
  return {
    { key = "window", title = "OPT_SEC_WINDOW", items = {
      { key = "lock", label = "LOCK", kind = "toggle", path = { "window", "locked" }, onChange = refreshWindow },
      -- Nutzer: alles Skalierbare als Regler über den ganzen Bereich; ab 10 %, bei 0 % wäre es unsichtbar und nicht
      -- mehr zu erreichen
      { key = "scale", label = "SCALE", kind = "range", path = { "window", "scale" }, min = 0.1, max = 2, step = 0.05,
        format = percent, onChange = function() if ns.GuideWindow then ns.GuideWindow:ApplyScale(true) end end },
      { key = "font", label = "FONT_SIZE", kind = "cycle", path = { "window", "fontSize" }, values = ns.FONT_SIZES,
        display = function(v) return ns.L["FONT_" .. tostring(v)] end, onChange = appearance },
      -- Aussehen: Wechsel lädt die Oberfläche neu (Renderer fragt vorher, confirm)
      { key = "skin", label = "SKIN", kind = "cycle", path = { "window", "skin" }, values = { "modern", "blizzard" },
        display = function(v) return ns.L["SKIN_" .. string.upper(v)] end, confirm = "SKIN_RELOAD",
        active = function() return ns.Theme and ns.Theme.Skin and ns.Theme.Skin() or nil end },
      { key = "fontFace", label = "FONT_FACE", kind = "select", path = { "window", "fontFace" },
        -- ohne Schriften, die die Buchstaben der Spielsprache nicht zeigen (Harry P: keine Umlaute)
        values = function()
          local db = ns.db and ns.db.window
          return ns.Fonts.Faces(ns.Fonts.LSM(), ns.W and ns.W.FontCovers, db and db.fontFace)
        end,
        onChange = function()
          if ns.W then ns.W.ApplyFonts() end
          refreshWindow()
          -- Maße (Zahnrad-Menü, Optionsseite) erst messen, wenn die neue Schrift geladen ist
          if C_Timer and C_Timer.After then
            C_Timer.After(0.3, function()
              if ns.W and ns.W.ResetLayoutScale then ns.W.ResetLayoutScale() end
              appearance()
            end)
          end
        end },
      { key = "opacity", label = "OPACITY", kind = "range", path = { "window", "bgAlpha" }, min = 0.2, max = 1, step = 0.05,
        format = percent, onChange = appearance },
      { key = "next", label = "OPT_NEXT", kind = "cycle", path = { "window", "nextCount" }, values = ns.NEXT_COUNTS,
        display = tostring, onChange = refreshWindow },
      { key = "side", label = "SHOW_SIDE", kind = "toggle", path = { "window", "showSide" }, onChange = refreshWindow },
      { key = "sideTop", label = "SIDE_TOP", kind = "toggle", path = { "window", "sideTop" }, onChange = refreshWindow },
      { key = "departure", label = "DEPARTURE", kind = "toggle", path = { "window", "departure" },
        onChange = function()
          if ns.Departure then ns.Departure.sig = nil; pcall(ns.Departure.Update, ns.Departure) end
          refreshWindow()
        end },
      { key = "party", label = "PARTY", kind = "toggle", path = { "window", "party" },
        onChange = function(v)
          -- RestedXPs Gruppenfenster nur zurück, wenn RestedUI die Gruppe nicht selbst zeigt
          if ns.Adapter and ns.Adapter.SetRXPPartyHidden then pcall(ns.Adapter.SetRXPPartyHidden, ns.Adapter, v) end
          refreshWindow()
        end },
      { key = "ticks", label = "TICKS", kind = "toggle", path = { "window", "ticks" }, onChange = refreshWindow },
      { key = "flightBar", label = "FLIGHT_BAR", kind = "toggle", path = { "window", "flightBar" }, onChange = refreshWindow },
      -- Gegenstände anklickbar (Spec 2026-12-11): wirkt beim nächsten Klick, nichts neu aufzubauen
      { key = "itemClicks", label = "ITEM_CLICKS", kind = "toggle", path = { "window", "itemClicks" } },
      { key = "shoppingList", label = "SHOPPING_LIST", kind = "toggle", path = { "window", "shoppingList" },
        onChange = function() if ns.ShoppingList then pcall(ns.ShoppingList.Update, ns.ShoppingList) end end },
      { key = "focusRightClick", label = "FOCUS_RIGHT", kind = "toggle", path = { "focus", "rightClick" } },
      { key = "charHint", label = "CHAR_HINT", kind = "toggle", path = { "window", "charHint" }, onChange = refreshWindow },
      { key = "gameNames", label = "GAME_NAMES", kind = "toggle", path = { "window", "gameNames" },
        onChange = function() if ns.GuideNames then ns.GuideNames.Reset() end; refreshWindow() end },
      { key = "portrait", label = "SHOW_PORTRAIT", kind = "toggle", path = { "window", "portrait" }, onChange = refreshWindow },
      { key = "mapPreview", label = "MAP_PREVIEW", kind = "toggle", path = { "window", "mapPreview" },
        onChange = refreshWindow },
      { key = "stepNumbers", label = "STEP_NUMBERS", kind = "toggle", path = { "window", "stepNumbers" },
        onChange = function() refreshWindow(); mapRefresh() end },
      { key = "questNames", label = "QUEST_NAMES", kind = "toggle", path = { "window", "questNames" },
        onChange = refreshWindow },
      { key = "xpProgress", label = "XP_PROGRESS", kind = "toggle", path = { "window", "xpProgress" },
        onChange = refreshWindow },
      { key = "guideHint", label = "GUIDE_HINT", kind = "toggle", path = { "window", "guideHint" },
        onChange = function() if ns.GuideWindow and ns.GuideWindow.UpdateTitleHint then ns.GuideWindow:UpdateTitleHint() end end },
      { key = "guideTabs", label = "GUIDE_TABS", kind = "toggle", path = { "window", "guideTabs" },
        onChange = refreshWindow },
      { key = "guideProgress", label = "GUIDE_PROGRESS", kind = "toggle", path = { "window", "guideProgress" },
        onChange = refreshWindow },
      { key = "guideReopen", label = "GUIDE_REOPEN", kind = "toggle", path = { "window", "guideReopen" } },
      { key = "guardPlace", label = "GUARD_PLACE", kind = "toggle", path = { "window", "guardPlace" } },
      { key = "bankSkip", label = "BANK_SKIP", kind = "toggle", path = { "window", "bankSkip" } },
      { key = "stepState", label = "STEP_STATE", kind = "toggle", path = { "window", "stepState" } },
      { key = "travelSkip", label = "TRAVEL_SKIP_OPT", kind = "toggle", path = { "window", "travelSkip" } },
      { key = "cleanup", label = "CLEANUP_OPT", kind = "toggle", path = { "window", "cleanup" } },
      -- drei Ansichten statt Fokus-Schalter (Nutzer-Kommentar): Normal, Kompakt, Fokus
      { key = "view", label = "VIEW_MODE", kind = "cycle", path = { "window", "view" },
        values = { "normal", "compact", "focus" }, display = function(v) return ns.L["VIEW_" .. string.upper(v)] end,
        onChange = function(v) ns.SetView(v) end },
      { key = "showRXP", label = "SHOW_RXP", kind = "toggle", path = { "showRXPWindow" },
        onChange = function(v) if ns.SetRXPWindowShown then ns.SetRXPWindowShown(v) end end },
      { key = "resetSize", label = "RESET_SIZE", kind = "action",
        run = function() if ns.GuideWindow then ns.GuideWindow:ResetSize() end end },
    } },
    { key = "nav", title = "OPT_SEC_NAV", items = {
      -- aus = gar kein Pfeil: RestedXPs Pfeil bleibt ebenfalls versteckt (Nutzer)
      { key = "arrow", label = "NAV_ARROW", kind = "toggle", path = { "nav", "arrow" }, onChange = mapRefresh },
      { key = "arrowScale", label = "OPT_ARROW_SCALE", kind = "range", path = { "nav", "arrowScale" },
        min = 0.1, max = 2, step = 0.05, format = percent, needs = "arrow",
        onChange = function() if ns.Arrow then ns.Arrow:ApplyScale(true) end end },
      -- Farbe auf dem Weg, frei wählbar (Farbwähler des Spiels, gespeichert als „rrggbb“); der Pfeil übernimmt sie
      -- beim nächsten Bild
      { key = "arrowColor", label = "OPT_ARROW_COLOR", kind = "color", path = { "nav", "arrowColor" }, needs = "arrow",
        rgb = function(v) return ns.Theme.ArrowRGB(v) end },
      { key = "arrowColorReset", label = "OPT_ARROW_COLOR_RESET", kind = "action", needs = "arrow",
        run = function() ns.db.nav.arrowColor = "gold" end },
      -- Weg und Questgebiete: unabhängig vom Pfeil (Nutzer-Meldung: Pfeil aus → Gebiete waren mit weg)
      { key = "mapLine", label = "NAV_MAPLINE", kind = "toggle", path = { "nav", "mapLine" }, onChange = mapRefresh },
      { key = "areas", label = "NAV_AREAS", kind = "toggle", path = { "nav", "areas" }, onChange = mapRefresh },
      { key = "nextPins", label = "NAV_NEXT_PINS", kind = "toggle", path = { "nav", "nextPins" }, onChange = mapRefresh },
      { key = "patrols", label = "NAV_PATROLS", kind = "toggle", path = { "nav", "patrols" },
        onChange = function() mapRefresh(); refreshWindow() end },
      { key = "arrowCurrent", label = "NAV_ARROW_CURRENT", kind = "toggle", path = { "nav", "arrowCurrent" },
        onChange = function() if ns.Navigator then ns.Navigator:Invalidate() end; mapRefresh() end },
      { key = "hearthDetour", label = "NAV_HEARTH_DETOUR", kind = "toggle", path = { "nav", "hearthDetour" },
        onChange = function() if ns.Arrow then ns.Arrow.detourAt = nil end; mapRefresh() end },
      { key = "minSave", label = "OPT_MIN_SAVE", kind = "range", path = { "nav", "minSaveSec" },
        min = 0, max = 300, step = 10, format = function(v) return v .. " s" end, needs = "route" },
      { key = "learnRadius", label = "OPT_LEARN_RADIUS", kind = "range", path = { "nav", "learnRadius" },
        min = 50, max = 400, step = 10, format = function(v) return v .. " yd" end, needs = "route" },
      { key = "learnDetour", label = "OPT_LEARN_DETOUR", kind = "range", path = { "nav", "learnMaxDetourSec" },
        min = 15, max = 180, step = 5, format = function(v) return v .. " s" end, needs = "route" },
    } },
    { key = "quest", title = "OPT_SEC_QUEST", items = {
      { key = "questEnabled", label = "OPT_QUEST_ENABLED", kind = "toggle", path = { "quest", "enabled" },
        onChange = questRefresh },
      { key = "timeOnly", label = "OPT_TIME_ONLY", kind = "range", path = { "quest", "maxTimeOnlySec" },
        min = 60, max = 600, step = 30, format = function(v) return v .. " s" end, onChange = questRefresh },
      { key = "minPerLevel", label = "OPT_MIN_PER_LEVEL", kind = "range", path = { "quest", "fallbackMinPerLevel" },
        min = 20, max = 120, step = 5, format = function(v) return v .. " min" end, onChange = questRefresh },
    } },
  }
end

function OO.Get(db, path)
  local v = db
  for _, k in ipairs(path) do
    if type(v) ~= "table" then return nil end
    v = v[k]
  end
  return v
end

function OO.Set(db, path, value)
  local t = db
  for i = 1, #path - 1 do
    t[path[i]] = t[path[i]] or {}
    t = t[path[i]]
  end
  t[path[#path]] = value
end

-- Schnellzugriff: wichtigste Einstellungen beider Addons (RestedXP-Pfad = {Reiter, Schlüssel})
function OO.QuickItems()
  return {
    { source = "own", key = "arrow" }, { source = "own", key = "mapLine" }, { source = "own", key = "areas" },
    { source = "own", key = "questEnabled" },
    { source = "own", key = "view" }, { source = "own", key = "lock" }, { source = "own", key = "font" },
    { source = "rxp", path = { "generalSettings", "showEnabled" } },
    { source = "rxp", path = { "generalSettings", "enableQuestAutomation" } },
    { source = "rxp", path = { "generalSettings", "enableQuestRewardAutomation" } },
    { source = "rxp", path = { "generalSettings", "enableFPAutomation" } },
    { source = "rxp", path = { "generalSettings", "enableGossipAutomation" } },
    { source = "rxp", path = { "lookAndFeel", "hideCompletedSteps" } },
    { source = "rxp", path = { "generalSettings", "lockFrames" } },
  }
end

-- Zahnrad-Popover: Gruppen aus denselben Einträgen wie das Optionsfenster
function OO.PopoverGroups()
  return {
    -- nur, was man unterwegs öfter umstellt (Spieltest: 23 Einträge waren zu viele; wie Zygor/RestedXP),
    -- alles andere unter „Alle Einstellungen“ (RestedXPs Fenster dort im RestedXP-Reiter)
    { title = "POP_DISPLAY", keys = { "skin", "view", "font", "fontFace", "scale", "opacity", "next", "side" } },
    { title = "OPT_SEC_NAV", keys = { "arrow", "mapLine" } },
    { title = "OPT_SEC_WINDOW", keys = { "lock" } },
  }
end

-- −/+ über eine Werteliste: immer in Zahlenreihenfolge (auch wenn die Liste absteigt),
-- am Rand stehen bleiben; unbekannter Wert → nächstliegender als Ausgang
function OO.Step(values, current, dir)
  local sorted = {}
  for i, v in ipairs(values) do sorted[i] = v end
  table.sort(sorted)
  local idx, best = 1, nil
  if current ~= nil then
    for i, v in ipairs(sorted) do
      local d = math.abs(v - current)
      if not best or d < best then idx, best = i, d end
    end
  end
  idx = math.max(1, math.min(#sorted, idx + (dir or 0)))
  return sorted[idx]
end

-- Eintrag eigener Einstellungen per Schlüssel
function OO.Find(key)
  for _, s in ipairs(OO.Sections()) do
    for _, it in ipairs(s.items) do if it.key == key then return it end end
  end
end
