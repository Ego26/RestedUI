local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/UI/History.lua", ns)
  return ns.History
end

return {
  ["Record ignoriert Wiederholung"] = function()
    local H, list = load(), {}
    H.Record(list, 3); H.Record(list, 3); H.Record(list, 4)
    T.eq(table.concat(list, ","), "3,4")
  end,

  ["Record kürzt auf max"] = function()
    local H, list = load(), {}
    for i = 1, 5 do H.Record(list, i, 3) end
    T.eq(table.concat(list, ","), "3,4,5")
  end,

  ["Back überspringt aktuellen Schritt"] = function()
    local H = load()
    T.eq(H.Back({ 3, 4, 6 }, nil, 6), 2)
    T.eq(H.Back({ 3, 4, 6 }, 2, 6), 1)
  end,

  ["Back am Anfang nil"] = function()
    local H = load()
    T.eq(H.Back({ 3, 4, 6 }, 1, 6), nil)
    T.eq(H.Back({ 6 }, nil, 6), nil)
    T.eq(H.Back({}, nil, 6), nil)
  end,

  ["Forward bis Ende liefert nil"] = function()
    local H = load()
    T.eq(H.Forward({ 3, 4, 6 }, 1, 6), 2)
    T.eq(H.Forward({ 3, 4, 6 }, 2, 6), nil, "nur noch der aktuelle Schritt übrig")
  end,

  ["veralteter Cursor nach Guide-Wechsel liefert nur echte Einträge"] = function()
    local H = load()
    -- Cursor 5 aus altem Guide, neue Liste hat nur 2 Einträge
    T.eq(H.Back({ 7, 9 }, 5, 9), 1)
    T.eq(H.Forward({ 7, 9 }, 5, 9), nil)
    T.eq(H.Back({}, 3, 9), nil)
  end,
}
