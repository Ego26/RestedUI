local ADDON, ns = ...

-- Ortsnamen deutscher Guides an den Forever-Client anpassen (Spieltest: Spiel „Southshore“, Guide
-- „Süderstade“). ns.PlaceNameData (Data/PlaceNames.lua, erzeugt mit tools/placenames): Guide-Name →
-- Gebiets-Nummer. Den Namen, den der Client benutzt, liefert C_Map.GetAreaInfo – keine festen Namen.
local PlaceNames = {}
ns.PlaceNames = PlaceNames

local active = type(GetLocale) == "function" and GetLocale() == "deDE"
local names -- Guide-Namen, längste zuerst („Tore von Eisenschmiede“ vor „Eisenschmiede“)
local clientName = {}

local function list()
  if names then return names end
  names = {}
  for name in pairs(ns.PlaceNameData or {}) do names[#names + 1] = name end
  table.sort(names, function(a, b) return #a > #b end)
  return names
end

-- Client-Name zur Nummer; führender Artikel entfällt („durch das Coldridgetal“, nicht „das Das …“)
local function resolve(name)
  local v = clientName[name]
  if v == nil then
    local id = ns.PlaceNameData[name]
    local ok, n = pcall(C_Map.GetAreaInfo, id)
    v = (ok and type(n) == "string" and n ~= "") and n:gsub("^Der ", ""):gsub("^Die ", ""):gsub("^Das ", "") or false
    clientName[name] = v
  end
  return v or nil
end

-- Buchstabe (ASCII oder UTF-8-Byte) → kein Wortrand
local function isLetter(c) return c ~= "" and (c:match("[%w]") ~= nil or c:byte() >= 128) end

-- Wortrand davor: Textanfang, Nicht-Buchstabe oder direkt nach einem Farbcode
local function startsWord(text, s)
  if s == 1 then return true end
  local pre = text:sub(1, s - 1)
  if pre:match("|c%x%x%x%x%x%x%x%x$") or pre:match("|cRXP_%u+_$") then return true end
  return not isLetter(text:sub(s - 1, s - 1))
end

local memo, memoSize = {}, 0

function PlaceNames.Fix(text)
  if not active or type(text) ~= "string" or text == "" or not (C_Map and C_Map.GetAreaInfo) then return text end
  local hit = memo[text]
  if hit then return hit end
  local out = text
  for _, name in ipairs(list()) do
    local from = 1
    while true do
      local s, e = out:find(name, from, true)
      if not s then break end
      local repl = startsWord(out, s) and not isLetter(out:sub(e + 1, e + 1)) and resolve(name)
      if repl then
        out = out:sub(1, s - 1) .. repl .. out:sub(e + 1)
        from = s + #repl
      else
        from = e + 1
      end
    end
  end
  -- kleiner Zwischenspeicher (RestedXP liefert dieselben Texte alle paar Sekunden neu)
  if memoSize > 2000 then memo, memoSize = {}, 0 end
  memo[text], memoSize = out, memoSize + 1
  return out
end
