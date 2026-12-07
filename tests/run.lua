-- Mini-Testrunner für RestedUI (LuaJIT / Lua 5.1).
-- Aufruf aus dem Repo-Root:  luajit tests/run.lua [filter]
-- Jede tests/test_*.lua gibt eine Tabelle { ["name"] = function() ... end } zurück.

local filter = arg and arg[1]

T = {}

local function fmtv(v)
  if type(v) == "string" then return string.format("%q", v) end
  return tostring(v)
end

function T.eq(a, b, msg)
  if a ~= b then
    error((msg and (msg .. ": ") or "") .. "expected " .. fmtv(b) .. ", got " .. fmtv(a), 2)
  end
end

function T.truthy(v, msg)
  if not v then error((msg or "expected truthy value") .. ", got " .. fmtv(v), 2) end
end

function T.near(a, b, eps, msg)
  eps = eps or 1e-6
  if type(a) ~= "number" or math.abs(a - b) > eps then
    error((msg and (msg .. ": ") or "") .. "expected ~" .. fmtv(b) .. ", got " .. fmtv(a), 2)
  end
end

-- Lädt eine Addon-Datei so, wie WoW es tut: mit (addonName, namespace) als Vararg.
function T.loadAddonFile(relPath, ns)
  -- Text.lua lädt im Spiel vor allen anderen Dateien (TOC): hier ebenso, wenn ein Test einzeln lädt
  if not ns.Text and relPath ~= "RestedUI/Text.lua" then T.loadAddonFile("RestedUI/Text.lua", ns) end
  local chunk, err = loadfile(relPath)
  if not chunk then error(err, 2) end
  chunk("RestedUI", ns)
  return ns
end

local function listTests()
  local files = {}
  -- Windows (lokal) oder Linux (GitHub Action)
  local windows = package.config:sub(1, 1) == "\\"
  local p = io.popen(windows and 'dir /b "tests\\test_*.lua" 2>nul' or 'ls tests/ 2>/dev/null')
  if p then
    for line in p:lines() do
      if line:match("^test_.*%.lua$") then files[#files + 1] = "tests/" .. line end
    end
    p:close()
  end
  table.sort(files)
  return files
end

local passed, failed = 0, 0
for _, file in ipairs(listTests()) do
  local chunk, err = loadfile(file)
  if not chunk then
    failed = failed + 1
    print("LOAD FAIL " .. file .. ": " .. tostring(err))
  else
    local ok, suite = pcall(chunk)
    if not ok then
      failed = failed + 1
      print("LOAD FAIL " .. file .. ": " .. tostring(suite))
    else
      local names = {}
      for name in pairs(suite) do names[#names + 1] = name end
      table.sort(names)
      for _, name in ipairs(names) do
        local full = file .. " :: " .. name
        if not filter or full:find(filter, 1, true) then
          -- Jeder Test startet mit sauberen Globals, die Tests evtl. setzen.
          _G.GetLocale = nil
          local okT, e = pcall(suite[name])
          if okT then
            passed = passed + 1
          else
            failed = failed + 1
            print("FAIL " .. full .. "\n     " .. tostring(e))
          end
        end
      end
    end
  end
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
-- keine Tests gefunden zählt als Fehler (sonst wäre ein kaputter Dateiaufruf still grün)
if passed == 0 and not filter then print("no tests found"); os.exit(1) end
