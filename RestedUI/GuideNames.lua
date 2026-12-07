local ADDON, ns = ...

-- Namen im Guide-Text in Spielsprache (Nutzerwunsch). RestedXPs übersetzte Guides lassen Namen in den
-- Farbmarken englisch („Tötet |cRXP_ENEMY_Aged Kodos|r“) oder halb übersetzt („Sacks of Fleisch“).
-- Quellen: NPCs über RestedXPs eigene Namensliste, sonst Questie; Gegenstände über das Spiel (Nummer aus
-- Questie oder der einzige Gegenstand des Schritts); Objekte nur über Questie. Unbekanntes bleibt, wie
-- RestedXP es liefert – lieber englisch als falsch.
local GN = {}
ns.GuideNames = GN

GN.KINDS = { ENEMY = "npc", FRIENDLY = "npc", LOOT = "item", PICK = "object" }

function GN.Active(locale, setting)
  return (setting ~= false and locale ~= nil and locale ~= "enUS" and locale ~= "enGB") and true or false
end

-- Einzahl-Formen eines Guide-Namens („Aged Kodos“ → „Aged Kodo“, „Sacks of Meat“ → „Sack of Meat“)
function GN.Singulars(name)
  local out, seen = {}, { [name] = true }
  local function add(s) if s and s ~= "" and not seen[s] then seen[s] = true; out[#out + 1] = s end end
  local function forms(w)
    local f = {}
    if w:match("ies$") then f[#f + 1] = w:sub(1, -4) .. "y" end
    if w:match("[sxz]es$") or w:match("[cs]hes$") then f[#f + 1] = w:sub(1, -3) end
    if w:match("s$") and not w:match("ss$") then f[#f + 1] = w:sub(1, -2) end
    return f
  end
  local first, rest = name:match("^(%S+)( of .+)$")
  if first then for _, w in ipairs(forms(first)) do add(w .. rest) end end
  for _, w in ipairs(forms(name)) do add(w) end
  return out
end

-- „Primitiv getrocknetes Fleisch: 0/6“ → „Primitiv getrocknetes Fleisch“
function GN.ObjectiveName(text)
  if type(text) ~= "string" then return nil end
  local n = text:match("^(.-):%s*%d+%s*/%s*%d+")
  return (n and n ~= "") and n or nil
end

-- verschiedene Beute-Namen in den Texten eines Schritts
function GN.LootCount(texts)
  local seen, n = {}, 0
  for _, t in ipairs(texts or {}) do
    if type(t) == "string" then
      for name in t:gmatch("|cRXP_LOOT_(.-)|r") do
        if not seen[name] then seen[name] = true; n = n + 1 end
      end
    end
  end
  return n
end

-- Gegenstände eines Schritts in Spielsprache: aus „.collect“ (Nummer → Spiel) und Quest-Zielen der Art
-- Gegenstand (Text des Spiels). incomplete: etwas ist noch nicht geladen / nicht im Questlog → nicht raten.
function GN.StepContext(elements, itemName, objectivesOf)
  local items, seen, texts, incomplete = {}, {}, {}, false
  local function add(n)
    if not n then incomplete = true; return end
    if not seen[n] then seen[n] = true; items[#items + 1] = n end
  end
  for _, el in ipairs(elements or {}) do
    if type(el) == "table" then
      texts[#texts + 1] = el.text
      if el.tag == "collect" and el.id then add(itemName(el.id)) end
      if el.tag == "complete" and el.questId and el.obj and objectivesOf then
        local list = objectivesOf(el.questId)
        local o = type(list) == "table" and list[el.obj] or nil
        if not o then incomplete = true
        elseif o.type == "item" then add(GN.ObjectiveName(o.text)) end
      end
    end
  end
  return { items = items, loot = GN.LootCount(texts), incomplete = incomplete or nil }
end

-- lookup(kind, name) → Name in Spielsprache oder nil; ctx = { items = {…}, loot = n } des Schritts
function GN.Translate(text, lookup, ctx)
  if type(text) ~= "string" or not text:find("|cRXP_", 1, true) then return text end
  return (text:gsub("(|cRXP_(%u+)_)(.-)(|r)", function(pre, tag, name, post)
    local kind = GN.KINDS[tag]
    if not kind then return nil end
    local t = lookup(kind, name)
    if not t then
      for _, s in ipairs(GN.Singulars(name)) do
        t = lookup(kind, s)
        if t then break end
      end
    end
    -- ohne Nachschlagen: der einzige Gegenstand des Schritts, wenn er auch nur einen Beute-Namen hat
    if not t and kind == "item" and ctx and not ctx.incomplete and ctx.loot == 1 and ctx.items and #ctx.items == 1 then
      t = ctx.items[1]
    end
    if t and t ~= name then return pre .. t .. post end
    return nil
  end))
end

-- Spiel ----------------------------------------------------------------------------------------

local memo = {}

local function itemName(id)
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, n = pcall(get or function() end, id)
  if ok and type(n) == "string" and n ~= "" then return n end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  return nil
end
GN.ItemName = itemName

-- Name in Spielsprache; final = Ergebnis darf gemerkt werden (Questie-Verzeichnis fertig oder fehlt)
local ENTITY = { npc = "Npc", item = "Item", object = "Object" }
local function lookupGame(kind, name)
  if kind == "npc" and ns.Adapter and ns.Adapter.CreatureName then
    local c = ns.Adapter:CreatureName(name)
    if c and c ~= name then return c, true end
  end
  local Q = ns.QuestieData
  if not (Q and Q.IsAvailable and Q:IsAvailable() and Q.IdByName) then return nil, true end
  local id, ready = Q:IdByName(ENTITY[kind], name)
  if not id then return nil, ready end
  if kind == "item" then
    local n = itemName(id)
    if n then return n, true end
    return nil, false -- Spiel lädt den Gegenstand noch
  end
  local n = Q:LocalName(ENTITY[kind], id)
  return (n and n ~= name) and n or nil, true
end

function GN.Lookup(kind, name)
  local key = kind .. ":" .. name
  local v = memo[key]
  if v ~= nil then return v or nil end
  local t, final = lookupGame(kind, name)
  if final then memo[key] = t or false end
  return t
end

function GN.Reset() memo = {} end

function GN.Fix(text, ctx)
  local setting = ns.db and ns.db.window and ns.db.window.gameNames
  if not GN.Active(GetLocale and GetLocale() or nil, setting) then return text end
  return GN.Translate(text, GN.Lookup, ctx)
end
