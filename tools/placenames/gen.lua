-- Erzeugt RestedUI/Data/PlaceNames.lua: Ortsnamen, die deutsche Guides anders schreiben als der
-- WoW-Forever-Client (z. B. Guide „Süderstade“, Client „Southshore“), je Name die Gebiets-Nummer.
-- Zur Laufzeit liefert C_Map.GetAreaInfo(Nummer) den Namen des Clients – keine festen Namen im Addon.
--
-- Aufruf aus dem Repo-Root (siehe tools/placenames/README.md):
--   luajit tools/placenames/gen.lua <forever.csv> <quelle1.csv> [<quelle2.csv> …] [--list]
-- forever.csv: dotnet run --project tools/placenames; Quellen: wago.tools AreaTable-CSV (deDE).

local args, list = {}, false
for _, a in ipairs(arg) do if a == "--list" then list = true else args[#args + 1] = a end end
assert(#args >= 2, "forever.csv und mindestens eine Quelle angeben")

-- CSV mit Anführungszeichen ("" = ")
local function parseLine(line)
  local out, i, n = {}, 1, #line
  while i <= n + 1 do
    if line:sub(i, i) == '"' then
      local buf, j = {}, i + 1
      while j <= n do
        local c = line:sub(j, j)
        if c == '"' then
          if line:sub(j + 1, j + 1) == '"' then buf[#buf + 1] = '"'; j = j + 2 else j = j + 1; break end
        else buf[#buf + 1] = c; j = j + 1 end
      end
      out[#out + 1] = table.concat(buf)
      i = j + 1
    else
      local j = line:find(",", i, true) or (n + 1)
      out[#out + 1] = line:sub(i, j - 1)
      i = j + 1
    end
  end
  return out
end

local function readNames(path)
  local names, header = {}, nil
  for line in io.lines(path) do
    line = line:gsub("\r$", "")
    local f = parseLine(line)
    if not header then
      header = {}
      for i, h in ipairs(f) do header[h] = i end
      assert(header.ID and header.AreaName_lang, path .. ": Spalten ID/AreaName_lang fehlen")
    else
      local id, name = tonumber(f[header.ID]), f[header.AreaName_lang]
      -- nur die Classic-Welt (Forever): Scherbenwelt/Nordend und spätere Instanzen haben Nummern
      -- wiederverwendet (z. B. 206 = Burg Utgarde in WotLK, Westfall in Forever)
      local cont = header.ContinentID and tonumber(f[header.ContinentID])
      local later = cont and (cont == 530 or cont == 532 or cont == 534 or cont >= 540)
      if id and name and name ~= "" and not later then names[id] = name end
    end
  end
  return names
end

local forever = readNames(args[1])
local valid = {} -- alle Namen, die der Client selbst benutzt
for _, name in pairs(forever) do valid[name] = true end

-- Allerweltswörter, die auch im Fließtext vorkommen (nicht ersetzen)
local STOP = {}
for w in ([[Höhle Mine Gasthaus Bank Turm Hütte Lager Hafen Friedhof Kaserne Taverne Schmiede Ruinen Insel
            See Strand Wald Tal Hof Haus Mühle Brücke Tor Kapelle Kirche Keller Grube Stollen Lichtung]]):gmatch("%S+") do
  STOP[w] = true
end

local map, clash = {}, {}
for s = 2, #args do
  for id, name in pairs(readNames(args[s])) do
    local client = forever[id]
    -- interne Platzhalter des Clients („***On Map Dungeon***“, „… UNUSED“) nie als Ziel
    local junk = client and (client:find("UNUSED", 1, true) or client:find("***", 1, true) or client:find("DELETE", 1, true))
    junk = junk or name:find("UNUSED", 1, true)
    if client and not junk and client ~= name and not valid[name] and not STOP[name] and #name >= 4 then
      local prev = map[name]
      if prev and forever[prev] ~= client then clash[name] = true end
      map[name] = map[name] or id
    end
  end
end
for name in pairs(clash) do map[name] = nil end

local names = {}
for name in pairs(map) do names[#names + 1] = name end
table.sort(names)

if list then
  for _, name in ipairs(names) do print(name .. " -> " .. forever[map[name]] .. " (" .. map[name] .. ")") end
  print(#names .. " Namen, " .. (function() local c = 0 for _ in pairs(clash) do c = c + 1 end return c end)()
    .. " mehrdeutig ausgelassen")
  return
end

local out = assert(io.open("RestedUI/Data/PlaceNames.lua", "wb"))
out:write("local ADDON, ns = ...\n\n")
out:write("-- Ortsnamen deutscher Guides (Schreibweise vor Cataclysm, WotLK), die der Forever-Client anders nennt:\n")
out:write("-- Name → Gebiets-Nummer (AreaTable). Den Client-Namen liefert zur Laufzeit C_Map.GetAreaInfo.\n")
out:write("-- Erzeugt mit tools/placenames (Blizzard-Tabellen AreaTable). Nicht von Hand bearbeiten.\n")
out:write("ns.PlaceNameData = {\n")
for _, name in ipairs(names) do
  out:write(string.format("  [%q] = %d,\n", name, map[name]))
end
out:write("}\n")
out:close()
print("Geschrieben: RestedUI/Data/PlaceNames.lua – " .. #names .. " Namen")
