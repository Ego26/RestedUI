local _, ns = ...

-- Karten im Guide-Fenster neben dem Schritt: neuer Charakter, Vorschritt („Quest fehlt“), Ruhestein-Hinweis,
-- Gruppe und „Bevor du gehst“ – Aufbau (GW:Build…, aus GW:Create) und Layout (GW:Layout…, aus GW:LayoutBody).
-- Gemeinsame Maße und Hilfen kommen aus GuideWindow.lua (GW.private).
local GW = ns.GuideWindow
local W, Theme, VM = ns.W, ns.Theme, ns.ViewModel
local P = GW.private
local CARD_X, CARD_PAD, L, zoneName = P.CARD_X, P.CARD_PAD, P.L, P.zoneName
local pool, acquire, releaseAll, placeCard = P.pool, P.acquire, P.releaseAll, P.placeCard
local hairline, topSeparator = P.hairline, P.topSeparator

-- „Bevor du gehst“: Zeile mit Symbol, Text, Hinweis darunter und „Hin“-Knopf
local function createDepRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.sep = topSeparator(row, "warn", 0.18)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(16, 16)
  row.icon:SetPoint("TOPLEFT", 0, -9)
  row.text = W.Text(row, 12, "regular", "text")
  row.text:SetPoint("TOPLEFT", 26, -8)
  row.sub = W.Text(row, 11, "regular", "muted")
  row.sub:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 0, -2)
  row.go = W.Button(row, ns.L.DEP_GO, "secondary", function()
    if row.item and ns.Departure then ns.Departure:Go(row.item) end
  end)
  row.go:SetWidth(48)
  row.go:SetPoint("TOPRIGHT", 0, -6)
  return row
end

-- Gruppe: Mitglied mit Name (Klassenfarbe), Stufe · XP, Etikett rechts, darunter Schritt bzw. Ziele
local function createPartyRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row.sep = topSeparator(row)
  row.name = W.Text(row, 13, "semibold", "text")
  row.name:SetPoint("TOPLEFT", 0, -9)
  row.name:SetWordWrap(false)
  row.meta = W.Text(row, 11, "regular", "muted")
  row.meta:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
  row.chip = CreateFrame("Frame", nil, row)
  W.Decorate(row.chip, 9, "surface")
  row.chip:SetHeight(18)
  row.chip:SetPoint("TOPRIGHT", 0, -7)
  row.chip.text = W.Text(row.chip, 11, "semibold", "muted")
  row.chip.text:SetPoint("CENTER")
  row.chip.text:SetWordWrap(false)
  row.line = W.Text(row, 12, "regular", "text")
  row.line:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -5)
  row:SetScript("OnClick", function(self)
    if self.preview then GW:ShowPreview(self.preview) end
  end)
  row:SetScript("OnEnter", function(self)
    if self.preview and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(string.format(ns.L.PARTY_PREVIEW, self.preview))
      GameTooltip:Show()
    end
  end)
  row:SetScript("OnLeave", function(self)
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
  return row
end

function GW:BuildCharCard(content)
  -- neuer Charakter (Nutzerwunsch, Mockup „Karte im Fenster“): Karte im Stil von „Bevor du gehst“ mit
  -- [Behalten] [Eigenes Profil]; bleibt, bis man sich entscheidet (Spieltest: nach 20 s weg brachte nichts).
  -- Nach „Eigenes Profil“ die Bestätigung mit [OK].
  local ch = W.Panel(content, Theme.RADIUS.card, "card", "gold")
  ch:SetBorder("gold", 0.35)
  ch.icon = ch:CreateTexture(nil, "ARTWORK")
  ch.title = W.Text(ch, 13, "semibold", "heading")
  ch.body = W.Text(ch, 11, "regular", "muted")
  ch.body:SetJustifyH("LEFT")
  ch.body:SetWordWrap(true)
  ch.keep = W.Button(ch, L("CHAR_CARD_KEEP"), "secondary", function() GW:CharHintDone() end)
  ch.own = W.Button(ch, L("CHAR_HINT_OWN"), "secondary", function() GW:CharHintOwn() end)
  ch.own.label:SetTextColor(Theme.RGBA("gold"))
  ch.ok = W.Button(ch, L("CHAR_CARD_OK"), "secondary", function() GW:CharHintDone() end)
  for _, b in ipairs({ ch.keep, ch.own, ch.ok }) do b:SetHeight(24) end
  ch:Hide()
  self.charCard = ch
end

-- Zeile der Wartekarte: Symbol wie die Aufgaben im Schritt (etwas kleiner), Questname, Status rechts
local WAIT_BADGE = 20
local function createWaitRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.badge = W.Badge(row, WAIT_BADGE)
  row.badge:SetPoint("TOPLEFT", 0, 0)
  row.name = W.Text(row, 12, "regular", "text")
  row.name:SetPoint("TOPLEFT", WAIT_BADGE + 8, -3)
  row.status = W.Text(row, 11, "semibold", "muted")
  row.status:SetJustifyH("RIGHT")
  row.status:SetWordWrap(false)
  row.status:SetPoint("TOPRIGHT", 0, -4)
  return row
end

local function createWaitHead(parent) return W.Text(parent, 11, "regular", "muted") end

-- Leise Textaktion (wie „Passt so“ auf „Bevor du gehst“): gedämpft, unter der Maus hell
local function linkButton(parent, onClick)
  local b = CreateFrame("Button", nil, parent)
  b.label = W.Text(b, 12, "semibold", "muted")
  b.label:SetPoint("RIGHT")
  b:SetScript("OnEnter", function(self) self.label:SetTextColor(Theme.RGBA("text")) end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(Theme.RGBA("muted")) end)
  b:SetScript("OnClick", onClick)
  function b:SetLabel(text)
    self.label:SetText(text)
    self:SetSize(math.ceil(self.label:GetStringWidth() or 60) + 4, 28)
  end
  return b
end

function GW:BuildPrestep(content)
  -- Vorschritt-Karte: Kartenfläche, schmaler Warnbalken links
  local ps = W.Panel(content, Theme.RADIUS.card, "card", "sep")
  ps.accent = ps:CreateTexture(nil, "ARTWORK")
  ps.accent:SetTexture(W.IsBlizzard() and "Interface\\Buttons\\WHITE8X8" or Theme.TEX.r9) -- Blizzard: gerade
  ps.accent:SetVertexColor(Theme.RGBA("warn"))
  ps.accent:SetWidth(3)
  ps.accent:SetPoint("TOPLEFT", 6, -CARD_PAD)
  ps.accent:SetPoint("BOTTOMLEFT", 6, CARD_PAD)
  ps.title = W.Text(ps, 13, "semibold", "heading")
  ps.title:SetPoint("TOPLEFT", CARD_PAD + 6, -CARD_PAD)
  ps.title:SetWordWrap(true)
  ps.lines = {}
  ps.guide = W.Button(ps, L("PRESTEP_GUIDE"), "primary", function()
    if not (ps.questId and ns.QuestService) then return end
    if ps.guided then ns.QuestService:Unguide(ps.questId) else ns.QuestService:Guide(ps.questId) end
  end)
  ps.skip = W.Button(ps, L("PRESTEP_SKIP"), "secondary", function()
    if ps.questId and ns.QuestService then ns.QuestService:Skip(ps.questId) end
  end)
  -- Wartekarte („Noch nicht verfügbar“): Kopf, „+N“, Zwischenzeilen je Abgabe-NPC, Zeilen wie im Schritt
  ps.kicker = W.Text(ps, 11, "semibold", "warn")
  ps.more = W.Text(ps, 11, "regular", "muted")
  ps.more:SetJustifyH("RIGHT")
  ps.heads = pool(createWaitHead)
  ps.rows = pool(createWaitRow)
  ps.later = linkButton(ps, function()
    if ps.questId and ns.QuestService then ns.QuestService:Defer(ps.questId) end
  end)
  ps:Hide()
  self.prestep = ps
end

-- Ruhestein-Hinweis unter dem Schritt
function GW:BuildHearthHint(content)
  self.hearthText = W.Text(content, 11, "regular", "accept")
  self.hearthText:SetWordWrap(true)
  self.hearthText:Hide()
  -- Ruhestein-Restzeit läuft: alle 5 s neu zeichnen, solange der Hinweis sichtbar ist
  C_Timer.NewTicker(5, function() if GW.hearthShown then GW:Refresh() end end)
end

function GW:BuildPartyCard(content)
  -- Gruppe (Party): Karte wie „Nebenbei“
  local party = W.Panel(content, Theme.RADIUS.card, "card", "sep")
  party.icon = party:CreateTexture(nil, "ARTWORK")
  ns.W.SetIcon(party.icon, Theme.Icon("community"), 14)
  party.icon:SetVertexColor(Theme.RGBA("muted"))
  party.title = W.Text(party, 12, "semibold", "headingMuted")
  party.count = W.Text(party, 11, "regular", "muted")
  party.count:SetJustifyH("RIGHT")
  party.rows = pool(createPartyRow)
  party:Hide()
  self.partyCard = party
end

function GW:BuildDepCard(content)
  -- „Bevor du gehst“ (Nav/Departure): orange Karte unter dem Schritt
  -- gleicher Grund wie die anderen Karten (Spieltest: das Braun ließ die Spielwelt durchscheinen);
  -- Orange nur als Rand, Symbol und Text
  local dep = W.Panel(content, Theme.RADIUS.card, "card", "warn")
  dep:SetBorder("warn", 0.35)
  dep.icon = dep:CreateTexture(nil, "ARTWORK")
  ns.W.SetIcon(dep.icon, Theme.Icon("leave"), 16)
  dep.icon:SetVertexColor(Theme.RGBA("warn"))
  dep.title = W.Text(dep, 13, "semibold", "heading")
  dep.reason = W.Text(dep, 11, "regular", "muted")
  dep.rows = pool(createDepRow)
  dep.okSep = hairline(dep, "warn", 0.18)
  dep.okIcon = dep:CreateTexture(nil, "ARTWORK")
  ns.W.SetIcon(dep.okIcon, Theme.Icon("done"), 13)
  dep.okIcon:SetVertexColor(Theme.RGBA("turnin"))
  dep.ok = W.Text(dep, 11, "regular", "turnin")
  dep.dismiss = CreateFrame("Button", nil, dep)
  dep.dismiss.label = W.Text(dep.dismiss, 11, "regular", "muted")
  dep.dismiss.label:SetPoint("RIGHT")
  dep.dismiss.label:SetText(L("DEP_DISMISS"))
  dep.dismiss:SetSize(math.ceil(dep.dismiss.label:GetStringWidth() or 50) + 4, 22)
  dep.dismiss:SetScript("OnEnter", function(b) b.label:SetTextColor(Theme.RGBA("text")) end)
  dep.dismiss:SetScript("OnLeave", function(b) b.label:SetTextColor(Theme.RGBA("muted")) end)
  dep.dismiss:SetScript("OnClick", function() if ns.Departure then ns.Departure:Dismiss() end end)
  dep:Hide()
  self.depCard = dep
end

-- Wartekarte zeichnen (Aufbau aus VM.PrestepLines → wait): Kopf und „+N“, Questname, je Gruppe eine
-- gedämpfte Zwischenzeile und Zeilen mit Symbol und Status, unten „Hinführen“ und „Später annehmen“
local function layoutWait(ps, p, view, more, left, inner)
  for _, fs in ipairs(ps.lines) do fs:Hide() end
  ps.skip:Hide()
  local h = CARD_PAD + 1
  ps.kicker:ClearAllPoints()
  ps.kicker:SetPoint("TOPLEFT", left, -h)
  ps.kicker:SetText(view.kicker)
  ps.kicker:Show()
  ps.more:ClearAllPoints()
  ps.more:SetPoint("TOPRIGHT", -CARD_PAD, -h)
  ps.more:SetText(more > 0 and ("+" .. more) or "")
  ps.more:SetShown(more > 0)
  h = h + math.ceil(ps.kicker:GetStringHeight() or 12) + 3
  ps.title:ClearAllPoints()
  ps.title:SetPoint("TOPLEFT", left, -h)
  ps.title:SetWidth(inner)
  ps.title:SetText(view.title)
  h = h + math.ceil(ps.title:GetStringHeight() or 14) + 4
  releaseAll(ps.heads)
  releaseAll(ps.rows)
  for _, g in ipairs(view.groups) do
    h = h + 8
    local head = acquire(ps.heads, ps)
    head:ClearAllPoints()
    head:SetPoint("TOPLEFT", left, -h)
    head:SetWidth(inner)
    head:SetText(g.head)
    h = h + math.ceil(head:GetStringHeight() or 12) + 5
    for _, it in ipairs(g.items) do
      local row = acquire(ps.rows, ps)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", left, -h)
      row:SetWidth(inner)
      row.badge:SetKind(it.badge)
      if it.badgeTone then -- noch offen: gedämpft (wie das graue „?“ im Spiel)
        row.badge:SetFill(it.badgeTone, 0.12)
        row.badge.glyph:SetTextColor(Theme.RGBA(it.badgeTone))
      end
      row.status:SetText(it.status or "")
      row.status:SetTextColor(Theme.RGBA(it.statusTone or "muted"))
      row.status:SetShown(it.status ~= nil)
      local statusW = it.status and (math.ceil(row.status:GetStringWidth() or 0) + 10) or 0
      row.name:SetWidth(math.max(40, inner - WAIT_BADGE - 8 - statusW))
      row.name:SetText(it.name)
      local rh = math.max(WAIT_BADGE, math.ceil(row.name:GetStringHeight() or 14) + 6)
      row:SetHeight(rh)
      h = h + rh + 4
    end
  end
  h = h + 8
  -- „Hinführen“ nur mit fertiger Vorquest (Hauptknopf), „Später annehmen“ als leise Textaktion rechts
  local b = VM.PrestepButtons(p)
  ps.guided = p.guided
  ps.guide:SetLabel(L(b.guideLabel))
  ps.guide:SetStyle(b.guidePrimary and "primary" or "secondary")
  ps.guide:SetShown(b.guide)
  ps.guide:ClearAllPoints()
  ps.later:SetLabel(L(b.second))
  ps.later:ClearAllPoints()
  ps.later:SetPoint("TOPRIGHT", -CARD_PAD, -h)
  ps.later:Show()
  if b.guide then
    ps.guide:SetPoint("TOPLEFT", left, -h)
    ps.guide:SetPoint("RIGHT", ps.later, "LEFT", -12, 0)
  end
  return h + 28 + CARD_PAD
end

-- Vorschritt-Karte: Titel, Zeilen, Knöpfe „Hinführen“ und „Überspringen“; Wartekarte siehe layoutWait
function GW:LayoutPrestep(p, more, y, width)
  local ps = self.prestep
  local w = placeCard(self, ps, y, width)
  local left = CARD_PAD + 6 -- rechts vom Warnstrich; Knöpfe nutzen dieselbe Breite
  local inner = w - left - CARD_PAD
  local view = VM.PrestepLines(p, p.starter and p.starter.uiMap and zoneName(p.starter.uiMap), zoneName)
  ps.questId = p.questId
  if view.wait then
    local h = layoutWait(ps, p, view, more, left, inner)
    ps:SetHeight(h)
    ps:Show()
    return h
  end
  ps.kicker:Hide(); ps.more:Hide(); ps.later:Hide()
  releaseAll(ps.heads)
  releaseAll(ps.rows)
  ps.skip:Show()
  ps.title:ClearAllPoints()
  ps.title:SetPoint("TOPLEFT", left, -CARD_PAD)
  ps.title:SetWidth(inner)
  ps.title:SetText(view.title .. (more > 0 and string.format("  (+%d)", more) or ""))
  local h = CARD_PAD + 2 + math.ceil(ps.title:GetStringHeight() or 14) + 4
  -- Ort, Kette (gedämpft), Bewertung (farbig), Freischaltung (gedämpft) – je eine eigene Zeile
  local rows = {
    { view.where, "muted", "regular" }, { view.chain, "muted", "regular" },
    { view.verdict, view.verdictTone or "muted", "semibold" }, { view.basis, "muted", "regular" },
    { view.follow, "muted", "regular" },
  }
  local n = 0
  for _, r in ipairs(rows) do
    if r[1] then
      n = n + 1
      local fs = ps.lines[n]
      if not fs then
        fs = W.Text(ps, 12, r[3], r[2])
        fs:SetWordWrap(true)
        ps.lines[n] = fs
      end
      W.SetFont(fs, math.floor(12 * W.FontScale() + 0.5), r[3])
      fs:SetTextColor(Theme.RGBA(r[2]))
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", ps, "TOPLEFT", left, -h)
      fs:SetWidth(inner)
      fs:SetText(r[1])
      fs:Show()
      h = h + math.ceil(fs:GetStringHeight() or 14) + 3
    end
  end
  for i = n + 1, #ps.lines do ps.lines[i]:Hide() end
  h = h + 9
  -- Hinführen bzw. (schon gelenkt) „Nicht mehr hinführen“ – immer abbrechbar
  local b = VM.PrestepButtons(p)
  local showGuide = b.guide
  ps.guided = p.guided
  ps.guide:SetLabel(L(b.guideLabel))
  ps.guide:SetStyle(b.guidePrimary and "primary" or "secondary")
  ps.skip:SetLabel(L(b.second))
  ps.skip:SetStyle(b.secondPrimary and "primary" or "secondary")
  ps.guide:SetShown(showGuide)
  ps.guide:ClearAllPoints(); ps.skip:ClearAllPoints()
  if showGuide then
    ps.guide:SetPoint("TOPLEFT", left, -h)
    ps.guide:SetPoint("RIGHT", ps, "LEFT", left + (inner - 8) / 2, 0)
    ps.skip:SetPoint("TOPLEFT", ps, "TOPLEFT", left + (inner + 8) / 2, -h)
  else
    ps.skip:SetPoint("TOPLEFT", left, -h)
  end
  ps.skip:SetPoint("RIGHT", -CARD_PAD, 0)
  h = h + 28 + CARD_PAD
  ps:SetHeight(h)
  ps:Show()
  return h
end

-- „Bevor du gehst“: Kopf (Ort, Grund), je Punkt eine Zeile (orange = zu erledigen, grau = Hinweis),
-- „Hin“ nur mit bekanntem NPC; unten, was schon passt, und „Passt so“
local DEP_ICON = { repair = "repair", bags = "vendor", food = "food", ammo = "ammo", trainer = "train" }
-- Karte für neue Charaktere an parent (Inhalt oder Fenster) bei y; liefert die belegte Höhe samt Abstand.
-- gapTop: Abstand über der Karte (ohne Guide unter dem Kopf), darunter immer 10 wie bei den anderen Karten
function GW:PlaceCharHint(parent, y, vm, gapTop)
  local ch = self.charCard
  local state = ns.Profiles and ns.Profiles.CharHintState(ns.cdb, ns.db.window.charHint)
  if not state or (vm and vm.isPreview) then
    ch:Hide()
    return 0
  end
  gapTop = gapTop or 0
  local obj = ns.Profiles.dbObj
  local prof = obj and obj.GetCurrentProfile and obj:GetCurrentProfile() or ns.Profiles.DEFAULT
  local name = ns.Profiles.DisplayName(prof)
  local created = state == "created"

  if ch:GetParent() ~= parent then ch:SetParent(parent) end
  ch:SetFrameLevel(parent:GetFrameLevel() + 5)
  local w = (parent:GetWidth() or 0) - 2 * CARD_X
  local inner = w - 2 * CARD_PAD
  ch:ClearAllPoints()
  ch:SetPoint("TOPLEFT", parent, "TOPLEFT", CARD_X, -(y + gapTop))
  ch:SetWidth(w)

  ns.W.SetIcon(ch.icon, Theme.Icon(created and "done" or "sliders"), 16)
  ch.icon:SetVertexColor(Theme.RGBA(created and "turnin" or "gold"))
  ch.icon:ClearAllPoints()
  ch.icon:SetPoint("TOPLEFT", CARD_PAD, -(CARD_PAD + 1))
  ch.title:ClearAllPoints()
  ch.title:SetPoint("TOPLEFT", CARD_PAD + 24, -CARD_PAD)
  ch.title:SetWidth(inner - 24)
  ch.title:SetText(L(created and "CHAR_CARD_DONE_TITLE" or "CHAR_CARD_TITLE"))
  ch.body:ClearAllPoints()
  ch.body:SetPoint("TOPLEFT", ch.title, "BOTTOMLEFT", 0, -3)
  ch.body:SetWidth(inner - 24)
  local key = created and "CHAR_CARD_DONE_TEXT"
    or (prof == ns.Profiles.DEFAULT and "CHAR_CARD_SHARED" or "CHAR_CARD_PROFILE")
  ch.body:SetText(string.format(L(key), name))

  local h = CARD_PAD + math.ceil(ch.title:GetStringHeight() or 15) + 3
    + math.ceil(ch.body:GetStringHeight() or 13) + 10
  ch.keep:SetShown(not created); ch.own:SetShown(not created); ch.ok:SetShown(created)
  ch.keep:ClearAllPoints(); ch.own:ClearAllPoints(); ch.ok:ClearAllPoints()
  if created then
    ch.ok:SetWidth(64)
    ch.ok:SetPoint("TOPRIGHT", -CARD_PAD, -h)
  else
    -- zwei gleich breite Knöpfe unter dem Text, bündig mit dem Titel
    local bw = math.floor((inner - 24 - 8) / 2)
    ch.keep:SetWidth(bw); ch.own:SetWidth(bw)
    ch.keep:SetPoint("TOPLEFT", CARD_PAD + 24, -h)
    ch.own:SetPoint("TOPLEFT", ch.keep, "TOPRIGHT", 8, 0)
  end
  h = h + 24 + CARD_PAD
  ch:SetHeight(h)
  ch:Show()
  return gapTop + h + 10
end

function GW:CharHintOwn()
  local made = ns.Profiles and ns.Profiles.dbObj and select(2, pcall(ns.Profiles.MakeCharProfile, ns.Profiles.dbObj))
  if made and type(made) == "string" then
    ns.Profiles.CharHintCreated(ns.cdb)
  elseif ns.Profiles then
    ns.Profiles.CharHintDone(ns.cdb)
  end
  self:Refresh()
end

function GW:CharHintDone()
  if ns.Profiles then ns.Profiles.CharHintDone(ns.cdb) end
  self:Refresh()
end

-- nur Entfernungen anders (Nav/Departure): Texte tauschen statt neu aufbauen – gleiche Zeilen, gleiche Höhe
function GW:UpdateDepartureLive(st)
  local dep = self.depCard
  if not (dep and dep:IsShown() and st and st.visible) then return end
  if st.reason then dep.reason:SetText(st.reason) end
  for i, it in ipairs(st.items or {}) do
    local row = dep.rows.items[i]
    if row and i <= dep.rows.used and row.sub:IsShown() then
      row.item = it
      row.sub:SetText(it.sub or "")
    end
  end
end

function GW:LayoutDeparture(st, y, width)
  local dep = self.depCard
  local w = placeCard(self, dep, y, width)
  local inner = w - 2 * CARD_PAD
  dep.icon:ClearAllPoints()
  dep.icon:SetPoint("TOPLEFT", CARD_PAD, -(CARD_PAD + 1))
  dep.title:ClearAllPoints()
  dep.title:SetPoint("TOPLEFT", CARD_PAD + 24, -CARD_PAD)
  dep.title:SetWidth(inner - 24)
  -- Ort schon verlassen (Karte bleibt bis erledigt oder „Passt so“): „Noch offen aus …“, ohne Grund-Zeile
  local place = ns.Departure and ns.Departure.Place(st.hub, st.away and "dat" or "acc") or st.hub or ""
  dep.title:SetText(string.format(L(st.away and "DEP_TITLE_AWAY" or "DEP_TITLE"), place))
  dep.reason:ClearAllPoints()
  dep.reason:SetPoint("TOPLEFT", dep.title, "BOTTOMLEFT", 0, -2)
  dep.reason:SetWidth(inner - 24)
  dep.reason:SetText(st.reason or "")
  dep.reason:SetShown(st.reason ~= nil)
  local h = CARD_PAD + math.ceil(dep.title:GetStringHeight() or 15) + 8
    + (st.reason and (2 + math.ceil(dep.reason:GetStringHeight() or 13)) or 0)
  releaseAll(dep.rows)
  local errand = ns.Departure and ns.Departure.errand
  for _, it in ipairs(st.items or {}) do
    local row = acquire(dep.rows, dep)
    row.item = it
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", dep, "TOPLEFT", CARD_PAD, -h)
    row:SetWidth(inner)
    ns.W.SetIcon(row.icon, Theme.Icon(DEP_ICON[it.kind] or "goto"), 16)
    row.icon:SetVertexColor(Theme.RGBA(it.warn and "warn" or "muted"))
    row.text:SetTextColor(Theme.RGBA(it.warn and "text" or "muted"))
    local canGo = it.warn and it.npc ~= nil and it.npc.wx ~= nil
    row.go:SetShown(canGo)
    if canGo then
      -- laufende Besorgung: Knopf gefüllt, sonst gold umrandet wie im Mockup
      row.go:SetStyle(errand and errand.kind == it.kind and "primary" or "secondary")
      if not (errand and errand.kind == it.kind) then row.go.label:SetTextColor(Theme.RGBA("gold")) end
    end
    local textW = inner - 26 - (canGo and 56 or 0)
    row.text:SetWidth(textW)
    row.text:SetText(it.text or "")
    local hasSub = it.sub ~= nil and it.sub ~= ""
    row.sub:SetWidth(textW)
    row.sub:SetText(it.sub or "")
    row.sub:SetShown(hasSub)
    local rh = 8 + math.ceil(row.text:GetStringHeight() or 14)
      + (hasSub and (2 + math.ceil(row.sub:GetStringHeight() or 13)) or 0) + 8
    rh = math.max(rh, canGo and 40 or 32)
    row:SetHeight(rh)
    h = h + rh
  end
  dep.okSep:ClearAllPoints()
  dep.okSep:SetPoint("TOPLEFT", dep, "TOPLEFT", CARD_PAD, -h)
  dep.okSep:SetWidth(inner)
  h = h + 8
  dep.okIcon:ClearAllPoints()
  dep.okIcon:SetPoint("TOPLEFT", dep, "TOPLEFT", CARD_PAD, -(h + 1))
  dep.okIcon:SetShown(st.ok ~= nil)
  dep.ok:ClearAllPoints()
  dep.ok:SetPoint("TOPLEFT", dep, "TOPLEFT", CARD_PAD + 19, -h)
  dep.ok:SetWidth(inner - 19 - dep.dismiss:GetWidth() - 8)
  dep.ok:SetText(st.ok or "")
  dep.dismiss:ClearAllPoints()
  dep.dismiss:SetPoint("TOPRIGHT", dep, "TOPRIGHT", -CARD_PAD, -(h - 4))
  h = h + math.max(math.ceil(dep.ok:GetStringHeight() or 13), 14) + CARD_PAD
  dep:SetHeight(h)
  dep:Show()
  return h
end

-- Gruppe: je Mitglied Name, Stufe · XP, Etikett (gleich/zurück/voraus/anderer Guide), darunter Schritt
-- oder seine Zähler. Klick auf ein Mitglied im selben Guide: dessen Schritt als Vorschau.
local PARTY_CHIP = { same = "turnin", behind = "warn", ahead = "gold", other = "muted" }
function GW:LayoutParty(rows, y, width)
  local card = self.partyCard
  local w = placeCard(self, card, y, width)
  local inner = w - 2 * CARD_PAD
  card.icon:ClearAllPoints()
  card.icon:SetPoint("TOPLEFT", CARD_PAD, -(CARD_PAD + 1))
  card.title:ClearAllPoints()
  card.title:SetPoint("TOPLEFT", CARD_PAD + 20, -CARD_PAD)
  card.title:SetText(L("PARTY_TITLE"))
  card.count:ClearAllPoints()
  card.count:SetPoint("TOPRIGHT", -CARD_PAD, -(CARD_PAD + 1))
  card.count:SetText(ns.Party.Count(rows))
  local h = CARD_PAD + 20 -- Kopfzeile wie die Abschnitte (SECTION_HEAD)
  releaseAll(card.rows)
  for _, r in ipairs(rows) do
    local row = acquire(card.rows, card)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -h)
    row:SetWidth(inner)
    row.name:SetText("|c" .. ns.Party.ClassHex(r.class) .. (r.name or "?") .. "|r")
    local meta = r.level and tostring(r.level) or ""
    if r.xp then meta = meta .. "  ·  " .. r.xp .. " %" end
    row.meta:SetText(meta)
    local label = ns.Party.Label(r)
    local token = PARTY_CHIP[r.status]
    row.chip:SetShown(label ~= nil)
    if label then
      row.chip.text:SetText(label)
      row.chip.text:SetTextColor(Theme.RGBA(token or "muted"))
      row.chip:SetWidth(math.ceil(row.chip.text:GetStringWidth() or 40) + 16)
      if token then row.chip:SetFill(token, token == "muted" and 0.12 or 0.14) else row.chip:SetFill("card", 0) end
    end
    row.name:SetWidth(math.min(math.ceil(row.name:GetStringWidth() or 80) + 2, inner - 120))
    local line = ns.Party.StepLine(r)
    row.line:SetWidth(inner)
    row.line:SetText(line or "")
    row.line:SetShown(line ~= nil)
    row.line:SetTextColor(Theme.RGBA((r.status == "same" or r.status == "behind" or r.status == "ahead") and "text" or "muted"))
    -- Vorschau nur im selben Guide und auf einem anderen Schritt
    row.preview = (r.status == "behind" or r.status == "ahead") and r.index or nil
    local rh = 9 + math.ceil(row.name:GetStringHeight() or 15) + 9
    if line then rh = rh + math.ceil(row.line:GetStringHeight() or 14) + 5 end
    row:SetHeight(rh)
    h = h + rh
  end
  h = h + CARD_PAD - 6
  card:SetHeight(h)
  card:Show()
  return h
end

-- Ruhestein-Hinweis (nur für den aktuellen Schritt, nicht in der Vorschau) bei y → neues y
function GW:LayoutHearthHint(vm, cur, y, width)
  local hint = not vm.isPreview
    and VM.HearthHint(ns.Hearth.CooldownLeft(), ns.Adapter:FindUpcomingHearth((cur or 1) - 1, 9))
  self.hearthShown = hint and true or false
  if hint then
    self.hearthText:ClearAllPoints()
    self.hearthText:SetPoint("TOPLEFT", self.content, "TOPLEFT", 14, -y)
    self.hearthText:SetWidth(width - 28)
    self.hearthText:SetText(hint)
    self.hearthText:Show()
    y = y + math.ceil(self.hearthText:GetStringHeight() or 14) + 10
  else
    self.hearthText:Hide()
  end
  return y
end

-- Abschlusskarte (Nutzerwunsch, wie Zygor): selbst geöffneter, fertiger Guide. Statt des letzten Schritts
-- „Guide abgeschlossen“, der nächste Guide und die Wege weiter: „Nächster Guide“ (wechselt in den offenen Tab),
-- „Schritte ansehen“ (Schrittliste mit Stand) und RestedXPs eigenes Feedback (die Guides sind von RestedXP).
function GW:BuildFinishedCard(content)
  local c = W.Panel(content, Theme.RADIUS.card, "card", "turnin")
  c:SetBorder("turnin", 0.35)
  c.icon = c:CreateTexture(nil, "ARTWORK")
  ns.W.SetIcon(c.icon, Theme.Icon("done"), 16)
  c.icon:SetVertexColor(Theme.RGBA("turnin"))
  c.title = W.Text(c, 13, "semibold", "heading")
  c.text = W.Text(c, 12, "regular", "text")
  c.text:SetJustifyH("LEFT")
  c.nextLine = W.Text(c, 12, "regular", "muted")
  c.nextLine:SetJustifyH("LEFT")
  c.thanks = W.Text(c, 11, "regular", "muted")
  c.thanks:SetJustifyH("LEFT")
  c.go = W.FollowOpacity(W.Button(c, L("NEXT_GUIDE"), "primary", function(btn)
    if c.hasNext then ns.Adapter:LoadNextGuide() elseif ns.GuideMenu then ns.GuideMenu:Open(btn) end
  end))
  c.steps = W.FollowOpacity(W.Button(c, L("FINISHED_STEPS"), "secondary", function(btn)
    if ns.StepList then ns.StepList:Toggle(btn) end
  end))
  c.feedback = CreateFrame("Button", nil, c)
  c.feedback.label = W.Text(c.feedback, 11, "regular", "muted")
  c.feedback.label:SetPoint("LEFT")
  c.feedback:SetScript("OnEnter", function(b) b.label:SetTextColor(Theme.RGBA("gold")) end)
  c.feedback:SetScript("OnLeave", function(b) b.label:SetTextColor(Theme.RGBA("muted")) end)
  c.feedback:SetScript("OnClick", function() ns.Adapter:OpenFeedback() end)
  c:Hide()
  self.finishedCard = c
end

local function fitButton(b)
  b:SetWidth(math.ceil((b.label:GetStringWidth() or 80) + 28))
end

function GW:LayoutFinished(fin, y, width)
  local c = self.finishedCard
  local w = placeCard(self, c, y, width)
  local inner = w - 2 * CARD_PAD
  c.icon:ClearAllPoints()
  c.icon:SetPoint("TOPLEFT", CARD_PAD, -(CARD_PAD + 1))
  c.title:ClearAllPoints()
  c.title:SetPoint("TOPLEFT", CARD_PAD + 24, -CARD_PAD)
  c.title:SetWidth(inner - 24)
  c.title:SetText(L("GUIDE_FINISHED"))
  local h = CARD_PAD + math.ceil(c.title:GetStringHeight() or 16) + 8
  c.text:ClearAllPoints()
  c.text:SetPoint("TOPLEFT", CARD_PAD, -h)
  c.text:SetWidth(inner)
  c.text:SetText(string.format(L("FINISHED_TEXT"), fin.title or ""))
  h = h + math.ceil(c.text:GetStringHeight() or 14) + 4
  c.hasNext = fin.nextTitle ~= nil
  c.nextLine:SetShown(c.hasNext)
  if c.hasNext then
    c.nextLine:ClearAllPoints()
    c.nextLine:SetPoint("TOPLEFT", CARD_PAD, -h)
    c.nextLine:SetWidth(inner)
    c.nextLine:SetText(string.format(L("FINISHED_NEXT"), fin.nextTitle))
    h = h + math.ceil(c.nextLine:GetStringHeight() or 14) + 4
  end
  h = h + 8
  c.go:SetLabel(c.hasNext and L("NEXT_GUIDE") or L("CHOOSE_GUIDE"))
  fitButton(c.go)
  c.go:ClearAllPoints()
  c.go:SetPoint("TOPLEFT", c, "TOPLEFT", CARD_PAD, -h)
  fitButton(c.steps)
  c.steps:ClearAllPoints()
  c.steps:SetPoint("LEFT", c.go, "RIGHT", 8, 0)
  h = h + 28 + 10
  c.thanks:ClearAllPoints()
  c.thanks:SetPoint("TOPLEFT", CARD_PAD, -h)
  c.thanks:SetWidth(inner)
  c.thanks:SetText(L("FINISHED_THANKS"))
  h = h + math.ceil(c.thanks:GetStringHeight() or 13) + 4
  local fb = ns.Adapter:Can("feedback")
  c.feedback:SetShown(fb)
  if fb then
    c.feedback.label:SetText(L("FINISHED_FEEDBACK"))
    c.feedback:SetSize(math.ceil(c.feedback.label:GetStringWidth() or 120) + 4, 18)
    c.feedback:ClearAllPoints()
    c.feedback:SetPoint("TOPLEFT", c, "TOPLEFT", CARD_PAD, -h)
    h = h + 18
  end
  h = h + CARD_PAD
  c:SetHeight(h)
  c:Show()
  return h
end
