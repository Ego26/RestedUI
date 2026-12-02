-- Syntaxprüfung aller .lua-Dateien in RestedUI/, tests/ und tools/.
-- Aufruf aus dem Repo-Root:  luajit tools/check.lua
local errors, count = 0, 0
for _, dir in ipairs({ "RestedUI", "tests", "tools" }) do
  -- Windows (lokal) oder Linux (GitHub Action)
  local windows = package.config:sub(1, 1) == "\\"
  local p = io.popen(windows and ('dir /b /s "' .. dir .. '\\*.lua" 2>nul')
    or ('find "' .. dir .. '" -name "*.lua" -type f 2>/dev/null'))
  if p then
    for path in p:lines() do
      count = count + 1
      local f, err = loadfile(path)
      if not f then
        errors = errors + 1
        print("SYNTAX " .. err)
      end
    end
    p:close()
  end
end
print(string.format("%d files checked, %d syntax errors", count, errors))
if errors > 0 or count == 0 then os.exit(1) end
