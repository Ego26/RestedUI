local ADDON, ns = ...

-- Baut Seiten des Optionsfensters aus RestedUIs eigenem Modell (OwnOptions) und aus
-- RestedXPs AceConfig-Tabelle (AceModel). Jede Seite = Liste von Steuerelementen untereinander.
local R = {}
ns.OptionRenderer = R

local C, AM, OO = ns.OptionControls, ns.AceModel, ns.OwnOptions
local GAP = 4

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
function R:AddOwnItem(page, it)
  local db, L = ns.db, ns.L
  local width = page:GetWidth()
  local function get() return OO.Get(db, it.path) end
  local function set(v)
    OO.Set(db, it.path, v)
    if it.onChange then pcall(it.onChange, v) end
    page:RefreshValues()
    if ns.GuideWindow and ns.GuideWindow.UpdateSettings then ns.GuideWindow:UpdateSettings() end
  end
  local text = L[it.label]
  if it.kind == "toggle" then
    return page:Add(C.Toggle(page, width, text, nil, get, set))
  elseif it.kind == "cycle" then
    local function entries()
      local out = {}
      for _, v in ipairs(it.values or {}) do out[#out + 1] = { value = v, text = it.display and it.display(v) or tostring(v) } end
      return out
    end
    return page:Add(C.Select(page, width, text, nil, entries, get, set))
  elseif it.kind == "range" then
    return page:Add(C.Range(page, width, text, nil, it.min, it.max, it.step, get, set, it.format))
  elseif it.kind == "action" then
    return page:Add(C.Button(page, width, text, nil, function() pcall(it.run); page:RefreshValues() end))
  end
end

function R:RenderOwnSection(parent, width, section)
  local page = newPage(parent, width)
  page:Add(C.Header(page, width, ns.L[section.title]))
  for _, it in ipairs(section.items) do self:AddOwnItem(page, it) end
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

function R:SetRXP(page, app, opts, path, opt, ...)
  local status, text = AM.Set(app, opts, path, opt, ...)
  local args = { n = select("#", ...), ... }
  if status == "confirm" then
    StaticPopupDialogs["RESTEDUI_CONFIRM"] = {
      text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
      OnAccept = function()
        AM.Commit(app, opts, path, opt, unpack(args, 1, args.n))
        notify()
        if page.Rebuild then page:Rebuild() end
      end,
    }
    StaticPopup_Show("RESTEDUI_CONFIRM", tostring(text))
    return
  elseif status == "invalid" then
    print("RestedXP: " .. tostring(text))
  elseif status == "error" and ns.ReportError then
    ns.ReportError(text)
  end
  notify()
  -- set kann Geschwisterwerte, hidden und disabled ändern → Seite neu aufbauen
  if page.Rebuild then page:Rebuild() else page:RefreshValues() end
end

function R:AddRXPOption(page, app, opts, path, opt)
  local width = page:GetWidth()
  local kind = AM.Kind(opt)
  local name = AM.Eval(opts, path, opt, "name") or path[#path]
  local desc = AM.Eval(opts, path, opt, "desc")
  local function get(...) return AM.Get(app, opts, path, opt, ...) end
  local function set(...) self:SetRXP(page, app, opts, path, opt, ...) end
  local c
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
    c = page:Add(C.Range(page, width, name, desc, min, max, step, get, set, fmt))
  elseif kind == "select" then
    c = page:Add(C.Select(page, width, name, desc, function() return entriesOf(opts, path, opt) end, get, set))
  elseif kind == "multiselect" then
    c = page:Add(C.Multi(page, width, name, desc, function() return entriesOf(opts, path, opt) end, get, set))
  elseif kind == "input" then
    c = page:Add(C.Input(page, width, name, desc, get, set, opt.multiline))
  elseif kind == "execute" then
    c = page:Add(C.Button(page, width, name, desc, function() set() end))
  elseif kind == "color" then
    c = page:Add(C.Color(page, width, name, desc, opt.hasAlpha, get, set))
  elseif kind == "keybinding" then
    c = page:Add(C.Keybind(page, width, name, desc, get, set))
  elseif kind == "group" then
    page:Add(C.Header(page, width, name))
    for _, child in ipairs(AM.Children(opts, path, app)) do self:AddRXPOption(page, app, opts, child.path, child.option) end
    return
  else
    c = page:Add(C.Unsupported(page, width, name))
  end
  if c and AM.Eval(opts, path, opt, "disabled") then c:SetEnabled(false) end
end

-- Eine Seite für einen RestedXP-Reiter (path = {tabKey}); baut sich bei Änderungen neu
function R:RenderRXPGroup(parent, width, app, opts, path)
  local page = newPage(parent, width)
  function page.Rebuild()
    if page.onRebuild then page.onRebuild() end
  end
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
  page:Add(C.Header(page, width, ns.L.OPT_QUICK))
  local app, opts = ns.Adapter:GetRXPOptions()
  for _, q in ipairs(OO.QuickItems()) do
    if q.source == "own" then
      local it = OO.Find(q.key)
      if it then self:AddOwnItem(page, it) end
    elseif opts then
      local tab = opts.args and opts.args[q.path[1]]
      local opt = tab and tab.args and tab.args[q.path[2]]
      if opt then pcall(self.AddRXPOption, self, page, app, opts, q.path, opt) end
    end
  end
  return page
end

-- Übersprungene Quests --------------------------------------------------------------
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
    local q = ns.QuestieData and ns.QuestieData:GetQuest(id)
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
