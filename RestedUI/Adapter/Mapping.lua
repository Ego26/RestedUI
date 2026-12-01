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

local function hasText(text)
  return type(text) == "string" and text ~= "" and text ~= " "
end

local function isMarkerOnly(el)
  if el.tag == "goto" then return true end
  -- text == nil heißt bei RestedXP „keine Anzeigezeile“ (GuideWindow.lua:1354-1360),
  -- z. B. .isOnQuest, .xp, .itemStat. Nur " " heißt „noch nicht geladen“.
  if el.text == nil then return true end
  if el.tag == "target" or el.tag == "mob" or el.tag == "unitscan" then
    return not hasText(el.text)
  end
  return false
end

function Mapping.MapElement(el, deps)
  if type(el) ~= "table" then return nil end
  local text
  if hasText(el.text) then
    text = deps.formatText(el.text)
  else
    text = deps.L.LOADING
  end
  return {
    kind = Mapping.TaskKind(el.tag),
    text = text,
    questId = el.questId,
    -- RestedXP setzt completed=true auf jeder textOnly-Zeile, nur um die Checkbox
    -- auszublenden (GuideWindow.lua:1346-1349). Das sind Anweisungen, nie „erledigt“.
    completed = (el.completed and not el.textOnly) and true or false,
    info = el.textOnly and true or false,
    skipped = el.skip and true or false,
    canToggle = (el.tag == nil and not el.textOnly) and true or false,
    -- Abgabe mit negativer Quest-ID im Guide: optional (functions.lua:1415)
    optional = el.skipIfMissing and true or false,
    hidden = isMarkerOnly(el),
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

local function toNpc(entry, deps)
  local id = tonumber(entry)
  if id then
    local name = deps.npcName and deps.npcName(id) or nil
    return { id = id, name = name }
  end
  return { name = tostring(entry) }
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
  }
  local elements = step.elements or {}
  for i = 1, #elements do
    local el = elements[i]
    if type(el) == "table" then
      if not out.npc then
        local unit = firstUnit(el)
        if unit ~= nil then out.npc = toNpc(unit, deps) end
      end
      if not out.location and el.tag == "goto" and el.zone then
        out.location = { mapID = el.zone, x = el.x, y = el.y }
      end
      local task = Mapping.MapElement(el, deps)
      if task and not task.hidden then
        out.tasks[#out.tasks + 1] = task
      end
    end
  end
  return out
end
