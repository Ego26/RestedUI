-- Sucht Kandidaten für toten Code in RestedUI/ (ohne Libs): Funktionen und Felder, die nirgends benutzt
-- werden, und Texte aus Locale.lua ohne Aufruf. Nur Kandidaten – jeder Fund wird von Hand geprüft
-- (Aufrufe über Zeichenketten, Ereignisnamen, SetScript, zusammengesetzte Textschlüssel).
-- Aufruf aus dem Repo-Root:  luajit tools/deadcode.lua
local windows = package.config:sub(1, 1) == "\\"

local function list(dir)
  local out = {}
  local p = io.popen(windows and ('dir /b /s "' .. dir .. '\\*.lua" 2>nul')
    or ('find "' .. dir .. '" -name "*.lua" -type f 2>/dev/null'))
  for path in p:lines() do
    if not path:find("[/\\]Libs[/\\]") then out[#out + 1] = path end
  end
  p:close()
  table.sort(out)
  return out
end

local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

-- Kommentare und Zeichenketten bleiben drin: Aufrufe per Name (SetScript, Ereignisse) stehen in Strings
local prod, tests = {}, {}
for _, path in ipairs(list("RestedUI")) do prod[#prod + 1] = { path = path, src = read(path) } end
for _, path in ipairs(list("tests")) do tests[#tests + 1] = { path = path, src = read(path) } end

local function count(src, name)
  local n = 0
  for _ in src:gmatch("%f[%w_]" .. name:gsub("%p", "%%%0") .. "%f[^%w_]") do n = n + 1 end
  return n
end
local function countAll(files, name)
  local n = 0
  for _, f in ipairs(files) do n = n + count(f.src, name) end
  return n
end

local findings = {}
local function add(kind, path, line, name, note)
  findings[#findings + 1] = string.format("%-8s %s:%d %s%s", kind, path:gsub("^.-RestedUI[/\\]", "RestedUI/"),
    line, name, note and ("  (" .. note .. ")") or "")
end

for _, f in ipairs(prod) do
  local lineNo = 0
  for line in (f.src .. "\n"):gmatch("([^\n]*)\n") do
    lineNo = lineNo + 1
    -- lokale Funktionen: nur in derselben Datei sichtbar
    local loc = line:match("^%s*local%s+function%s+([%w_]+)") or line:match("^%s*local%s+([%w_]+)%s*=%s*function")
    if loc and count(f.src, loc) <= 1 then add("local", f.path, lineNo, loc) end
    -- Felder/Methoden: function A.B.name / function A:name / A.name = function
    local member = line:match("^%s*function%s+[%w_%.]+[%.:]([%w_]+)%s*%(")
      or line:match("^%s*[%w_]+[%w_%.]*%.([%w_]+)%s*=%s*function")
    -- „deadcode: ok“ in der Zeile: bewusst (z. B. Einstieg für Tests)
    if member and not member:match("^On[A-Z]") and not member:match("^[A-Z_]+$") and not line:find("deadcode: ok", 1, true) then
      local uses = countAll(prod, member) - 1
      if uses <= 0 then
        local inTests = countAll(tests, member)
        add(inTests > 0 and "testonly" or "member", f.path, lineNo, member,
          inTests > 0 and (inTests .. "x in tests") or nil)
      end
    end
  end
end

-- Texte: Schlüssel in Locale.lua, die nirgends sonst stehen (zusammengesetzte Schlüssel: Präfix prüfen)
local locale = read("RestedUI/Locale.lua")
local seen, keys = {}, {}
for key in locale:gmatch("%f[%w_]([A-Z][A-Z0-9_]+)%s*=%s*[\"%[]") do
  if not seen[key] then seen[key] = true; keys[#keys + 1] = key end
end
for _, key in ipairs(keys) do
  do
    local uses = 0
    for _, f in ipairs(prod) do
      if not f.path:find("Locale%.lua$") then uses = uses + count(f.src, key) end
    end
    -- Beschreibungen holt der Options-Renderer als Name .. "_DESC"
    local base = key:match("^(.+)_DESC$")
    if uses == 0 and base and seen[base] then
      for _, f in ipairs(prod) do
        if not f.path:find("Locale%.lua$") then uses = uses + count(f.src, base) end
      end
    end
    if uses == 0 then
      local prefix = key:match("^(.-_)[A-Z0-9]+$")
      local dynamic = false
      while prefix and #prefix > 2 and not dynamic do
        for _, f in ipairs(prod) do
          if not f.path:find("Locale%.lua$") and f.src:find('"' .. prefix:gsub("%p", "%%%0") .. '"%s*%.%.') then
            dynamic = true
          end
        end
        prefix = prefix:sub(1, -2):match("^(.-_)[A-Z0-9]*$")
      end
      if not dynamic then add("text", "RestedUI/Locale.lua", 0, key) end
    end
  end
end

table.sort(findings)
for _, line in ipairs(findings) do print(line) end
print(string.format("%d candidates (%d production files)", #findings, #prod))
