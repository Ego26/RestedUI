local ADDON, ns = ...

-- Stern auf dem NPC des Schritts (Spieltest: „wie Zygor“). Forever erlaubt Raidmarker nur auf einen
-- echten Tastendruck/Klick (Zygor: Aktionsleiste mit „/target Name“ + „/tm 1“, RestedXP: Ziel-Knöpfe).
-- Ein sicherer Knopf führt „/targetexact Name“ + „/tm N“ aus: als Stern im Kopf der Guide-Karte und
-- als Taste („NPC des Schritts markieren“). Zeichen wie Zygor: Stern zum Ansprechen, Totenkopf für Gegner.
-- Kampf: sichere Knöpfe dürfen dann nicht geändert werden → Stern im Kampf aus, Änderungen danach.
local M = {}
ns.NpcMarker = M

M.STAR, M.SKULL = 1, 8
M.KEY_BUTTON = "RestedUIMarkNpc"
local ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local SIZE = 20

local TALK = { accept = true, turnin = true, talk = true, home = true, vendor = true, train = true, fly = true }
local FIELD = { kill = true, complete = true }

-- Wen markieren? Offene Ansprech-Aufgabe → erster freundlicher NPC (Stern), sonst offene
-- Kampf-Aufgabe → erster Gegner (Totenkopf). Namen aus RestedXPs Ziel-Listen (Mapping: step.units).
function M.Pick(step)
  if not step then return nil end
  local talk, field = false, false
  for _, t in ipairs(step.tasks or {}) do
    if not (t.completed or t.skipped) then
      if TALK[t.kind] then talk = true end
      if FIELD[t.kind] then field = true end
    end
  end
  local function first(enemy)
    for _, u in ipairs(step.units or {}) do
      if u.name and (u.enemy and true or false) == enemy then return u end
    end
  end
  local function idOf(u)
    if u.id then return u.id end
    local npc = step.npc
    return npc and npc.id and npc.name == u.name and npc.id or nil
  end
  local u = talk and first(false)
  if u then return M.WithGameName({ name = u.name, alt = u.alt, marker = M.STAR }, idOf(u)) end
  u = field and first(true)
  if u then return M.WithGameName({ name = u.name, alt = u.alt, marker = M.SKULL }, idOf(u)) end
  return nil
end

-- Name aus dem Spiel über die NPC-Nummer des Schritts (Spieltest: Forever nennt ihn „Ausgrabungsleiter
-- Stormpike“, RestedXP „Sturmlanze“, der Guide „Prospector Stormpike“ – keiner traf). Er wird der
-- angezeigte Name; die übrigen bleiben im Makro als Rückfall.
function M.gameName(id)
  return ns.CreatureCache and ns.CreatureCache.Name(id) or nil
end

function M.WithGameName(pick, id)
  if not id then return pick end
  local ok, game = pcall(M.gameName, id)
  if ok and type(game) == "string" and game ~= "" and game ~= pick.name then
    pick.alt2, pick.name = pick.name, game
  end
  return pick
end

-- Erst der Guide-Name, dann der übersetzte: Forever übersetzt nicht jeden NPC, und ein /targetexact
-- ohne Treffer lässt das Ziel stehen – so trifft einer von beiden. Das Zeichen nur mit Ziel: /tm ohne
-- Ziel meldet „Das könnt ihr im Moment nicht tun“ (Spieltest: Tiger außer Reichweite)
function M.Macro(pick)
  if not (pick and pick.name) then return "" end
  local function clean(s) return (s:gsub("[\r\n]+", " ")) end
  local name = clean(pick.name)
  local lines, seen = "/cleartarget\n", { [name] = true }
  local names = {}
  for _, other in ipairs({ pick.alt or false, pick.alt2 or false }) do
    local n = other and clean(other)
    if n and not seen[n] then
      seen[n] = true
      names[#names + 1] = n
      lines = lines .. "/targetexact " .. n .. "\n"
    end
  end
  names[#names + 1] = name
  lines = lines .. "/targetexact " .. name .. "\n"
  -- Spieltest Booty Bay: Guide „Captain Aransas“, Spiel „Kapitänin Aransas“, keine NPC-Nummer → zuletzt der Nachname
  -- als Teilname (/target sucht auch Teilnamen, wie Zygors Knöpfe). Nur zum Ansprechen: bei Gegnern träfe ein
  -- Teilname womöglich den falschen Mob
  if pick.marker == M.STAR then
    local tried = {}
    for _, n in ipairs(names) do
      local last = n:match("([^%s]+)$")
      if last and last ~= n and #last >= 4 and not tried[last] then
        tried[last] = true
        lines = lines .. "/target [noexists] " .. last .. "\n"
      end
    end
  end
  return lines .. "/tm [exists] " .. pick.marker
end

-- Nach dem Klick: niemand gefunden (zu weit weg, schon tot, anderer Name) → Hinweis
function M.Feedback(pick)
  if not (pick and pick.name) or not UnitExists or UnitExists("target") then return nil end
  return string.format(ns.L.NPC_MARK_AWAY, pick.name)
end

-- Gesetzt oder entfernt? /tm schaltet nach dem Stand, den das Spiel gerade kennt: hat das Ziel das Zeichen
-- schon, wird es entfernt, sonst gesetzt. Die Bestätigung (RAID_TARGET_UPDATE) kommt erst vom Server –
-- direkt nach dem Klick steht also noch derselbe Stand da, den /tm gesehen hat. Daraus die Meldung sofort
-- (Spieltest: auf die Bestätigung zu warten ließ sie ausbleiben); weicht die Bestätigung ab, korrigieren.
M.CONFIRM_WINDOW = 3 -- s: so lange gilt eine Bestätigung als Antwort auf den letzten Klick
M.known = {}         -- zuletzt gemeldeter Stand je Ziel (Rückfall, wenn das Spiel ihn geheim hält)

function M.MarkText(marker, name, index)
  if not (marker and name) then return nil end
  local icon = string.format("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:0|t", marker)
  if index == marker then return string.format(ns.L.NPC_MARK_SET, icon, name), true end
  return string.format(ns.L.NPC_MARK_CLEARED, icon, name), false
end

local function say(msg, r, g, b)
  if msg and UIErrorsFrame then UIErrorsFrame:AddMessage(msg, r, g, b) end
end

-- geheime Werte (Forever im Kampf) weder vergleichen noch anzeigen: lesbar → Wert, geheim → nil
local readable = ns.Geo.Readable

local function now() return GetTime and GetTime() or 0 end

local function report(e)
  local text = M.MarkText(e.marker, e.name, e.set and e.marker or nil)
  if e.set then say(text, 0.29, 0.87, 0.5) else say(text, 0.8, 0.8, 0.8) end
end

-- Zeichen-Stand des Ziels: true/false, oder nil, wenn das Spiel ihn geheim hält
local function targetHasMark(marker)
  local raw = GetRaidTargetIndex and GetRaidTargetIndex("target")
  local idx = readable(raw)
  if raw ~= nil and idx == nil then return nil end
  return idx == marker
end

-- Der Knopf hört auf Drücken und Loslassen; das Makro läuft bei dem Teil, den „Aktion bei Tastendruck“
-- (ActionButtonUseKeyDown) vorgibt. Nur dieser Teil meldet.
function M.RanMacro(down)
  if down == nil then return true end
  local keyDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") and true or false
  return (down and true or false) == keyDown
end

-- Vor dem Klick: merken, ob das Spiel noch während des Klicks bestätigt (dann kennt es schon den neuen Stand)
function M.BeforeClick()
  M.clicking, M.confirmedInClick = true, false
end

-- Nach dem Klick: niemand gefunden → Hinweis; sonst sofort melden, was /tm getan hat
function M.AfterClick(down)
  local confirmed = M.confirmedInClick
  M.clicking, M.confirmedInClick = false, false
  if not M.RanMacro(down) then return end
  local pick = M.pick
  local away = M.Feedback(pick)
  if away then M.expect = nil; return say(away, 1, 0.82, 0) end
  if not (pick and pick.name) then return end
  local name = readable(UnitName and UnitName("target")) or pick.name
  local guid = readable(UnitGUID and UnitGUID("target"))
  local key = guid or name
  local has = targetHasMark(pick.marker)
  local set
  if has == nil then set = not M.known[key]       -- geheim: nach dem zuletzt gemeldeten Stand umschalten
  elseif confirmed then set = has                 -- Spiel kennt schon den neuen Stand
  else set = not has end                          -- noch der Stand, nach dem /tm umgeschaltet hat
  local e = { marker = pick.marker, name = name, guid = guid, key = key, set = set, at = now() }
  M.known[key] = e.set
  M.expect = e
  report(e)
end

-- Bestätigung des Spiels: stimmt sie nicht mit der Meldung überein, den tatsächlichen Stand melden
function M.OnRaidTargetUpdate()
  if M.clicking then M.confirmedInClick = true; return end
  local e = M.expect
  if not e then return end
  if now() - e.at > M.CONFIRM_WINDOW then M.expect = nil; return end
  if e.guid and readable(UnitGUID and UnitGUID("target")) ~= e.guid then return end
  local has = targetHasMark(e.marker)
  if has == nil or has == e.set then return end
  e.set = has
  M.known[e.key] = has
  report(e)
end

local function preClick()
  local ok, err = pcall(M.BeforeClick)
  if not ok and ns.ReportError then ns.ReportError(err) end
end

local function postClick(_, _, down)
  local ok, err = pcall(M.AfterClick, down)
  if not ok and ns.ReportError then ns.ReportError(err) end
end

local inCombat = ns.InCombat

local function secureButton(name, parent)
  local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp", "AnyDown") -- wie RestedXP/Zygor: beachtet „Aktion bei Tastendruck“
  b:SetAttribute("type", "macro")
  b:HookScript("PreClick", preClick)
  b:HookScript("PostClick", postClick)
  return b
end

local function keyText()
  local key = GetBindingKey and GetBindingKey("CLICK " .. M.KEY_BUTTON .. ":LeftButton")
  local L = ns.L
  if key then return string.format(L.NPC_MARK_KEY, (GetBindingText and GetBindingText(key)) or key) end
  return L.NPC_MARK_NOKEY
end

local function createStar()
  local b = secureButton(nil, UIParent)
  b:SetSize(SIZE, SIZE)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b:SetHighlightTexture(ICON .. "1", "ADD")
  b:HookScript("OnEnter", function(self)
    if not (GameTooltip and M.pick) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(string.format(ns.L.NPC_MARK_TIP, M.pick.name), 1, 1, 1, 1, true)
    GameTooltip:AddLine(keyText(), 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:Hide()
  return b
end

-- Guide-Karte gezeichnet: Ziel merken und (außerhalb des Kampfes) Stern/Taste anpassen.
-- Rückgabe: Platz rechts im Kartenkopf, den der Stern braucht (0 ohne Stern)
function M:Update(card, step, x, y)
  self.card, self.x, self.y = card, x or 0, y or 0
  self.pick = M.Pick(step)
  if not CreateFrame then return 0 end
  if inCombat() then
    self.pending = true
    return 0
  end
  self:Apply()
  return self.pick and (SIZE + 6) or 0
end

function M:Apply()
  self.pending = false
  local pick, text = self.pick, M.Macro(self.pick)
  if not self.key then
    self.key = secureButton(M.KEY_BUTTON, UIParent)
    self.key:SetSize(1, 1)
    self.key:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    self.key:SetAlpha(0)
    self.key:EnableMouse(false)
  end
  self.key:SetAttribute("macrotext", text)
  local b = self.star
  if pick and not b then b = createStar(); self.star = b end
  if not b then return end
  if pick and self.card then
    b:SetParent(self.card)
    b:SetFrameLevel(self.card:GetFrameLevel() + 5)
    b:ClearAllPoints()
    b:SetPoint("TOPRIGHT", self.card, "TOPRIGHT", self.x, self.y)
    b:SetAttribute("macrotext", text)
    b.icon:SetTexture(ICON .. pick.marker)
    b:Show()
  else
    b:Hide()
  end
end

-- Kampfbeginn: Stern vom Fenster lösen (sonst dürfte das Guide-Fenster im Kampf nicht mehr
-- bewegt/ausgeblendet werden); die Taste bleibt mit dem letzten Ziel aktiv
function M:Detach()
  local b = self.star
  if b and not inCombat() then
    b:Hide()
    b:ClearAllPoints()
    b:SetParent(UIParent)
  end
  self.pending = true
end

function M:Start()
  if self.started or not CreateFrame then return end
  self.started = true
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_REGEN_DISABLED")
  ev:RegisterEvent("PLAYER_REGEN_ENABLED")
  ev:RegisterEvent("RAID_TARGET_UPDATE")
  ev:SetScript("OnEvent", function(_, event)
    local ok, err
    if event == "RAID_TARGET_UPDATE" then ok, err = pcall(M.OnRaidTargetUpdate)
    elseif event == "PLAYER_REGEN_DISABLED" then ok, err = pcall(M.Detach, M)
    elseif M.pending then ok, err = pcall(M.Apply, M)
      -- Platz im Kartenkopf neu verteilen
      if ok and ns.GuideWindow and ns.GuideWindow.Refresh then pcall(ns.GuideWindow.Refresh, ns.GuideWindow) end
    else ok = true end
    if not ok and ns.ReportError then ns.ReportError(err) end
  end)
  if inCombat() then self.pending = true else pcall(M.Apply, M) end
end
