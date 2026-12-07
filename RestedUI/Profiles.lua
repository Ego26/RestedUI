local ADDON, ns = ...

-- Profile wie bei RestedXP (AceDB-3.0 aus RestedXPs Bibliotheken, keine neue Abhängigkeit):
-- Einstellungen je Profil – „Standard“ für alle Charaktere oder ein eigenes je Charakter;
-- Gelerntes (NPC-Titel, „Im Gebäude“) und der Versionshinweis gelten für alle (ns.gdb).
local Profiles = {}
ns.Profiles = Profiles

-- AceDBs eingebautes Standardprofil (intern „Default“, deutsch angezeigt als „Standard“). Ein eigenes
-- „Standard“ stand sonst doppelt in der Liste (Spieltest).
Profiles.DEFAULT = "Default"
local OLD_DEFAULT = "Standard"
-- Schlüssel, die ins Profil gehören (alles aus ns.DEFAULTS plus das Andock-Layout)
local GLOBAL_KEYS = { npcs = true, failNoticeForVersion = true, flights = true, sideBelow = true }
local GLOBAL_DEFAULTS = { npcs = {}, flights = {} }

local function isProfileKey(k)
  return (ns.DEFAULTS[k] ~= nil or k == "dock" or k == "showRXPWindow") and not GLOBAL_KEYS[k]
end

-- erste Fassung mit eigenem Profil „Standard“ → AceDBs „Default“ (Charaktere, die es nutzten, gleich mit)
local function renameOldDefault(sv)
  local old = sv.profiles and sv.profiles[OLD_DEFAULT]
  if not old then return false end
  if sv.profiles[Profiles.DEFAULT] == nil then sv.profiles[Profiles.DEFAULT] = old end
  sv.profiles[OLD_DEFAULT] = nil
  for char, key in pairs(sv.profileKeys or {}) do
    if key == OLD_DEFAULT then sv.profileKeys[char] = Profiles.DEFAULT end
  end
  return true
end

-- Altes, flaches RestedUIDB (vor den Profilen) → profiles.Default + global. true, wenn übernommen
function Profiles.Migrate(sv)
  if type(sv) ~= "table" then return false end
  if sv.profiles ~= nil then return renameOldDefault(sv) end
  local moved = false
  local profile, global = {}, sv.global or {}
  for k, v in pairs(sv) do
    if GLOBAL_KEYS[k] then
      global[k], sv[k], moved = v, nil, true
    elseif isProfileKey(k) then
      profile[k], sv[k], moved = v, nil, true
    end
  end
  if not moved then return false end
  sv.profiles = { [Profiles.DEFAULT] = profile }
  sv.global = global
  return true
end

-- Neuer Aufbau Jetzt / Nebenbei / Danach (Nutzer 2026-12-07): „Nebenbei“ gehört unter den Schritt. Profile, die
-- noch auf dem alten Standard „oben“ stehen, einmalig auf den neuen Standard (unten); „oben“ holt die Leiste zurück.
-- true, wenn diesmal umgestellt wurde
function Profiles.SideBelowOnce(sv)
  if type(sv) ~= "table" then return false end
  sv.global = sv.global or {}
  if sv.global.sideBelow then return false end
  for _, p in pairs(sv.profiles or {}) do
    local w = type(p) == "table" and p.window
    if type(w) == "table" and w.sideTop == true then w.sideTop = nil end
  end
  sv.global.sideBelow = true
  return true
end

-- nach Profilwechsel/-kopie/-reset alles sofort neu anwenden (Spieltest: Deckkraft usw. stimmte nicht)
local function call(obj, method, ...)
  if obj and type(obj[method]) == "function" then
    local ok, err = pcall(obj[method], obj, ...)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
end

function Profiles.ApplyAll()
  if not ns.db then return end
  if ns.Adapter and ns.Adapter.InvalidateSteps then ns.Adapter:InvalidateSteps() end
  local GW = ns.GuideWindow
  if GW and GW.frame then
    call(GW, "ApplyPosition")
    call(GW, "ApplyScale")
    call(GW, "RebuildSettings") -- Zahnrad-Menü mit den Werten des neuen Profils
    call(GW, "ApplyAppearance") -- Deckkraft, Schrift; baut das Fenster neu auf
  end
  if ns.FocusBar then call(ns.FocusBar, "SetEnabled", ns.db.focus and ns.db.focus.enabled) end
  call(ns.Arrow, "ApplyScale")
  call(ns.Arrow, "ApplyPosition")
  call(ns.MinimapButton, "Place")
  if ns.SetRXPWindowShown then
    local ok, err = pcall(ns.SetRXPWindowShown, ns.db.showRXPWindow)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
  local OW = ns.OptionsWindow
  if OW and OW.frame and OW.frame:IsShown() and OW.current then call(OW, "Select", OW.current) end
end

function Profiles:OnProfileChanged()
  ns.db = self.dbObj.profile
  Profiles.ApplyAll()
  -- anderes Aussehen im neuen Profil: wirkt erst nach Reload (sonst halb umgefärbte Oberfläche)
  local want = ns.db and ns.db.window and ns.db.window.skin or "modern"
  if not (ns.Theme and ns.Theme.Skin) then return end
  if want ~= ns.Theme.Skin() then
    if ns.AskReload then ns.AskReload(ns.L.SKIN_RELOAD) end
  elseif StaticPopup_Hide then
    -- „Eigenes Profil“: SetProfile (Standardwerte) und gleich danach CopyProfile; passt das
    -- Aussehen danach wieder, ist die Frage vom ersten Schritt hinfällig
    StaticPopup_Hide("RESTEDUI_RELOAD")
  end
end
Profiles.OnProfileCopied = Profiles.OnProfileChanged
Profiles.OnProfileReset = Profiles.OnProfileChanged

function Profiles.Init()
  RestedUIDB = RestedUIDB or {}
  Profiles.Migrate(RestedUIDB)
  Profiles.SideBelowOnce(RestedUIDB)
  local AceDB = LibStub and LibStub("AceDB-3.0", true)
  if AceDB then
    local obj = AceDB:New("RestedUIDB", { profile = ns.DEFAULTS, global = GLOBAL_DEFAULTS }, true)
    Profiles.dbObj = obj
    -- vor den Rückrufen: der Umstieg läuft still, die Fenster gibt es noch nicht
    Profiles.MakeOwn(obj, obj.global)
    ns.db, ns.gdb = obj.profile, obj.global
    for _, ev in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
      obj.RegisterCallback(Profiles, ev, ev) -- CallbackHandler: Punkt-Aufruf mit eigenem Ziel
    end
    return
  end
  -- ohne AceDB (nur theoretisch – RestedXP bringt es mit): festes Profil „Standard“
  RestedUIDB.profiles = RestedUIDB.profiles or {}
  RestedUIDB.global = RestedUIDB.global or {}
  local p = RestedUIDB.profiles[Profiles.DEFAULT] or {}
  RestedUIDB.profiles[Profiles.DEFAULT] = p
  ns.db = ns.ApplyDefaults(p, ns.DEFAULTS)
  ns.gdb = ns.ApplyDefaults(RestedUIDB.global, GLOBAL_DEFAULTS)
end

-- Eigene Profile, unabhängig von RestedXP (Nutzer-Kommentar: Einstellungen sollen für alle Charaktere
-- gelten; RestedXP legt je Charakter ein eigenes Profil an). Einmalig: Einstellungen des eingeloggten
-- Charakters → „Standard“, alle Charaktere nutzen „Standard“. Alte Profile bleiben in der Liste.
function Profiles.MakeOwn(obj, global)
  if not (obj and global) or global.ownProfiles then return false end
  local cur = obj:GetCurrentProfile()
  if cur ~= Profiles.DEFAULT then
    obj:SetProfile(Profiles.DEFAULT)
    obj:CopyProfile(cur, true)
  end
  local keys = obj.sv and obj.sv.profileKeys
  for char in pairs(keys or {}) do keys[char] = Profiles.DEFAULT end
  global.ownProfiles = true
  return true
end

-- Karte für neue Charaktere (Nutzerwunsch): ein Charakter, der RestedUI noch nicht kannte, bekommt die Karte
-- „Neuer Charakter“ mit [Behalten] [Eigenes Profil]; sie bleibt, bis man sich entscheidet. Nach „Eigenes
-- Profil“ kurz die Bestätigung mit [OK]. fresh = RestedUICharDB fehlte beim Laden.
-- Zustand: "pending" (Frage), "created" (Bestätigung), "done" (weg)
function Profiles.MarkFresh(cdb, fresh)
  if fresh and cdb and cdb.charHint == nil then cdb.charHint = "pending" end
end
function Profiles.CharHintState(cdb, enabled)
  if enabled == false or not cdb then return nil end
  local s = cdb.charHint
  if s == "pending" or s == "created" then return s end
  return nil
end
function Profiles.CharHintCreated(cdb)
  if cdb then cdb.charHint = "created" end
end
function Profiles.CharHintDone(cdb)
  if cdb then cdb.charHint = "done" end
end

-- eigenes Profil „Name - Realm“ mit den aktuellen Einstellungen; nil, wenn er schon eins nutzt
function Profiles.MakeCharProfile(obj)
  local name = obj and obj.keys and obj.keys.char
  if not name then return nil end
  local cur = obj:GetCurrentProfile()
  if cur == name then return nil end
  obj:SetProfile(name)
  obj:CopyProfile(cur, true)
  return name
end

function Profiles.DisplayName(name)
  if name == Profiles.DEFAULT then return ns.L.PROFILE_DEFAULT_NAME end
  return name
end

-- schlanke Kopie der AceDBOptions-Seite (Spieltest: „zu viel Text“): ohne die langen Erklärungen der
-- Bibliothek, mit einem kurzen eigenen Satz; „Profil zurücksetzen“ ans Ende. Original bleibt unverändert.
local LONG_TEXT = { desc = true, descreset = true, choosedesc = true, copydesc = true, deldesc = true }
function Profiles.LeanOptions(src, intro)
  local t = {}
  for k, v in pairs(src) do t[k] = v end
  local args = { intro = { type = "description", order = 0, name = intro, fontSize = "medium" } }
  for k, v in pairs(src.args or {}) do
    if not LONG_TEXT[k] then args[k] = v end
  end
  if args.reset then
    local r = {}
    for k, v in pairs(args.reset) do r[k] = v end
    r.order = 100
    args.reset = r
  end
  t.args = args
  return t
end

-- Profilseite im Optionsfenster (AceDBOptions aus RestedXPs Bibliotheken, keine neue Abhängigkeit)
function Profiles.OptionsTable()
  local Opt = LibStub and LibStub("AceDBOptions-3.0", true)
  if not (Opt and Profiles.dbObj) then return nil end
  return Opt:GetOptionsTable(Profiles.dbObj)
end
