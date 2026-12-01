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
local GLOBAL_KEYS = { npcs = true, failNoticeForVersion = true }
local GLOBAL_DEFAULTS = { npcs = {} }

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

-- nach Profilwechsel/-kopie/-reset alles sofort neu anwenden (Spieltest: Deckkraft usw. stimmte nicht)
local function call(obj, method, ...)
  if obj and type(obj[method]) == "function" then
    local ok, err = pcall(obj[method], obj, ...)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
end

function Profiles.ApplyAll()
  if not ns.db then return end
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
end
Profiles.OnProfileCopied = Profiles.OnProfileChanged
Profiles.OnProfileReset = Profiles.OnProfileChanged

function Profiles.Init()
  RestedUIDB = RestedUIDB or {}
  Profiles.Migrate(RestedUIDB)
  local AceDB = LibStub and LibStub("AceDB-3.0", true)
  if AceDB then
    local obj = AceDB:New("RestedUIDB", { profile = ns.DEFAULTS, global = GLOBAL_DEFAULTS }, true)
    Profiles.dbObj = obj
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

-- Immer synchron mit RestedXP (Spieltest): RestedUI nimmt das gleichnamige Profil. Gibt es das noch
-- nicht, startet es mit den bisherigen RestedUI-Einstellungen (Fensteranordnung geht nicht verloren).
function Profiles.SyncTo(name)
  local obj = Profiles.dbObj
  if not (obj and name) then return end
  local prev = obj:GetCurrentProfile()
  if prev == name then return end
  local isNew = not (obj.profiles and obj.profiles[name])
  obj:SetProfile(name)
  if isNew then
    obj:CopyProfile(prev, true)
    Profiles.ApplyAll()
  end
end

function Profiles.StartSync()
  local A, obj = ns.Adapter, Profiles.dbObj
  if not (A and obj and A.GetRXPProfileName) then return end
  Profiles.SyncTo(A:GetRXPProfileName())
  A:HookRXPProfiles({
    changed = Profiles.SyncTo,
    copied = function(source) if source and obj.profiles and obj.profiles[source] then obj:CopyProfile(source) end end,
    reset = function() obj:ResetProfile() end,
  })
end

