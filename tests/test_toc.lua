-- TOC-Felder, die das Branding betrifft
local function readToc()
  local f = assert(io.open("RestedUI/RestedUI.toc", "rb"))
  local data = f:read("*a")
  f:close()
  local fields = {}
  for key, value in data:gmatch("##%s*([%w%-]+)%s*:%s*([^\r\n]*)") do
    fields[key] = value
  end
  return fields
end

return {
  ["IconTexture zeigt auf die kleine Fassung S1, und die Datei existiert"] = function()
    local toc = readToc()
    T.eq(toc.IconTexture, "Interface\\AddOns\\RestedUI\\Media\\Textures\\logo-small")
    local f = io.open("RestedUI/Media/Textures/logo-small.tga", "rb")
    T.truthy(f, "logo-small.tga fehlt")
    if f then f:close() end
  end,

  -- /rui testkarte & Co.: nur in der Entwickler-Fassung
  ["Dev-Dateien: am Ende der TOC, vom Release-Build entfernt, sonst nirgends erwähnt"] = function()
    local f = assert(io.open("RestedUI/RestedUI.toc", "rb")); local toc = f:read("*a"); f:close()
    local files, firstDev = {}, nil
    for line in toc:gmatch("[^\r\n]+") do
      if not line:match("^#") and line:match("%S") then
        files[#files + 1] = line
        if line:match("^Dev%p") and not firstDev then firstDev = #files end
      end
    end
    T.truthy(firstDev, "Dev/TestCard.lua fehlt in der TOC")
    for i = firstDev, #files do T.truthy(files[i]:match("^Dev%p"), "nach Dev-Dateien: " .. files[i]) end
    f = assert(io.open(".github/workflows/release.yml", "rb")); local yml = f:read("*a"); f:close()
    T.truthy(yml:find("rm -rf build/RestedUI/Dev", 1, true), "Release löscht RestedUI/Dev nicht")
    T.truthy(yml:find("sed -i '/^Dev[^A-Za-z]/d' build/RestedUI/RestedUI.toc", 1, true), "Release lässt die TOC-Zeile stehen")
    -- keine andere Datei verlässt sich auf die Dev-Datei
    local bs = string.char(92)
    local p = io.popen(package.config:sub(1, 1) == bs and ('dir /b /s "RestedUI' .. bs .. '*.lua" 2>nul')
      or 'find RestedUI -name "*.lua" -type f')
    for path in p:lines() do
      if not path:gsub("\\", "/"):find("RestedUI/Dev/", 1, true) then
        local h = assert(io.open(path, "rb")); local src = h:read("*a"); h:close()
        T.eq(src:lower():find("testkarte", 1, true), nil, path)
        T.eq(src:find("CycleSample", 1, true), nil, path)
      end
    end
    p:close()
  end,

  ["Lizenz GPL-3.0"] = function()
    T.eq(readToc()["X-License"], "GPL-3.0")
  end,

  ["Kurzbeschreibungen sagen UI"] = function()
    local toc = readToc()
    T.eq(toc["Notes-deDE"], "Modernes UI für RestedXP-Guides")
    T.eq(toc.Notes, "Modern UI for RestedXP guides")
  end,
}
