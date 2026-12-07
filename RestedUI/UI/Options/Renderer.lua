local ADDON, ns = ...

-- Baut Seiten des Optionsfensters aus RestedUIs eigenem Modell (OwnOptions) und aus
-- RestedXPs AceConfig-Tabelle (AceModel). Jede Seite = Liste von Steuerelementen untereinander.
local R = {}
ns.OptionRenderer = R

local C, AM, OO = ns.OptionControls, ns.AceModel, ns.OwnOptions
local Theme = ns.Theme
local W = ns.W

-- Symbol und Farbe der RestedXP-Aktionskacheln (Schlüssel aus RestedXPs SettingsPanel.lua).
-- Discord: offizielles Symbol weiß auf Blurple (Discord-Markenrichtlinien: nicht umfärben).
local ACTION_STYLE = {
  discordButton = { icon = "discord", color = "discord", iconColor = "white", solidTile = true },
  importGuidesButton = { icon = "import", color = "teal" },
  feedbackButton = { icon = "feedback", color = "warn" },
  splashUI = { icon = "sliders", color = "zeppelin" },
}
local GAP = 4

-- RestedXP-Regler für Fenster, die RestedUI ausblendet (CurseForge: „die Skalierung unter Look and feel ändert
-- nur RestedXPs Fenster“): RestedXPs Regler bleibt, darunter der Weg zu RestedUIs eigenem
local RXP_NOTES = {
  windowScale = { text = "RXP_NOTE_WINDOW_SCALE", section = "OPT_SEC_WINDOW", item = "SCALE" },
  arrowScale = { text = "RXP_NOTE_ARROW_SCALE", section = "OPT_SEC_NAV", item = "OPT_ARROW_SCALE" },
}
local function rxpNote(key)
  local n = RXP_NOTES[key]
  if not n then return nil end
  local L = ns.L
  return L[n.text]:format(L[n.item], L[n.section])
end

-- Andere RestedXP-Fenster benachrichtigen, ohne dass unser eigenes doppelt neu baut
local function notify()
  if ns.OptionsWindow then ns.OptionsWindow.suppress = true end
  pcall(ns.Adapter.NotifyRXPOptions, ns.Adapter)
  if ns.OptionsWindow then ns.OptionsWindow.suppress = false end
end

-- Seite: Container + Steuerelemente; Höhe wächst mit
local function newPage(parent, width)
  local page = CreateFrame("Frame", nil, parent)
  page:SetWidth(width)
  page.controls, page.y = {}, 0
  function page:Add(control, extraGap)
    control:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -self.y)
    self.y = self.y + control:GetHeight() + GAP + (extraGap or 0)
    self.controls[#self.controls + 1] = control
    self:SetHeight(self.y + 8)
    return control
  end
  function page:RefreshValues()
    for _, c in ipairs(self.controls) do pcall(c.Refresh, c) end
  end
  return page
end
R.NewPage = newPage

-- Eigene Einstellungen ------------------------------------------------------------
-- style "popover" (Zahnrad): Schrift als Segmente, andere Stufenwerte als −/+
function R:AddOwnItem(page, it, style)
  local db, L = ns.db, ns.L
  local width = page:GetWidth()
  local function get() return OO.Get(db, it.path) end
  local function set(v)
    -- erst nach Bestätigung speichern, dann neu laden (Aussehen)
    if it.confirm then
      -- Maßstab ist, was gerade wirkt (it.active), nicht der gespeicherte Wert: nach einem Profilwechsel
      -- mit abgebrochenem Reload unterscheiden sich beide
      local live = it.active and it.active() or get()
      if v == live then
        if v ~= get() then OO.Set(db, it.path, v) end
        page:RefreshValues()
        return
      end
      ns.AskReload(L[it.confirm], function() OO.Set(db, it.path, v) end, function() page:RefreshValues() end)
      page:RefreshValues()
      return
    end
    OO.Set(db, it.path, v)
    if it.onChange then pcall(it.onChange, v) end
    page:RefreshValues()
    -- beide Oberflächen zeigen immer denselben Stand
    if ns.GuideWindow and ns.GuideWindow.UpdateSettings then ns.GuideWindow:UpdateSettings() end
    local OW = ns.OptionsWindow
    if OW and OW.page and OW.page ~= page and OW.frame and OW.frame:IsShown() then OW.page:RefreshValues() end
  end
  local text = L[it.label]
  -- Erklärtext für den Tooltip (Spieltest: zu jeder Einstellung)
  local descKey = it.label .. "_DESC"
  local desc = (L[descKey] ~= descKey) and L[descKey] or nil
  local c = self:BuildOwnControl(page, it, style, text, desc, get, set, width)
  -- wirkt gerade nichts (Pfeil bzw. Navigation aus): ausgegraut; Umschalten liest die Seite neu
  if c and it.needs then
    local refresh = c.Refresh
    function c:Refresh()
      refresh(self)
      self:SetEnabled(R.NeedsMet(it.needs))
    end
    c:Refresh()
  end
  return c
end

-- "arrow": nur mit dem RestedUI-Pfeil; "route": Pfeil oder Weg auf der Karte (Routen-Einstellungen)
function R.NeedsMet(needs)
  local nav = ns.db.nav
  if needs == "arrow" then return nav.arrow and true or false end
  if needs == "route" then return (nav.arrow or nav.mapLine) and true or false end
  return true
end

function R:BuildOwnControl(page, it, style, text, desc, get, set, width)
  if style == "popover" and it.kind == "cycle" then
    if #(it.values or {}) <= 3 then
      local function entries()
        local out = {}
        for _, v in ipairs(it.values) do out[#out + 1] = { value = v, text = it.display and it.display(v) or tostring(v) } end
        return out
      end
      -- gleiche Steuerelemente im Popover und im Optionsfenster
      return page:Add(C.Segmented(page, width, text, desc, entries, get, set, 168))
    end
    local function step(v, dir) return OO.Step(it.values, v, dir) end
    return page:Add(C.Stepper(page, width, text, desc, step, it.display, get, set))
  end
  -- Auswahlliste mit Werten zur Laufzeit (Schriftart: LibSharedMedia kann jederzeit Schriften nachmelden)
  if it.kind == "select" then
    local function entries()
      local list = type(it.values) == "function" and it.values() or it.values or {}
      local out = {}
      for _, v in ipairs(list) do
        out[#out + 1] = type(v) == "table" and v or { value = v, text = it.display and it.display(v) or tostring(v) }
      end
      return out
    end
    return page:Add(C.Select(page, width, text, desc, entries, get, set))
  end
  if it.kind == "toggle" then
    return page:Add(C.Toggle(page, width, text, desc, get, set))
  elseif it.kind == "cycle" then
    local function entries()
      local out = {}
      for _, v in ipairs(it.values or {}) do out[#out + 1] = { value = v, text = it.display and it.display(v) or tostring(v) } end
      return out
    end
    return page:Add(C.Select(page, width, text, desc, entries, get, set))
  elseif it.kind == "range" then
    -- beim Ziehen speichern und anwenden; Loslassen gleicht beide Oberflächen ab
    local function live(v)
      OO.Set(ns.db, it.path, v)
      if it.onChange then pcall(it.onChange, v) end
    end
    return page:Add(C.Range(page, width, text, desc, it.min, it.max, it.step, get, set, it.format, live))
  elseif it.kind == "action" then
    return page:Add(C.Button(page, width, text, desc, function() pcall(it.run); page:RefreshValues() end))
  elseif it.kind == "color" then
    -- beim Ziehen nur speichern (der Pfeil liest es laufend); Melden und Abgleich einmal beim Schließen
    local function rgb() return it.rgb(get()) end
    local function live(r, g, b)
      OO.Set(ns.db, it.path, ns.Theme.RGBHex(r, g, b))
      page:RefreshValues()
    end
    return page:Add(C.Color(page, width, text, desc, false, rgb, live, function() set(get()) end))
  end
end

function R:RenderOwnSection(parent, width, section)
  local page = newPage(parent, width)
  page:Add(C.Header(page, width, ns.L[section.title]))
  -- ohne Questie: kurz sagen, was Questie hier zusätzlich bringt (kein Muss)
  if (section.key == "quest" or section.key == "nav") and ns.QuestData and not ns.QuestData:HasQuestie() then
    page:Add(C.Text(page, width, ns.L.QUESTIE_HINT), 4)
  end
  for _, it in ipairs(section.items) do self:AddOwnItem(page, it, "popover") end
  return page
end

-- RestedXP (AceConfig) --------------------------------------------------------------
local function entriesOf(opts, path, opt)
  local values = AM.Eval(opts, path, opt, "values") or {}
  local out = {}
  local sorting = AM.Eval(opts, path, opt, "sorting")
  if type(sorting) == "table" then
    for _, k in ipairs(sorting) do out[#out + 1] = { value = k, text = tostring(values[k] or k) } end
  else
    for k, v in pairs(values) do out[#out + 1] = { value = k, text = tostring(v) } end
    table.sort(out, function(a, b) return a.text < b.text end)
  end
  return out
end

-- Struktur einer RestedXP-Seite (sichtbare Elemente + gesperrt-Zustand): nur wenn sie sich
-- ändert, wird die Seite neu gebaut; sonst nur Werte neu lesen (kein Springen, kein Leck)
local function structSig(app, opts, path, out)
  out = out or {}
  for _, c in ipairs(AM.Children(opts, path, app)) do
    out[#out + 1] = tostring(c.key) .. (AM.IsDisabled(opts, c.path, c.option) and "-" or "+")
    if c.option.type == "group" then structSig(app, opts, c.path, out) end
  end
  return out
end
R.StructSig = function(app, opts, path) return table.concat(structSig(app, opts, path), ",") end

local function rebuildIfNeeded(page)
  if page.sigFn and page.sigFn() == page.sig then
    page:RefreshValues()
  elseif page.Rebuild then
    page:Rebuild()
  else
    page:RefreshValues()
  end
end

function R:SetRXP(page, app, opts, path, opt, ...)
  local status, text = AM.Set(app, opts, path, opt, ...)
  local args = { n = select("#", ...), ... }
  if status == "confirm" then
    StaticPopupDialogs["RESTEDUI_CONFIRM"] = {
      text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
      preferredIndex = 3,
      OnAccept = function()
        AM.Commit(app, opts, path, opt, unpack(args, 1, args.n))
        notify()
        rebuildIfNeeded(page)
      end,
      -- abgelehnt: Steuerelement zeigt wieder den echten Wert
      OnCancel = function() page:RefreshValues() end,
    }
    StaticPopup_Show("RESTEDUI_CONFIRM", tostring(text))
    return
  elseif status == "invalid" then
    print("RestedXP: " .. tostring(text))
  elseif status == "error" and ns.ReportError then
    ns.ReportError(text)
  end
  notify()
  -- set kann Geschwisterwerte, hidden und disabled ändern
  rebuildIfNeeded(page)
end

function R:AddRXPOption(page, app, opts, path, opt)
  local width = page:GetWidth()
  local kind = AM.Kind(opt)
  local name = AM.Eval(opts, path, opt, "name") or path[#path]
  local desc = AM.Eval(opts, path, opt, "desc")
  local function get(...) return AM.Get(app, opts, path, opt, ...) end
  local function set(...) self:SetRXP(page, app, opts, path, opt, ...) end
  local c, note
  if kind == "header" then
    c = page:Add(C.Header(page, width, name))
  elseif kind == "description" then
    c = page:Add(C.Text(page, width, name, tonumber(opt.fontSize) or (opt.fontSize == "large" and 14) or 12))
  elseif kind == "toggle" then
    c = page:Add(C.Toggle(page, width, name, desc, get, set))
  elseif kind == "range" then
    local min = opt.softMin or opt.min or 0
    local max = opt.softMax or opt.max or 1
    local step = opt.bigStep or opt.step or 0.01
    local fmt = opt.isPercent and function(v) return math.floor(v * 100 + 0.5) .. " %" end or nil
    -- beim Ziehen nur setzen (RestedXP wendet es an); Melden und ggf. Neuaufbau beim Loslassen
    local function live(v) pcall(AM.Set, app, opts, path, opt, v) end
    c = page:Add(C.Range(page, width, name, desc, min, max, step, get, set, fmt, live))
    note = rxpNote(path[#path])
  elseif kind == "select" then
    c = page:Add(C.Select(page, width, name, desc, function() return entriesOf(opts, path, opt) end, get, set))
  elseif kind == "multiselect" then
    c = page:Add(C.Multi(page, width, name, desc, function() return entriesOf(opts, path, opt) end, get, set))
  elseif kind == "input" then
    c = page:Add(C.Input(page, width, name, desc, get, set, opt.multiline))
  elseif kind == "execute" then
    c = page:Add(C.Button(page, width, name, desc, function() set() end))
  elseif kind == "color" then
    -- beim Ziehen im Farbwähler nur setzen; Benachrichtigen/Neuaufbau einmal beim Schließen
    local function live(...)
      AM.Set(app, opts, path, opt, ...)
      page:RefreshValues()
    end
    local function done() notify(); rebuildIfNeeded(page) end
    c = page:Add(C.Color(page, width, name, desc, opt.hasAlpha, get, live, done))
  elseif kind == "keybinding" then
    c = page:Add(C.Keybind(page, width, name, desc, get, set))
  elseif kind == "group" then
    page:Add(C.Header(page, width, name))
    for _, child in ipairs(AM.Children(opts, path, app)) do self:AddRXPOption(page, app, opts, child.path, child.option) end
    return
  else
    c = page:Add(C.Unsupported(page, width, name))
  end
  if c and AM.IsDisabled(opts, path, opt) then c:SetEnabled(false) end
  if note then page:Add(C.Text(page, width, note, 11)) end
end

-- Eine Seite für einen RestedXP-Reiter (path = {tabKey}); baut sich bei Strukturänderung neu
function R:RenderRXPGroup(parent, width, app, opts, path)
  local page = newPage(parent, width)
  function page.Rebuild()
    if page.onRebuild then page.onRebuild() end
  end
  page.sigFn = function() return R.StructSig(app, opts, path) end
  page.sig = page.sigFn()
  for _, child in ipairs(AM.Children(opts, path, app)) do
    local ok, err = pcall(self.AddRXPOption, self, page, app, opts, child.path, child.option)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
  return page
end

-- Schnellzugriff -------------------------------------------------------------------
function R:RenderQuick(parent, width)
  local page = newPage(parent, width)
  function page.Rebuild() if page.onRebuild then page.onRebuild() end end
  local app, opts = ns.Adapter:GetRXPOptions()
  -- RestedXPs Aktionen oberhalb der Reiter (Guides importieren, Feedback, Discord …)
  if opts then
    local actions = {}
    for _, c in ipairs(AM.Children(opts, {}, app)) do
      if c.option.type ~= "group" then actions[#actions + 1] = c end
    end
    if #actions > 0 then
      page:Add(C.Header(page, width, ns.L.OPT_RESTEDXP))
      -- Knöpfe als Kacheln (Name + Beschreibung), andere Arten wie gewohnt
      local cards, other = {}, {}
      for _, c in ipairs(actions) do
        if AM.Kind(c.option) == "execute" then
          local path, opt = c.path, c.option
          cards[#cards + 1] = {
            name = AM.Eval(opts, path, opt, "name") or tostring(c.key),
            desc = AM.Eval(opts, path, opt, "desc"),
            onClick = function() self:SetRXP(page, app, opts, path, opt) end,
            disabled = AM.IsDisabled(opts, path, opt),
            icon = Theme.Icon((ACTION_STYLE[c.key] or {}).icon or "gear"),
            color = (ACTION_STYLE[c.key] or {}).color,
            iconColor = (ACTION_STYLE[c.key] or {}).iconColor,
            solidTile = (ACTION_STYLE[c.key] or {}).solidTile,
          }
        else
          other[#other + 1] = c
        end
      end
      if #cards > 0 then page:Add(C.ActionGrid(page, width, cards), 6) end
      for _, c in ipairs(other) do pcall(self.AddRXPOption, self, page, app, opts, c.path, c.option) end
    end
  end
  page:Add(C.Header(page, width, ns.L.OPT_QUICK))
  for _, q in ipairs(OO.QuickItems()) do
    if q.source == "own" then
      local it = OO.Find(q.key)
      if it then self:AddOwnItem(page, it, "popover") end
    elseif opts then
      local tab = opts.args and opts.args[q.path[1]]
      local opt = tab and tab.args and tab.args[q.path[2]]
      if opt then pcall(self.AddRXPOption, self, page, app, opts, q.path, opt) end
    end
  end
  return page
end

-- Übersprungene Quests --------------------------------------------------------------
-- Info: Logo, Name, Version, „Created by ego26“, kurze Beschreibung, Voraussetzungen, Danksagungen
function R:RenderInfo(parent, width)
  local L = ns.L
  local page = newPage(parent, width)
  function page.Rebuild() if page.onRebuild then page.onRebuild() end end
  local hero = CreateFrame("Frame", nil, page)
  hero:SetSize(width, 76)
  local logo = hero:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(Theme.TEX.logo)
  logo:SetSize(64, 64)
  logo:SetPoint("LEFT", 0, 0)
  local name = W.Text(hero, 20, "bold", "text")
  name:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -6)
  name:SetText("RestedUI")
  local ver = W.Text(hero, 12, "regular", "muted")
  ver:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
  ver:SetText(string.format(L.INFO_VERSION, ns.Version()))
  local by = W.Text(hero, 12, "semibold", "gold")
  by:SetPoint("TOPLEFT", ver, "BOTTOMLEFT", 0, -4)
  by:SetText(L.INFO_BY)
  page:Add(hero, 6)
  page:Add(C.Text(page, width, L.INFO_ABOUT))
  page:Add(C.Header(page, width, L.INFO_REQUIRES))
  page:Add(C.Text(page, width, L.INFO_REQUIRES_TEXT))
  page:Add(C.Header(page, width, L.INFO_CREDITS))
  page:Add(C.Text(page, width, L.INFO_CREDITS_TEXT))
  page:Add(C.Text(page, width, L.INFO_LICENSE))
  return page
end

function R:RenderSkipped(parent, width)
  local page = newPage(parent, width)
  function page.Rebuild() if page.onRebuild then page.onRebuild() end end
  page:Add(C.Header(page, width, ns.L.OPT_SKIPPED))
  local ids = {}
  for id in pairs(ns.cdb and ns.cdb.skippedQuests or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  if #ids == 0 then
    page:Add(C.Text(page, width, ns.L.OPT_NONE))
    return page
  end
  for _, id in ipairs(ids) do
    local q = ns.QuestData and ns.QuestData:GetQuest(id)
    local text = (q and q.name or "?") .. "  (" .. id .. ")"
    local row = C.Button(page, width, ns.L.OPT_RELEASE .. ": " .. text, nil, function()
      if ns.QuestService and ns.QuestService.deps then ns.QuestService:UnskipOne(id) end
      page.Rebuild()
    end)
    page:Add(row)
  end
  page:Add(C.Button(page, width, ns.L.OPT_RELEASE_ALL, nil, function()
    if ns.QuestService and ns.QuestService.deps then ns.QuestService:Unskip() end
    page.Rebuild()
  end), 6)
  return page
end
