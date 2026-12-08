-- Stern auf dem NPC (wie Zygors Aktionsleiste auf Forever): ein Tastendruck/Klick wählt den NPC des
-- Schritts als Ziel und setzt das Zeichen. Forever erlaubt Raidmarker nur auf Tastendruck/Klick.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Locale.lua", ns)
  T.loadAddonFile("RestedUI/Core.lua", ns)
  T.loadAddonFile("RestedUI/Nav/Geo.lua", ns)
  T.loadAddonFile("RestedUI/UI/NpcMarker.lua", ns)
  return ns.NpcMarker
end

local function step(tasks, units) return { tasks = tasks, units = units } end

-- Spiel-Attrappe für die Meldungen: Ziel vorhanden, Zeichen-Stand env.idx, Uhr env.now
local function fakeGame()
  local env = { msgs = {}, idx = nil, now = 100, keyDown = true }
  local names = { "UIErrorsFrame", "UnitExists", "UnitName", "UnitGUID", "GetRaidTargetIndex", "GetTime", "GetCVarBool" }
  local old = {}
  for _, k in ipairs(names) do old[k] = _G[k] end
  _G.UIErrorsFrame = { AddMessage = function(_, m) env.msgs[#env.msgs + 1] = m end }
  _G.UnitExists = function() return true end
  _G.UnitName = function() return "Major Samuelson" end
  _G.UnitGUID = function() return "Creature-0-1" end
  _G.GetRaidTargetIndex = function() return env.idx end
  _G.GetTime = function() return env.now end
  _G.GetCVarBool = function(k) return k == "ActionButtonUseKeyDown" and env.keyDown end
  function env.restore() for _, k in ipairs(names) do _G[k] = old[k] end end
  return env
end
local NIALS = { name = "Captain Nials", enemy = false }
local KURIER = { name = "Kurier der Verlassenen", enemy = true }

return {
  -- Spieltest: Forever übersetzt nicht jeden NPC („Captain Garran Mumm“ heißt im deutschen Spiel so),
  -- RestedXP schon („Hauptmann Garran Mumm“) → beide Namen versuchen; ein Fehlgriff lässt das Ziel stehen
  ["Macro: übersetzter und Guide-Name, wenn sie sich unterscheiden"] = function()
    local M = load()
    T.eq(M.Macro({ name = "Hauptmann Garran Mumm", alt = "Captain Garran Mumm", marker = 1 }),
      "/cleartarget\n/targetexact Captain Garran Mumm\n/targetexact Hauptmann Garran Mumm\n/target [noexists] Mumm\n/tm [exists] 1")
    T.eq(M.Macro({ name = "Mikhail", alt = "Mikhail", marker = 1 }), "/cleartarget\n/targetexact Mikhail\n/tm [exists] 1")
  end,

  -- Spieltest 08.12. (Schlingendorntal II, Schritt 90): „Captain Aransas ist nicht in der Nähe“, sie stand 4 m entfernt.
  -- Forever nennt sie „Kapitänin Aransas“, Questie kennt die Forever-Quest nicht → keine NPC-Nummer, kein Name aus
  -- dem Spiel. Zuletzt der Nachname als Teilname (/target sucht wie bei Zygor auch Teilnamen) – nur zum Ansprechen,
  -- nie bei Gegnern (sonst träfe es womöglich den falschen Mob), nur Wörter ab 4 Buchstaben
  ["Makro: Nachname als letzter Versuch, nur bei NPCs zum Ansprechen"] = function()
    local M = load()
    T.eq(M.Macro({ name = "Captain Aransas", marker = 1 }),
      "/cleartarget\n/targetexact Captain Aransas\n/target [noexists] Aransas\n/tm [exists] 1")
    T.eq(M.Macro({ name = "Sire S. J. Erlgadin", alt = "Sir S. J. Erlgadin", marker = 1 }),
      "/cleartarget\n/targetexact Sir S. J. Erlgadin\n/targetexact Sire S. J. Erlgadin\n/target [noexists] Erlgadin\n/tm [exists] 1")
    T.eq(M.Macro({ name = "Saltscale Forager", marker = 8 }), "/cleartarget\n/targetexact Saltscale Forager\n/tm [exists] 8",
      "Gegner: kein Teilname")
    T.eq(M.Macro({ name = "Mikhail", marker = 1 }), "/cleartarget\n/targetexact Mikhail\n/tm [exists] 1", "ein Wort")
    T.eq(M.Macro({ name = "Kapitän Ek", marker = 1 }), "/cleartarget\n/targetexact Kapitän Ek\n/tm [exists] 1",
      "zu kurz")
  end,

  -- Wunsch: sehen, ob der Klick das Zeichen gesetzt oder (zweiter Klick, /tm schaltet um) entfernt hat
  ["MarkText: gesetzt oder entfernt, mit Zeichen und Namen"] = function()
    local M = load()
    local set, isSet = M.MarkText(8, "Junger Schlingendorntiger", 8)
    T.truthy(set:find("Junger Schlingendorntiger", 1, true)); T.eq(isSet, true)
    T.truthy(set:find("UI-RaidTargetingIcon_8", 1, true), "Zeichen im Text")
    T.truthy(set:find("marked", 1, true))
    local gone, isSet2 = M.MarkText(8, "Junger Schlingendorntiger", nil)
    T.truthy(gone:find("removed", 1, true)); T.eq(isSet2, false)
    T.eq(M.MarkText(8, nil, 8), nil)
  end,

  -- Spieltest: die Meldung kam nicht. Wunsch: sofort beim Klick. /tm schaltet nach dem Stand, den das
  -- Spiel gerade kennt – derselbe Stand steht direkt nach dem Klick noch da → Ergebnis vorhersagen,
  -- melden, und nur korrigieren, wenn die Bestätigung des Spiels etwas anderes sagt.
  ["Markieren: Meldung sofort beim Klick, Korrektur nur bei Abweichung"] = function()
    local M = load()
    local env = fakeGame()
    local ok, err = pcall(function()
      M.pick = { name = "Major Samuelson", marker = 1 }
      M.AfterClick(true)
      T.eq(#env.msgs, 1, "sofort, ohne zu warten"); T.truthy(env.msgs[1]:find("marked", 1, true))
      env.idx = 1; M.OnRaidTargetUpdate()
      T.eq(#env.msgs, 1, "Spiel bestätigt: nichts weiter")
      M.AfterClick(true)
      T.eq(#env.msgs, 2); T.truthy(env.msgs[2]:find("removed", 1, true))
      env.idx = nil; M.OnRaidTargetUpdate()
      T.eq(#env.msgs, 2)
      -- schnelle Klicks vor der Bestätigung: /tm sieht beide Male „kein Zeichen“ → bleibt gesetzt
      M.AfterClick(true); M.AfterClick(true)
      T.eq(#env.msgs, 4); T.truthy(env.msgs[4]:find("marked", 1, true))
      env.idx = 1; M.OnRaidTargetUpdate()
      T.eq(#env.msgs, 4)
      -- Spiel sagt etwas anderes (abgelehnt): Korrektur mit dem tatsächlichen Stand
      M.AfterClick(true)
      T.truthy(env.msgs[5]:find("removed", 1, true))
      env.idx = 1; M.OnRaidTargetUpdate()
      T.eq(#env.msgs, 6); T.truthy(env.msgs[6]:find("marked", 1, true))
      -- späte Ereignisse (anderes Ziel, nach Sekunden) korrigieren nichts mehr
      env.now = env.now + 10; env.idx = nil; M.OnRaidTargetUpdate()
      T.eq(#env.msgs, 6)
    end)
    env.restore()
    T.truthy(ok, tostring(err))
  end,

  -- Falls das Spiel den neuen Stand schon während des Klicks kennt (Bestätigung kommt vor PostClick),
  -- gilt der neue Stand – keine verdrehte Meldung
  ["Markieren: Bestätigung schon während des Klicks → Meldung nach dem neuen Stand"] = function()
    local M = load()
    local env = fakeGame()
    local ok, err = pcall(function()
      M.pick = { name = "Major Samuelson", marker = 1 }
      M.BeforeClick(); env.idx = 1; M.OnRaidTargetUpdate(); M.AfterClick(true)
      T.eq(#env.msgs, 1); T.truthy(env.msgs[1]:find("marked", 1, true))
      M.BeforeClick(); env.idx = nil; M.OnRaidTargetUpdate(); M.AfterClick(true)
      T.eq(#env.msgs, 2); T.truthy(env.msgs[2]:find("removed", 1, true))
      -- ohne Ereignis im Klick: wie gehabt vorhersagen
      M.BeforeClick(); M.AfterClick(true)
      T.eq(#env.msgs, 3); T.truthy(env.msgs[3]:find("marked", 1, true))
    end)
    env.restore()
    T.truthy(ok, tostring(err))
  end,

  -- Der Knopf hört auf Drücken und Loslassen (Aktion bei Tastendruck); das Makro läuft nur bei einem
  -- davon – nur dieser meldet
  ["Markieren: genau eine Meldung je Klick, beim Teil, der das Makro ausführt"] = function()
    local M = load()
    local env = fakeGame()
    local ok, err = pcall(function()
      M.pick = { name = "Major Samuelson", marker = 1 }
      env.keyDown = true
      M.AfterClick(true); M.AfterClick(false)
      T.eq(#env.msgs, 1)
      env.keyDown = false
      M.AfterClick(true)
      T.eq(#env.msgs, 1, "Drücken ohne Aktion")
      M.AfterClick(false)
      T.eq(#env.msgs, 2)
    end)
    env.restore()
    T.truthy(ok, tostring(err))
  end,

  -- Im Kampf liefert Forever den Zeichen-Stand geheim: dann nach dem zuletzt gemeldeten Stand umschalten
  ["Markieren: geheimer Stand im Kampf → eigener Stand, trotzdem eine Meldung"] = function()
    local M = load()
    local env = fakeGame()
    local SECRET = {}
    _G.issecretvalue = function(v) return v == SECRET end
    local ok, err = pcall(function()
      M.pick = { name = "Major Samuelson", marker = 8 }
      env.idx = SECRET
      M.AfterClick(true)
      T.eq(#env.msgs, 1); T.truthy(env.msgs[1]:find("marked", 1, true))
      M.AfterClick(true)
      T.eq(#env.msgs, 2); T.truthy(env.msgs[2]:find("removed", 1, true))
      M.OnRaidTargetUpdate()
      T.eq(#env.msgs, 2, "geheime Bestätigung: keine Korrektur")
    end)
    _G.issecretvalue = nil
    env.restore()
    T.truthy(ok, tostring(err))
  end,

  -- Spieltest Schlingendorntal: Tiger 172 m weit weg → /targetexact findet nichts, /tm ohne Ziel
  -- meldete „Das könnt ihr im Moment nicht tun“. Zeichen nur mit Ziel, dafür ein klarer Hinweis.
  ["Klick ohne Treffer: Hinweis statt Fehlermeldung"] = function()
    local M = load()
    local has = false
    _G.UnitExists = function(u) return u == "target" and has end
    T.eq(M.Feedback({ name = "Junger Schlingendorntiger", marker = 8 }),
      "Junger Schlingendorntiger isn't nearby")
    has = true
    T.eq(M.Feedback({ name = "Junger Schlingendorntiger", marker = 8 }), nil, "Ziel gefunden: nichts sagen")
    T.eq(M.Feedback(nil), nil)
    _G.UnitExists = nil
  end,

  ["Pick: Guide-Name kommt mit"] = function()
    local M = load()
    local p = M.Pick({ tasks = { { kind = "talk" } }, units = { { name = "Hauptmann Garran Mumm", alt = "Captain Garran Mumm" } } })
    T.eq(p.name, "Hauptmann Garran Mumm"); T.eq(p.alt, "Captain Garran Mumm")
  end,

  ["Ansprechen: Stern auf dem freundlichen NPC"] = function()
    local M = load()
    local p = M.Pick(step({ { kind = "talk" }, { kind = "accept" } }, { KURIER, NIALS }))
    T.eq(p.name, "Captain Nials"); T.eq(p.marker, 1)
  end,

  ["Töten: Totenkopf auf dem Gegner"] = function()
    local M = load()
    local p = M.Pick(step({ { kind = "kill" } }, { NIALS, KURIER }))
    T.eq(p.name, "Kurier der Verlassenen"); T.eq(p.marker, 8)
  end,

  ["Erledigte Aufgaben zählen nicht, ohne Namen nichts"] = function()
    local M = load()
    T.eq(M.Pick(step({ { kind = "talk", completed = true }, { kind = "kill" } }, { NIALS })), nil)
    T.eq(M.Pick(step({ { kind = "talk" } }, {})), nil)
    T.eq(M.Pick(nil), nil)
  end,

  ["Makro: Ziel löschen, genau diesen NPC wählen, Zeichen setzen"] = function()
    local M = load()
    T.eq(M.Macro({ name = "Captain Nials", marker = 1 }),
      "/cleartarget\n/targetexact Captain Nials\n/target [noexists] Nials\n/tm [exists] 1")
    T.eq(M.Macro({ name = "Böse\nZeile", marker = 8 }), "/cleartarget\n/targetexact Böse Zeile\n/tm [exists] 8")
    T.eq(M.Macro(nil), "")
  end,
  ["Knöpfe: Taste und Stern bekommen das Makro, im Kampf bleibt alles bis danach"] = function()
    local M = load()
    local made, combat = {}, true
    local function fakeFrame(name)
      local o = { attrs = {}, shown = false, name = name }
      setmetatable(o, { __index = function(_, k)
        if k:find("^Get") then return function() return 0 end end
        if k:find("^Create") then return function() return fakeFrame() end end
        return function() end
      end })
      o.SetAttribute = function(self, k, v) self.attrs[k] = v end
      o.Show = function(self) self.shown = true end
      o.Hide = function(self) self.shown = false end
      return o
    end
    local old = { CreateFrame = _G.CreateFrame, UIParent = _G.UIParent, InCombatLockdown = _G.InCombatLockdown }
    _G.CreateFrame = function(_, name) local o = fakeFrame(name); made[#made + 1] = o; return o end
    _G.UIParent = fakeFrame()
    _G.InCombatLockdown = function() return combat end
    local card = fakeFrame()
    local st = step({ { kind = "talk" } }, { { name = "Captain Nials", enemy = false } })
    local ok, err = pcall(function()
      T.eq(M:Update(card, st, -12, -16), 0, "im Kampf kein Platz/keine Änderung")
      T.eq(M.pending, true)
      combat = false
      T.truthy(M:Update(card, st, -12, -16) > 0)
      T.eq(M.key.name, "RestedUIMarkNpc")
      T.eq(M.key.attrs.type, "macro")
      T.eq(M.key.attrs.macrotext, "/cleartarget\n/targetexact Captain Nials\n/target [noexists] Nials\n/tm [exists] 1")
      T.eq(M.star.attrs.macrotext, M.key.attrs.macrotext)
      T.eq(M.star.shown, true)
      M:Update(card, step({ { kind = "talk", completed = true } }, {}))
      T.eq(M.star.shown, false); T.eq(M.key.attrs.macrotext, "")
    end)
    for k, v in pairs(old) do _G[k] = v end
    T.truthy(ok, tostring(err))
  end,

  ["Pick: Name aus dem Spiel über die NPC-Nummer, Guide-Namen als Rückfall im Makro"] = function()
    local M = load()
    local ns = {}
    local old = M.gameName
    M.gameName = function(id) return id == 1356 and "Ausgrabungsleiter Stormpike" or nil end
    local s = { tasks = { { kind = "turnin" } },
      npc = { id = 1356, name = "Ausgrabungsleiter Sturmlanze", alt = "Prospector Stormpike" },
      units = { { name = "Ausgrabungsleiter Sturmlanze", alt = "Prospector Stormpike", enemy = false } } }
    local pick = M.Pick(s)
    T.eq(pick.name, "Ausgrabungsleiter Stormpike", "Meldungen mit dem Namen aus dem Spiel")
    local macro = M.Macro(pick)
    T.truthy(macro:find("/targetexact Ausgrabungsleiter Stormpike\n", 1, true), macro)
    T.truthy(macro:find("/targetexact Prospector Stormpike\n", 1, true))
    T.truthy(macro:find("/targetexact Ausgrabungsleiter Sturmlanze\n", 1, true))
    -- anderer NPC als der des Schritts: keine Nummer, wie bisher
    s.units[1] = { name = "Mikhail", enemy = false }
    T.eq(M.Pick(s).name, "Mikhail")
    M.gameName = old
  end,

  ["Totenkopf: Gegner mit Nummer → Name aus dem Spiel"] = function()
    local M = load()
    local old = M.gameName
    M.gameName = function(id) return id == 2534 and "Dunkelfelsen-Wolf" or nil end
    local pick = M.Pick({ tasks = { { kind = "complete" } },
      units = { { name = "Dunkeleisenwolf", alt = "Dark Iron Wolf", enemy = true, id = 2534 } } })
    M.gameName = old
    T.eq(pick.marker, 8)
    T.eq(pick.name, "Dunkelfelsen-Wolf")
    T.truthy(M.Macro(pick):find("/targetexact Dunkeleisenwolf\n", 1, true), "Übersetzung als Rückfall")
  end,
}
