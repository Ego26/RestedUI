-- Pfeil aus, Weg auf der Karte an: die Navigation rechnet weiter (für die Kartenlinie), der Pfeil bleibt versteckt.
-- Nutzer: „wer den Pfeil abschalten will, möchte beide Pfeile deaktivieren (RestedXP und RestedUI)“.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/UI/Arrow.lua", ns)
  ns.db = ns.ApplyDefaults({}, ns.DEFAULTS)
  return ns
end

local function stub(rec)
  return setmetatable({}, { __index = function(_, k)
    if k == "Hide" then return function() rec.hidden = true; rec.shown = false end end
    if k == "Show" then return function() rec.shown = true; rec.hidden = false end end
    return function() end
  end })
end

local function run(setup)
  local ns = load()
  local rec, computed = {}, 0
  local f = stub(rec)
  rawset(f, "tex", stub({})); rawset(f, "stone", stub({}))
  rawset(f, "hint", stub({})); rawset(f, "info", stub({}))
  ns.Arrow.frame = f
  ns.Navigator = { deps = {}, Compute = function()
    computed = computed + 1
    return { status = "ok", point = { wx = 1, wy = 1, instance = 0 }, dist = 10 }
  end }
  setup(ns)
  local oldTime = _G.GetTime
  _G.GetTime = function() return 0 end
  pcall(ns.Arrow.Update, ns.Arrow)
  _G.GetTime = oldTime
  return rec, computed
end

return {
  ["Pfeil aus, Weg an: Navigation rechnet, Pfeil versteckt"] = function()
    local rec, computed = run(function(ns) ns.db.nav.arrow = false end)
    T.eq(computed, 1, "Kartenlinie braucht die Route")
    T.eq(rec.hidden, true)
    T.truthy(not rec.shown, "Pfeil nicht gezeigt")
  end,

  ["Pfeil und Weg aus: nichts rechnen, Pfeil versteckt"] = function()
    local rec, computed = run(function(ns) ns.db.nav.arrow = false; ns.db.nav.mapLine = false end)
    T.eq(computed, 0)
    T.eq(rec.hidden, true)
  end,

  -- CurseForge-Wunsch: Farbe des Pfeils wählen. Nur der Fußweg; Grün am Ziel trägt eine Bedeutung und bleibt
  ["gewählte Pfeilfarbe auf dem Weg, Grün am Ziel bleibt"] = function()
    local function color(choice, arrived)
      local ns = load()
      T.loadAddonFile("RestedUI/Theme.lua", ns)
      T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
      T.loadAddonFile("RestedUI/UI/Arrow.lua", ns)
      ns.db.nav.arrowColor = choice
      local got
      local tex = setmetatable({}, { __index = function(_, k)
        if k == "SetVertexColor" then return function(_, r, g, b) got = { r, g, b } end end
        return function() end
      end })
      local f = stub({})
      rawset(f, "tex", tex); rawset(f, "stone", stub({})); rawset(f, "hint", stub({})); rawset(f, "info", stub({}))
      ns.Arrow.frame = f
      -- Ziel-Zeile und Hinweise lesen Schritte; hier geht es nur um die Farbe
      ns.Arrow.UpdateGoal, ns.Arrow.UpdatePill, ns.Arrow.ShowStone = function() end, function() end, function() end
      ns.Navigator = { deps = {}, Compute = function()
        return { status = "ok", point = { wx = 1, wy = 1, instance = 0 }, dist = 10, arrived = arrived }
      end }
      local oldTime = _G.GetTime
      _G.GetTime = function() return 0 end
      local ok, err = pcall(ns.Arrow.Update, ns.Arrow)
      _G.GetTime = oldTime
      T.truthy(ok, tostring(err))
      return got, ns.Theme
    end
    -- frei gewählt (Farbwähler, „rrggbb“)
    local got, Theme = color("ff5722", false)
    T.eq(got[1], 1); T.near(got[2], 0x57 / 255, 1e-9); T.near(got[3], 0x22 / 255, 1e-9)
    got = color("ff5722", true)
    local r, g, b = Theme.RGBA("turnin")
    T.eq(got[1], r, "am Ziel grün"); T.eq(got[2], g)
    got = color("unbekannt", false)
    r, g, b = Theme.RGBA("gold")
    T.eq(got[1], r, "unbekannte Wahl: Gold"); T.eq(got[3], b)
  end,

  ["Pfeil an: Pfeil sichtbar"] = function()
    local rec, computed = run(function() end)
    T.eq(computed, 1)
    T.eq(rec.shown, true)
  end,
}
