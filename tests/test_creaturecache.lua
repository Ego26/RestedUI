-- 3D-Porträts ohne Nähe: SetCreature zeigt nichts, solange das Spiel die Kreatur nicht kennt (erst in
-- Sichtweite). Eine unsichtbare Tooltip-Abfrage holt die Daten vom Server; danach erneut laden.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/CreatureCache.lua", ns)
  return ns.CreatureCache
end

local function withTimers(fn)
  local queue, now = {}, 0
  local old = { C_Timer = _G.C_Timer, GetTime = _G.GetTime, C_TooltipInfo = _G.C_TooltipInfo }
  _G.C_Timer = { After = function(d, f) queue[#queue + 1] = { at = now + d, f = f } end }
  _G.GetTime = function() return now end
  local function advance(sec)
    for _ = 1, math.floor(sec * 10 + 0.5) do
      now = now + 0.1
      local due = {}
      for i = #queue, 1, -1 do
        if queue[i].at <= now + 1e-9 then due[#due + 1] = table.remove(queue, i) end
      end
      table.sort(due, function(a, b) return a.at < b.at end)
      for _, q in ipairs(due) do q.f() end
    end
  end
  local ok, err = pcall(fn, advance, queue)
  for k, v in pairs(old) do _G[k] = v end
  T.truthy(ok, tostring(err))
end

local function fakeModel(loadAfter)
  local m = { calls = 0 }
  function m:SetCreature(id) self.calls = self.calls + 1; self.id = id end
  function m:GetModelFileID() return (self.calls >= loadAfter) and 12345 or 0 end
  return m
end

return {
  ["Query: Kreatur per Tooltip-Link beim Server anfragen, nicht ständig"] = function()
    local CC = load()
    withTimers(function(advance)
      local links = {}
      _G.C_TooltipInfo = { GetHyperlink = function(l) links[#links + 1] = l end }
      CC.Query(682)
      T.eq(links[1], "unit:Creature-0-0-0-0-682")
      CC.Query(682)
      T.eq(#links, 1, "gleiche Kreatur kurz danach: keine neue Anfrage")
      advance(10)
      CC.Query(682)
      T.eq(#links, 2)
    end)
  end,

  ["Load: leeres Modell → anfragen und nachladen, bis es da ist"] = function()
    local CC = load()
    withTimers(function(advance, queue)
      local asked = 0
      _G.C_TooltipInfo = { GetHyperlink = function() asked = asked + 1 end }
      local m = fakeModel(3) -- erst der dritte Versuch hat ein Modell
      local done
      CC.Load(m, 682, function() return true end, function() done = true end)
      T.eq(m.calls, 1); T.eq(asked, 1, "leer → beim Server anfragen")
      advance(30)
      T.eq(m.calls, 3, "nachgeladen, bis das Modell da ist")
      T.eq(done, true)
      T.eq(#queue, 0, "danach keine weiteren Versuche")
    end)
  end,

  -- Spieltest Schlingendorntal: „Großknecht der Venture Co.“ (675, noch nie gesehen) zeigte den blauen Raptor des
  -- vorigen Schritts. Ohne Daten lässt SetCreature das alte Modell stehen; die Prüfung hielt es für geladen.
  ["Load: unbekannte Kreatur behält nicht das vorige Modell"] = function()
    local CC = load()
    withTimers(function(advance)
      local known = { [685] = 111, [675] = false }
      local m = { cleared = 0 }
      function m:ClearModel() self.fid = nil; self.cleared = self.cleared + 1 end
      function m:SetCreature(id) if known[id] then self.fid = known[id] end end
      function m:GetModelFileID() return self.fid end
      CC.Load(m, 685, function() return true end)
      T.eq(m.fid, 111)
      local done
      CC.Load(m, 675, function() return true end, function(ok) done = ok end)
      T.eq(m.fid, nil, "kein Raptor mehr")
      known[675] = 222 -- Server hat geantwortet
      advance(1)
      T.eq(m.fid, 222); T.eq(done, true)
    end)
  end,

  ["Load: anderer NPC inzwischen → aufhören"] = function()
    local CC = load()
    withTimers(function(advance, queue)
      _G.C_TooltipInfo = { GetHyperlink = function() end }
      local m = fakeModel(99)
      local current = true
      CC.Load(m, 682, function() return current end)
      current = false
      advance(30)
      T.eq(m.calls, 1, "Schritt gewechselt: kein Nachladen mehr")
      T.eq(#queue, 0)
    end)
  end,

  ["Load: zweiter Aufruf für dasselbe Modell startet keine zweite Kette"] = function()
    local CC = load()
    withTimers(function(advance)
      _G.C_TooltipInfo = { GetHyperlink = function() end }
      local m = fakeModel(99)
      CC.Load(m, 682, function() return true end)
      CC.Load(m, 682, function() return true end) -- Fenster aktualisiert (RestedXP ~2 s)
      advance(120)
      T.eq(m.calls, 1 + #CC.RETRY, "nur eine Nachlade-Kette")
    end)
  end,

  ["Load: gibt nach ein paar Versuchen auf"] = function()
    local CC = load()
    withTimers(function(advance, queue)
      _G.C_TooltipInfo = { GetHyperlink = function() end }
      local m = fakeModel(99)
      CC.Load(m, 682, function() return true end)
      advance(120)
      T.eq(m.calls, 1 + #CC.RETRY)
      T.eq(#queue, 0)
    end)
  end,

  -- Name, wie das Spiel ihn zeigt (Forever: „Ausgrabungsleiter Stormpike“, nicht RestedXPs „Sturmlanze“)
  ["Name: aus der Tooltip-Abfrage des Kreatur-Links, gemerkt; unbekannt → nil und anfragen"] = function()
    withTimers(function(advance)
      local CC = load()
      local known, asked = false, 0
      _G.C_TooltipInfo = { GetHyperlink = function(link)
        asked = asked + 1
        T.eq(link, "unit:Creature-0-0-0-0-1356")
        if not known then return { lines = {} } end
        return { lines = { { leftText = "Ausgrabungsleiter Stormpike" }, { leftText = "Stufe 35" } } }
      end }
      T.eq(CC.Name(1356), nil, "Server kennt ihn noch nicht")
      T.eq(asked, 1)
      -- der Pfeil fragt zweimal pro Sekunde: nicht jedes Mal beim Server anfragen
      T.eq(CC.Name(1356), nil)
      T.eq(asked, 1, "höchstens alle QUERY_EVERY s")
      known = true
      advance(CC.QUERY_EVERY + 0.1)
      T.eq(CC.Name(1356), "Ausgrabungsleiter Stormpike")
      _G.C_TooltipInfo = nil
      T.eq(CC.Name(1356), "Ausgrabungsleiter Stormpike", "gemerkt")
      T.eq(CC.Name(nil), nil)
    end)
  end,

  ["Sub: Untertitel aus dem Spiel („<Gastwirtin>“), Stufenzeile zählt nicht; NameOr mit Rückfall"] = function()
local function gameTips()
      local old = _G.C_TooltipInfo
      _G.TOOLTIP_UNIT_LEVEL = "Stufe %s"
      local tips = {
        [1356] = { "Ausgrabungsleiter Stormpike", "Stufe 35" },
        [2534] = { "Dunkelfelsen-Wolf", "Stufe 30 Wildtier" },
        [6740] = { "Innkeeper Allison", "<Gastwirtin>", "Stufe 30" },
      }
      _G.C_TooltipInfo = { GetHyperlink = function(link)
        local id = tonumber(link:match("(%d+)$"))
        local lines = {}
        for i, t in ipairs(tips[id] or {}) do lines[i] = { leftText = t } end
        return { lines = lines }
      end }
      return function() _G.C_TooltipInfo = old end
    end
        local restore = gameTips()
    local CC = load()
    local ok, err = pcall(function()
      T.eq(CC.Sub(6740), "Gastwirtin")
      T.eq(CC.Sub(1356), nil, "nur Stufe: kein Titel")
      T.eq(CC.NameOr(1356, "Ausgrabungsleiter Sturmlanze"), "Ausgrabungsleiter Stormpike")
      T.eq(CC.NameOr(nil, "Mikhail"), "Mikhail")
      T.eq(CC.NameOr(9999, "Mikhail"), "Mikhail", "Spiel kennt ihn (noch) nicht")
    end)
    restore()
    T.truthy(ok, tostring(err))
  end,
}
