local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Options/AceModel.lua", ns)
  return ns.AceModel
end

-- Spieltest Umlaute: RestedXPs deutsche Optionsnamen („Schriftgroesse“) mit Umlaut anzeigen
local function testUmlautNames()
  _G.GetLocale = function() return "deDE" end
  local ns = {}
  T.loadAddonFile("RestedUI/Umlaut.lua", ns)
  T.loadAddonFile("RestedUI/Options/AceModel.lua", ns)
  local AM = ns.AceModel
  local opt = { type = "toggle", name = "Schriftgroesse", desc = function() return "Fenster fuer Items" end }
  T.eq(AM.Eval({ args = { a = opt } }, { "a" }, opt, "name"), "Schriftgröße")
  T.eq(AM.Eval({ args = { a = opt } }, { "a" }, opt, "desc"), "Fenster für Items")
end

-- Optionstabelle im RestedXP-Stil (SettingsPanel.lua:536-590)
local function makeOptions()
  local profile = { lockFrames = true, groupMode = "a", partner = "x", scale = 1, dungeons = { dm = true } }
  local handler = { calls = 0 }
  function handler:Toggle(info) self.calls = self.calls + 1; return "handled:" .. info[#info] end
  local opts = {
    type = "group", childGroups = "tab",
    get = function(info) return profile[info[#info]] end,
    set = function(info, v) profile[info[#info]] = v end,
    args = {
      generalSettings = {
        type = "group", name = "General", order = 2,
        args = {
          lockFrames = { type = "toggle", name = "Lock", order = 5 },
          header = { type = "header", name = "Head", order = 1 },
          groupMode = { type = "select", name = "Mode", order = 6, values = function() return { a = "A", b = "B" } end,
                        set = function(info, v) profile.groupMode = v; profile.partner = "changed" end },
          partner = { type = "input", name = "Partner", order = 7 },
          secret = { type = "toggle", name = "Secret", hidden = function() return true end },
          broken = { type = "toggle", name = "Broken", hidden = function() error("boom") end },
          noOrder = { type = "toggle", name = "Z" },
          reload = { type = "toggle", name = "Reload", order = 8, confirm = function() return "Reload needed" end },
          scale = { type = "range", name = "Scale", order = 9, min = 0.2, max = 2, step = 0.05,
                    validate = function(_, v) if v > 1.5 then return "too big" end return true end },
          viaHandler = { type = "execute", name = "Do", order = 10, handler = handler, func = "Toggle" },
          dungeons = { type = "multiselect", name = "Dungeons", order = 11, values = { dm = "DM", sm = "SM" },
                       get = function(info, key) return profile.dungeons[key] end,
                       set = function(info, key, state) profile.dungeons[key] = state end },
          custom = { type = "toggle", name = "Custom", dialogControl = "Fancy" },
        },
      },
      lookAndFeel = { type = "group", name = "Look", order = 10, hidden = false, args = {} },
      hiddenTab = { type = "group", name = "Hidden", order = 3, hidden = true, args = {} },
      discord = { type = "execute", name = "Discord", order = 1, func = function() end },
    },
  }
  return opts, profile, handler
end

local function keys(list)
  local t = {}
  for i, c in ipairs(list) do t[i] = c.key end
  return table.concat(t, ",")
end

return {
  ["Optionsnamen und -beschreibungen mit Umlauten (deDE)"] = testUmlautNames,

  ["Kinder sortiert nach order, ohne versteckte und fehlerhafte"] = function()
    local AM = load()
    local opts = makeOptions()
    local kids = AM.Children(opts, { "generalSettings" })
    T.eq(keys(kids), "header,lockFrames,groupMode,partner,reload,scale,viaHandler,dungeons,custom,noOrder")
    T.eq(kids[2].path[1], "generalSettings"); T.eq(kids[2].path[2], "lockFrames")
  end,

  ["Reiter: Gruppen sortiert, versteckte weg"] = function()
    local AM = load()
    local g = AM.Groups(makeOptions())
    T.eq(keys(g), "generalSettings,lookAndFeel")
    T.eq(g[1].name, "General")
  end,

  ["info-Tabelle wie AceConfigDialog"] = function()
    local AM = load()
    local opts = makeOptions()
    local opt = opts.args.generalSettings.args.lockFrames
    local info = AM.Info("RestedXP Guides", opts, { "generalSettings", "lockFrames" }, opt)
    T.eq(info[1], "generalSettings"); T.eq(info[2], "lockFrames"); T.eq(info[#info], "lockFrames")
    T.eq(info[0], "RestedXP Guides"); T.eq(info.appName, "RestedXP Guides")
    T.eq(info.options, opts); T.eq(info.option, opt); T.eq(info.type, "toggle")
    T.eq(info.uiType, "dialog"); T.eq(info.uiName, "RestedUI-1.0")
  end,

  ["get über vererbte Wurzel, Blatt-set überschreibt Wurzel"] = function()
    local AM = load()
    local opts, profile = makeOptions()
    local P = { "generalSettings", "lockFrames" }
    T.eq(AM.Get("app", opts, P, opts.args.generalSettings.args.lockFrames), true)
    T.eq(AM.Set("app", opts, P, opts.args.generalSettings.args.lockFrames, false), "ok")
    T.eq(profile.lockFrames, false)
  end,

  ["Neu lesen nach set zeigt Geschwisterwert"] = function()
    local AM = load()
    local opts, profile = makeOptions()
    local ga = opts.args.generalSettings.args
    AM.Set("app", opts, { "generalSettings", "groupMode" }, ga.groupMode, "b")
    T.eq(profile.groupMode, "b")
    T.eq(AM.Get("app", opts, { "generalSettings", "partner" }, ga.partner), "changed")
  end,

  ["Handler-Methode als String"] = function()
    local AM = load()
    local opts, _, handler = makeOptions()
    local status = AM.Set("app", opts, { "generalSettings", "viaHandler" }, opts.args.generalSettings.args.viaHandler)
    T.eq(status, "ok")
    T.eq(handler.calls, 1)
  end,

  ["confirm verlangt Bestätigung, Commit setzt"] = function()
    local AM = load()
    local opts, profile = makeOptions()
    local o, P = opts.args.generalSettings.args.reload, { "generalSettings", "reload" }
    local status, text = AM.Set("app", opts, P, o, true)
    T.eq(status, "confirm"); T.eq(text, "Reload needed")
    T.eq(profile.reload, nil)
    AM.Commit("app", opts, P, o, true)
    T.eq(profile.reload, true)
  end,

  ["validate verhindert"] = function()
    local AM = load()
    local opts, profile = makeOptions()
    local o, P = opts.args.generalSettings.args.scale, { "generalSettings", "scale" }
    local status, msg = AM.Set("app", opts, P, o, 1.8)
    T.eq(status, "invalid"); T.eq(msg, "too big")
    T.eq(profile.scale, 1)
    T.eq(AM.Set("app", opts, P, o, 1.2), "ok")
    T.eq(profile.scale, 1.2)
  end,

  ["values als Funktion, Mehrfachauswahl mit Schlüssel"] = function()
    local AM = load()
    local opts, profile = makeOptions()
    local ga = opts.args.generalSettings.args
    local vals = AM.Eval(opts, { "generalSettings", "groupMode" }, ga.groupMode, "values")
    T.eq(vals.b, "B")
    T.eq(AM.Get("app", opts, { "generalSettings", "dungeons" }, ga.dungeons, "dm"), true)
    AM.Set("app", opts, { "generalSettings", "dungeons" }, ga.dungeons, "sm", true)
    T.eq(profile.dungeons.sm, true)
  end,

  ["Kind erkennt Typen und dialogControl"] = function()
    local AM = load()
    local ga = makeOptions().args.generalSettings.args
    T.eq(AM.Kind(ga.lockFrames), "toggle")
    T.eq(AM.Kind(ga.scale), "range")
    T.eq(AM.Kind(ga.dungeons), "multiselect")
    T.eq(AM.Kind(ga.custom), "unsupported")
    T.eq(AM.Kind({ type = "weird" }), "unsupported")
  end,

  ["validate wie AceConfigDialog: nil/false ungültig, Wahrheitswert gültig, execute ohne Prüfung"] = function()
    local AM = load()
    local profile = {}
    local opts = { type = "group", get = function(i) return profile[i[#i]] end,
      set = function(i, v) profile[i[#i]] = v end, args = {
        a = { type = "input", name = "A", validate = function() return nil end },
        b = { type = "input", name = "B", validate = function() return 1 end },
        c = { type = "execute", name = "C", func = function() profile.c = true end, validate = function() return false end },
      } }
    T.eq((AM.Set("app", opts, { "a" }, opts.args.a, "x")), "invalid")
    T.eq(AM.Set("app", opts, { "b" }, opts.args.b, "y"), "ok")
    T.eq(profile.b, "y")
    T.eq(AM.Set("app", opts, { "c" }, opts.args.c), "ok")
    T.eq(profile.c, true)
  end,

  ["disabled mit Fehler gilt als gesperrt"] = function()
    local AM = load()
    local opts = { type = "group", args = { x = { type = "toggle", name = "X", disabled = function() error("boom") end },
                                            y = { type = "toggle", name = "Y", disabled = function() return false end } } }
    T.eq(AM.IsDisabled(opts, { "x" }, opts.args.x), true)
    T.eq(AM.IsDisabled(opts, { "y" }, opts.args.y), false)
  end,
}
