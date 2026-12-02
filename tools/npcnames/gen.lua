-- Erzeugt RestedUI/Data/NpcNames.lua: NPC-Namen, wie der deutsche Guide sie schreibt (übersetzt,
-- englisch, Mehrzahl …), → englischer Grundname (wie in .mob/.target). Zur Laufzeit ersetzt RestedUI
-- sie durch den Namen, den das Spiel nennt (aus Questzielen und gesehenen NPCs).
--
-- Aufruf aus dem Repo-Root:
--   luajit tools/npcnames/gen.lua <englischer Guide> <deutscher Guide> [--list]
-- Beide Dateien sind gleich aufgebaut (Guide → Schritt → Zeile); verglichen wird nur, wo die Anzahl
-- passt, und nur Namen in |cRXP_ENEMY_…|r bzw. |cRXP_FRIENDLY_…|r.

local args, list = {}, false
for _, a in ipairs(arg) do if a == "--list" then list = true else args[#args + 1] = a end end
assert(#args == 2, "englischen und deutschen Guide angeben")

local function readGuides(path)
  local f = assert(io.open(path, "rb")); local c = f:read("*a"); f:close()
  c = c:gsub("\r\n", "\n")
  local guides = {}
  for body in c:gmatch("RegisterGuide%(%[%[(.-)%]%]") do
    local g = { name = body:match("\n#name ([^\n]+)") or "?", steps = {} }
    local cur = nil
    for line in (body .. "\n"):gmatch("([^\n]*)\n") do
      if line:match("^%s*step%s*$") or line:match("^%s*step%s*<<") then
        cur = {}
        g.steps[#g.steps + 1] = cur
      elseif cur then
        cur[#cur + 1] = line
      end
    end
    guides[#guides + 1] = g
  end
  return guides
end

-- NPC-Namen einer Zeile in Reihenfolge: { kind, name }
local function namesIn(line)
  local out = {}
  for kind, name in line:gmatch("|cRXP_(%u+)_(.-)|r") do
    if kind == "ENEMY" or kind == "FRIENDLY" then out[#out + 1] = { kind = kind, name = name } end
  end
  return out
end

-- Grundnamen aus .mob/.target/.unitscan des englischen Guides (Einzahl, wie im Spiel)
local function unitNames(guides)
  local set = {}
  for _, g in ipairs(guides) do
    for _, s in ipairs(g.steps) do
      for _, line in ipairs(s) do
        local cmd, rest = line:match("^%s*%.(%a+)%s+(.+)$")
        if cmd == "mob" or cmd == "target" or cmd == "unitscan" then
          for part in rest:gmatch("[^,]+") do
            local n = part:gsub("^%s*%+?", ""):gsub("%s*>>.*$", ""):gsub("::%d+$", ""):gsub("%s+$", "")
            if n ~= "" then set[n] = true end
          end
        end
      end
    end
  end
  return set
end

local function canonical(name, set)
  if set[name] then return name end
  for _, rule in ipairs({ { "ies$", "y" }, { "es$", "" }, { "s$", "" } }) do
    local s = name:gsub(rule[1], rule[2])
    if s ~= name and set[s] then return s end
  end
  return nil
end

local en, de = readGuides(args[1]), readGuides(args[2])
local set = unitNames(en)
local map, clash, pairsSeen, skipped = {}, {}, 0, 0
assert(#en == #de, "verschieden viele Guides: " .. #en .. " / " .. #de)
for gi, ge in ipairs(en) do
  local gd = de[gi]
  if ge.name ~= gd.name or #ge.steps ~= #gd.steps then
    skipped = skipped + 1
  else
    for si, se in ipairs(ge.steps) do
      local sd = gd.steps[si]
      if #se == #sd then
        for li, le in ipairs(se) do
          local ne, nd = namesIn(le), namesIn(sd[li])
          if #ne > 0 and #ne == #nd then
            -- Die Übersetzung kann die Reihenfolge vertauschen („A und B“ → „B und A“): mehrere Namen
            -- derselben Art in einer Zeile nur, wenn der Name unübersetzt gleich geblieben ist
            local perKind = {}
            for _, n in ipairs(ne) do perKind[n.kind] = (perKind[n.kind] or 0) + 1 end
            for k = 1, #ne do
              local safe = perKind[ne[k].kind] == 1 or ne[k].name == nd[k].name
              if safe and ne[k].kind == nd[k].kind then
                local c = canonical(ne[k].name, set)
                if c then
                  pairsSeen = pairsSeen + 1
                  local v = nd[k].name
                  if map[v] and map[v] ~= c then clash[v] = true end
                  map[v] = map[v] or c
                end
              end
            end
          end
        end
      end
    end
  end
end
for v in pairs(clash) do map[v] = nil end

local names = {}
for v in pairs(map) do names[#names + 1] = v end
table.sort(names)
local nclash = 0
for _ in pairs(clash) do nclash = nclash + 1 end

if list then
  for _, v in ipairs(names) do print(v .. " -> " .. map[v]) end
  print(#names .. " Schreibweisen, " .. pairsSeen .. " Paare, " .. nclash .. " mehrdeutig, " .. skipped .. " Guides übersprungen")
  return
end

local out = assert(io.open("RestedUI/Data/NpcNames.lua", "wb"))
out:write("local ADDON, ns = ...\n\n")
out:write("-- NPC-Namen, wie deutsche Guides sie schreiben → englischer Grundname (wie in .mob/.target).\n")
out:write("-- Den Namen des Spiels lernt RestedUI zur Laufzeit (Questziele, gesehene NPCs).\n")
out:write("-- Erzeugt mit tools/npcnames aus dem englischen und deutschen Guide. Nicht von Hand bearbeiten.\n")
out:write("ns.NpcNameVariants = {\n")
for _, v in ipairs(names) do out:write(string.format("  [%q] = %q,\n", v, map[v])) end
out:write("}\n")
out:close()
print("Geschrieben: RestedUI/Data/NpcNames.lua – " .. #names .. " Schreibweisen")
