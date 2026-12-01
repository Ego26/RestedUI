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

  ["Lizenz GPL-3.0"] = function()
    T.eq(readToc()["X-License"], "GPL-3.0")
  end,

  ["Kurzbeschreibungen sagen UI"] = function()
    local toc = readToc()
    T.eq(toc["Notes-deDE"], "Modernes UI für RestedXP-Guides")
    T.eq(toc.Notes, "Modern UI for RestedXP guides")
  end,
}
