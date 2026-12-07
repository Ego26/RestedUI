-- Fokusleiste: Kürzen langer Aufgabentexte
local function load()
  local ns = { W = {}, Theme = {}, ViewModel = {} }
  T.loadAddonFile("RestedUI/UI/FocusBar.lua", ns)
  return ns.FocusBar
end

local function validUtf8(s)
  local i, n = 1, #s
  while i <= n do
    local c = s:byte(i)
    local len = c < 0x80 and 1 or c >= 0xF0 and 4 or c >= 0xE0 and 3 or c >= 0xC2 and 2 or nil
    if not len or i + len - 1 > n then return false end
    for k = i + 1, i + len - 1 do
      local b = s:byte(k)
      if b < 0x80 or b > 0xBF then return false end
    end
    i = i + len
  end
  return true
end

return {
  -- Spieltest-Fund: nach Bytes gekürzt zerteilte ein „ü“ an der Schnittstelle (Kästchen)
  ["Kürzen zerteilt keine Umlaute und zählt Zeichen"] = function()
    local FB = load()
    local text = string.rep("a", 46) .. "üüüüüü Ende"
    local out = FB.Shorten(text)
    T.truthy(validUtf8(out), out)
    T.eq(out, string.rep("a", 46) .. "ü...")
    T.eq(FB.Shorten("Kurz und gut"), "Kurz und gut")
    T.eq(FB.Shorten(string.rep("ä", 48)), string.rep("ä", 48), "48 Zeichen passen")
    local col = "|cffff0000" .. string.rep("x", 60) .. "|r"
    T.eq(FB.Shorten(col), col, "mit Farbcodes kürzt WoW selbst")
  end,
}
