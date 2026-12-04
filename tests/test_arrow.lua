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

  ["Pfeil an: Pfeil sichtbar"] = function()
    local rec, computed = run(function() end)
    T.eq(computed, 1)
    T.eq(rec.shown, true)
  end,
}
