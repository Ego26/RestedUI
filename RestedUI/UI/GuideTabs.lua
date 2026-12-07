local _, ns = ...

-- Guide-Tabs (Nutzerwunsch, wie Zygor): Leiste unter dem Fenstertitel zum Wechseln zwischen Guides.
-- RestedXP merkt sich den Schritt je Guide selbst; hier nur, welche Guides offen sind und welcher aktiv ist.
-- state = { list = { { group, name, key, title } … }, active = n } (pro Charakter)
local GT = {}
ns.GuideTabs = GT

local function find(state, key)
  for i, t in ipairs(state.list) do if t.key == key then return i end end
end

local function clampActive(state)
  local n = #state.list
  if n == 0 then state.active = 1 return end
  state.active = math.max(1, math.min(n, tonumber(state.active) or 1))
end

-- Guide gewechselt (Menü am Titel, RestedXP lädt den nächsten, Tab-Klick): schon offen → nur aktiv;
-- sonst ersetzt er den aktiven Tab (Nutzer: alter Tab zu, neuer auf). true, wenn sich etwas geändert hat.
function GT.Sync(state, guide)
  if not (guide and guide.key) then return false end
  clampActive(state)
  local entry = { group = guide.group, name = guide.name, key = guide.key, title = guide.displayName or guide.name }
  local i = find(state, guide.key)
  if i then
    local changed = state.active ~= i or state.list[i].title ~= entry.title
    state.active, state.list[i].title = i, entry.title
    return changed
  end
  if #state.list == 0 then
    state.list[1], state.active = entry, 1
  else
    state.list[state.active] = entry
  end
  return true
end

-- „+“: neuer Tab ans Ende (schon offen → nur aktiv)
function GT.Add(state, entry)
  local i = find(state, entry.key)
  if not i then
    state.list[#state.list + 1] = entry
    i = #state.list
  end
  state.active = i
end

-- Tab i schließen; der letzte bleibt (RestedXP hat immer einen Guide). War i aktiv, wird der rechte, sonst der
-- linke Nachbar aktiv und zurückgegeben (zum Laden).
function GT.Close(state, i)
  if #state.list <= 1 or not state.list[i] then return nil end
  clampActive(state)
  local wasActive = state.active == i
  table.remove(state.list, i)
  if wasActive then
    state.active = math.min(i, #state.list)
    return state.list[state.active]
  end
  if state.active > i then state.active = state.active - 1 end
  return nil
end

-- Guides, die es nicht mehr gibt (exists(group, name) == false), still entfernen
function GT.Prune(state, exists)
  local activeKey = state.list[state.active] and state.list[state.active].key
  for i = #state.list, 1, -1 do
    local t = state.list[i]
    if exists(t.group, t.name) == false then table.remove(state.list, i) end
  end
  state.active = activeKey and find(state, activeKey) or state.active
  clampActive(state)
end

-- Welche Tabs passen in avail neben „+“ (plusW)? Passt nicht alles, braucht „»“ (moreW) Platz. Der aktive Tab
-- bleibt immer sichtbar (an letzter Stelle). Rückgabe: Liste der sichtbaren Nummern, ob „»“ nötig ist.
function GT.Fit(widths, avail, plusW, moreW, active)
  local total = 0
  for _, w in ipairs(widths) do total = total + w end
  local shown = {}
  if total + plusW <= avail then
    for i = 1, #widths do shown[i] = i end
    return shown, false
  end
  local space, used = avail - plusW - moreW, 0
  for i, w in ipairs(widths) do
    if used + w > space then break end
    shown[#shown + 1], used = i, used + w
  end
  if active and widths[active] then
    local has = false
    for _, i in ipairs(shown) do if i == active then has = true end end
    if not has then
      while #shown > 0 and used + widths[active] > space do
        used = used - widths[shown[#shown]]
        shown[#shown] = nil
      end
      shown[#shown + 1] = active
    end
  end
  return shown, true
end
