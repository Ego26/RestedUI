-- Profile wie bei RestedXP (AceDB): Einstellungen je Profil („Standard“ gemeinsam oder je Charakter),
-- Gelerntes (NPCs) für alle. Bisherige Einstellungen wandern beim ersten Start ins Profil „Standard“.
local function load(libs)
  local ns = {}
  _G.LibStub = function(name) return libs and libs[name] end
  _G.GetLocale = function() return "deDE" end
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Profiles.lua", ns)
  return ns
end

local function teardown() _G.LibStub, _G.RestedUIDB = nil, nil end

return {
  -- Neuer Aufbau (Jetzt / Nebenbei / Danach): Nebenbei gehört unter den Schritt. Bestehende Profile
  -- standen auf „oben“ (alter Standard) – einmalig umstellen, ausdrücklich „unten“ bleibt
  ["Nebenbei einmalig nach unten: true → Standard, false bleibt, nur einmal"] = function()
    local ns = load()
    local A, B, C = { window = { sideTop = true } }, { window = { sideTop = false } }, {}
    local sv = { profiles = { A = A, B = B, C = C }, global = {} }
    T.eq(ns.Profiles.SideBelowOnce(sv), true)
    T.eq(A.window.sideTop, nil, "fällt auf den neuen Standard (unten)")
    T.eq(B.window.sideTop, false)
    T.eq(sv.global.sideBelow, true)
    A.window.sideTop = true
    T.eq(ns.Profiles.SideBelowOnce(sv), false, "nur einmal")
    T.eq(A.window.sideTop, true, "später wieder eingeschaltet: bleibt")
    local fresh = {}
    T.eq(ns.Profiles.SideBelowOnce(fresh), true)
    T.eq(fresh.global.sideBelow, true)
    T.eq(ns.Profiles.SideBelowOnce(nil), false)
    teardown()
  end,

  ["Nebenbei steht standardmäßig unten"] = function()
    local ns = load()
    T.eq(ns.DEFAULTS.window.sideTop, false)
    teardown()
  end,

  ["Migrate: alte Einstellungen → Profil Standard, Gelerntes → global"] = function()
    local ns = load()
    local sv = { window = { scale = 1.2 }, nav = { arrow = false }, showRXPWindow = true,
                 npcs = { ["Gastwirt Anderson"] = { id = 2352 } }, failNoticeForVersion = "v1" }
    T.eq(ns.Profiles.Migrate(sv), true)
    -- AceDBs eingebautes Standardprofil heißt intern „Default“ (deutsch angezeigt als „Standard“)
    T.eq(sv.profiles.Default.window.scale, 1.2)
    T.eq(sv.profiles.Default.nav.arrow, false)
    T.eq(sv.profiles.Default.showRXPWindow, true)
    T.eq(sv.global.npcs["Gastwirt Anderson"].id, 2352)
    T.eq(sv.global.failNoticeForVersion, "v1")
    T.eq(sv.window, nil); T.eq(sv.npcs, nil)
    T.eq(ns.Profiles.Migrate(sv), false, "zweites Mal nichts")
    T.eq(ns.Profiles.Migrate({}), false, "neu: nichts zu übernehmen")
    teardown()
  end,

  -- Spieltest: zwei „Standard“ in der Liste – eigenes „Standard“ neben AceDBs „Default“ (deutsch
  -- „Standard“). Das eigene wandert ins eingebaute; Charaktere, die es nutzten, gleich mit
  ["Migrate: eigenes Profil „Standard“ → AceDBs „Default“"] = function()
    local ns = load()
    local sv = { profiles = { Standard = { window = { scale = 1.4 } }, Rogue = {} },
                 profileKeys = { ["Ego - Twosix"] = "Standard", ["Alt - Twosix"] = "Rogue" } }
    T.eq(ns.Profiles.Migrate(sv), true)
    T.eq(sv.profiles.Default.window.scale, 1.4)
    T.eq(sv.profiles.Standard, nil)
    T.eq(sv.profileKeys["Ego - Twosix"], "Default")
    T.eq(sv.profileKeys["Alt - Twosix"], "Rogue")
    local both = { profiles = { Standard = { a = 1 }, Default = { b = 2 } } }
    ns.Profiles.Migrate(both)
    T.eq(both.profiles.Default.b, 2, "vorhandenes Default bleibt")
    teardown()
  end,

  -- Nutzer-Kommentar (cralor): Einstellungen sollten für alle Charaktere gelten. RestedUI hat eigene
  -- Profile, unabhängig von RestedXP; einmalig wandern die Einstellungen des eingeloggten Charakters ins
  -- Profil „Standard“, alle Charaktere nutzen es. Alte Profile bleiben in der Liste.
  ["MakeOwn: aktuelles Profil → Standard, alle Charaktere auf Standard, nur einmal"] = function()
    local ns = load()
    local calls = {}
    local obj = { current = "Ego - Twosix", profiles = { Default = {}, ["Ego - Twosix"] = {}, ["Alt - Twosix"] = {} },
                  sv = { profileKeys = { ["Ego - Twosix"] = "Ego - Twosix", ["Alt - Twosix"] = "Alt - Twosix" } } }
    function obj:GetCurrentProfile() return self.current end
    function obj:SetProfile(n) calls[#calls + 1] = "set:" .. n; self.current = n end
    function obj:CopyProfile(n, silent) calls[#calls + 1] = "copy:" .. n .. ":" .. tostring(silent) end
    local g = {}
    T.eq(ns.Profiles.MakeOwn(obj, g), true)
    T.eq(table.concat(calls, ","), "set:Default,copy:Ego - Twosix:true")
    T.eq(obj.sv.profileKeys["Ego - Twosix"], "Default"); T.eq(obj.sv.profileKeys["Alt - Twosix"], "Default")
    T.truthy(obj.profiles["Alt - Twosix"], "alte Profile bleiben")
    T.eq(g.ownProfiles, true)
    calls = {}
    obj.current = "Alt - Twosix"
    T.eq(ns.Profiles.MakeOwn(obj, g), false, "zweites Mal nichts")
    T.eq(#calls, 0)
    teardown()
  end,

  ["MakeOwn: schon auf Standard → nichts kopieren, nur merken"] = function()
    local ns = load()
    local calls = {}
    local obj = { current = "Default", profiles = { Default = {} }, sv = { profileKeys = { ["Ego - Twosix"] = "Default" } } }
    function obj:GetCurrentProfile() return self.current end
    function obj:SetProfile(n) calls[#calls + 1] = "set:" .. n end
    function obj:CopyProfile(n) calls[#calls + 1] = "copy:" .. n end
    local g = {}
    T.eq(ns.Profiles.MakeOwn(obj, g), true)
    T.eq(#calls, 0); T.eq(g.ownProfiles, true)
    teardown()
  end,

  -- Nutzerwunsch: neuer Charakter → Karte „Neuer Charakter“ mit [Behalten] [Eigenes Profil]; sie bleibt,
  -- bis man sich entscheidet (Spieltest: nach 20 Sekunden weg „bringt nichts“)
  ["Neuer Charakter: Karte bleibt bis zur Entscheidung, bekannte Charaktere nie"] = function()
    local ns = load()
    local P = ns.Profiles
    local cdb = {}
    P.MarkFresh(cdb, true)
    T.eq(P.CharHintState(cdb, true), "pending")
    T.eq(P.CharHintState(cdb, false), nil, "Schalter aus")
    P.MarkFresh(cdb, false)
    T.eq(P.CharHintState(cdb, true), "pending", "nach /reload noch da, bis entschieden")
    P.CharHintDone(cdb)
    T.eq(P.CharHintState(cdb, true), nil, "Behalten")
    local known = {}
    P.MarkFresh(known, false)
    T.eq(P.CharHintState(known, true), nil, "Charakter kannte RestedUI schon")
    teardown()
  end,

  ["Neuer Charakter: nach „Eigenes Profil“ Bestätigung, bis OK"] = function()
    local ns = load()
    local P = ns.Profiles
    local cdb = {}
    P.MarkFresh(cdb, true)
    P.CharHintCreated(cdb)
    T.eq(P.CharHintState(cdb, true), "created")
    P.CharHintDone(cdb)
    T.eq(P.CharHintState(cdb, true), nil)
    teardown()
  end,

  ["Eigenes Profil für diesen Charakter: übernimmt die aktuellen Einstellungen"] = function()
    local ns = load()
    local calls = {}
    local obj = { current = "Default", keys = { char = "Neu - Twosix" } }
    function obj:GetCurrentProfile() return self.current end
    function obj:SetProfile(n) calls[#calls + 1] = "set:" .. n; self.current = n end
    function obj:CopyProfile(n, silent) calls[#calls + 1] = "copy:" .. n .. ":" .. tostring(silent) end
    T.eq(ns.Profiles.MakeCharProfile(obj), "Neu - Twosix")
    T.eq(table.concat(calls, ","), "set:Neu - Twosix,copy:Default:true")
    calls = {}
    T.eq(ns.Profiles.MakeCharProfile(obj), nil, "hat schon eins")
    T.eq(#calls, 0)
    T.eq(ns.Profiles.MakeCharProfile(nil), nil)
    T.eq(ns.Profiles.DisplayName("Default"), "Standard")
    T.eq(ns.Profiles.DisplayName("Neu - Twosix"), "Neu - Twosix")
    teardown()
  end,

  -- Spieltest: Profilseite hatte zu viel Text (lange Erklärungen der Bibliothek)
  ["Profilseite schlank: nur unser kurzer Satz, Bedienelemente, Zurücksetzen zuletzt"] = function()
    local ns = load()
    local src = { type = "group", name = "Profile", args = {
      desc = { type = "description", order = 1, name = "lang" },
      descreset = { type = "description", order = 2, name = "lang" },
      reset = { type = "execute", order = 3, name = "Profil zurücksetzen" },
      current = { type = "description", order = 4, name = "Aktuelles Profil: X" },
      choosedesc = { type = "description", order = 5, name = "lang" },
      new = { type = "input", order = 6 }, choose = { type = "select", order = 7 },
      copydesc = { type = "description", order = 8, name = "lang" }, copyfrom = { type = "select", order = 9 },
      deldesc = { type = "description", order = 10, name = "lang" }, delete = { type = "select", order = 11 },
    } }
    local t = ns.Profiles.LeanOptions(src, "kurz")
    local keys = {}
    for k in pairs(t.args) do keys[#keys + 1] = k end
    table.sort(keys)
    T.eq(table.concat(keys, ","), "choose,copyfrom,current,delete,intro,new,reset")
    T.eq(t.args.intro.name, "kurz"); T.truthy(t.args.intro.order < t.args.current.order)
    T.truthy(t.args.reset.order > t.args.delete.order, "Zurücksetzen unten")
    T.eq(src.args.reset.order, 3, "Original unverändert"); T.truthy(src.args.desc)
    T.eq(t.name, "Profile")
    teardown()
  end,

  ["OptionsTable: eigene Profilseite aus AceDBOptions (RestedXPs Bibliothek)"] = function()
    local got
    local ns = load({ ["AceDBOptions-3.0"] = { GetOptionsTable = function(_, db) got = db; return { type = "group", args = {} } end } })
    T.eq(ns.Profiles.OptionsTable(), nil, "ohne Profil-Datenbank nichts")
    ns.Profiles.dbObj = {}
    T.truthy(ns.Profiles.OptionsTable()); T.eq(got, ns.Profiles.dbObj)
    teardown()
  end,

  ["Init ohne AceDB: Profil Standard mit Standardwerten, global mit NPCs"] = function()
    local ns = load()
    _G.RestedUIDB = { window = { scale = 1.3 } }
    ns.Profiles.Init()
    T.eq(ns.db.window.scale, 1.3, "übernommen")
    T.eq(ns.db.window.fontSize, "normal", "Standardwert ergänzt")
    T.eq(ns.db, _G.RestedUIDB.profiles.Default)
    T.eq(type(ns.gdb.npcs), "table")
    teardown()
  end,

  -- Review Focus 3: Profilwechsel auf ein anderes Aussehen → Reload-Dialog statt halb umgefärbter Oberfläche
  ["Profilwechsel auf anderes Aussehen fragt nach Reload"] = function()
    local ns = load()
    local shown = {}
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = function(name, text) shown[#shown + 1] = { name, text } end
    ns.Theme = { Skin = function() return "modern" end }
    ns.Profiles.dbObj = { profile = { window = { skin = "modern" } } }
    ns.Profiles:OnProfileChanged()
    T.eq(#shown, 0, "gleiches Aussehen: kein Dialog")
    ns.Profiles.dbObj = { profile = { window = { skin = "blizzard" } } }
    ns.Profiles:OnProfileChanged()
    T.eq(#shown, 1); T.eq(shown[1][1], "RESTEDUI_RELOAD"); T.eq(shown[1][2], ns.L.SKIN_RELOAD)
    _G.StaticPopupDialogs, _G.StaticPopup_Show = nil, nil
    teardown()
  end,

  -- Review #1: „Eigenes Profil“ = SetProfile (Standardwerte, modern) und gleich danach CopyProfile
  -- (wieder blizzard) → der Dialog vom ersten Schritt muss wieder zugehen
  ["Eigenes Profil im Blizzard-Look: kein falscher Reload-Dialog"] = function()
    local ns = load()
    local open = {}
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = function(name) open[name] = true end
    _G.StaticPopup_Hide = function(name) open[name] = nil end
    ns.Theme = { Skin = function() return "blizzard" end }
    ns.Profiles.dbObj = { profile = { window = { skin = "modern" } } }
    ns.Profiles:OnProfileChanged() -- SetProfile auf das neue, leere Profil
    T.truthy(open.RESTEDUI_RELOAD)
    ns.Profiles.dbObj = { profile = { window = { skin = "blizzard" } } }
    ns.Profiles:OnProfileCopied() -- CopyProfile übernimmt den Blizzard-Look
    T.eq(open.RESTEDUI_RELOAD, nil, "Dialog wieder zu")
    _G.StaticPopupDialogs, _G.StaticPopup_Show, _G.StaticPopup_Hide = nil, nil, nil
    teardown()
  end,

  ["Init mit AceDB: Standardprofil „Standard“, Profilwechsel setzt ns.db um"] = function()
    local created, callbacks = nil, {}
    local db = { profile = { window = {} }, global = { npcs = {} } }
    function db:GetCurrentProfile() return "Default" end
    -- wie CallbackHandler-1.0: Punkt-Aufruf db.RegisterCallback(ziel, "Ereignis", "Methode")
    -- (Spieltest: Doppelpunkt-Aufruf verschob die Argumente → „'eventname' - string expected“)
    db.RegisterCallback = function(target, event, method)
      assert(type(event) == "string", "Usage: RegisterCallback(eventname, method[, arg]): 'eventname' - string expected.")
      assert(target ~= db, "Ziel darf nicht die Datenbank sein")
      callbacks[event] = function() target[method](target) end
    end
    local AceDB = { New = function(_, name, defaults, defaultProfile)
      created = { name = name, defaults = defaults, defaultProfile = defaultProfile }
      return db
    end }
    local ns = load({ ["AceDB-3.0"] = AceDB })
    _G.RestedUIDB = {}
    -- Spieltest: nach dem Wechsel stimmten Deckkraft usw. nicht → alles sofort neu anwenden
    local applied = {}
    local function rec(name) return function() applied[#applied + 1] = name end end
    ns.GuideWindow = { frame = {}, ApplyPosition = rec("gwPos"), ApplyScale = rec("gwScale"),
                       ApplyAppearance = rec("gwLook"), RebuildSettings = rec("popover") }
    ns.FocusBar = { SetEnabled = rec("focus") }
    ns.Arrow = { ApplyScale = rec("arrowScale"), ApplyPosition = rec("arrowPos") }
    ns.MinimapButton = { Place = rec("minimap") }
    ns.SetRXPWindowShown = rec("rxpWindow")
    ns.Profiles.Init()
    T.eq(created.name, "RestedUIDB"); T.eq(created.defaultProfile, true, "AceDBs eingebautes „Default“")
    T.eq(created.defaults.profile, ns.DEFAULTS)
    T.eq(ns.db, db.profile); T.eq(ns.gdb, db.global)
    local other = { window = { scale = 2 } }
    db.profile = other
    callbacks.OnProfileChanged()
    T.eq(ns.db, other, "Profil gewechselt")
    local got = table.concat(applied, ",")
    for _, want in ipairs({ "gwPos", "gwScale", "gwLook", "popover", "focus", "arrowScale", "arrowPos", "minimap",
                            "rxpWindow" }) do
      T.truthy(got:find(want, 1, true), want .. " neu angewendet")
    end
    T.truthy(callbacks.OnProfileCopied and callbacks.OnProfileReset, "Kopieren/Zurücksetzen ebenso")
    teardown()
  end,
}
