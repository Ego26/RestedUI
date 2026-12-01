local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/UI/MinimapButton.lua", ns)
  return ns.MinimapButton
end

return {
  ["Position auf dem Kreis: 0° rechts, 90° oben, 180° links"] = function()
    local MB = load()
    local x, y = MB.Position(0, 80)
    T.near(x, 80); T.near(y, 0)
    x, y = MB.Position(90, 80)
    T.near(x, 0); T.near(y, 80)
    x, y = MB.Position(180, 80)
    T.near(x, -80); T.near(y, 0)
  end,

  ["Winkel aus Mausposition relativ zur Minimap-Mitte"] = function()
    local MB = load()
    T.near(MB.Angle(0, 10), 90)
    T.near(MB.Angle(-10, 0), 180)
  end,
}
