local ADDON, ns = ...

-- Event-Namen des RestedUI-Busses ----------------------------------------
ns.E = {}
for _, name in ipairs({ "GUIDE_CHANGED", "STEP_CHANGED", "TASKS_UPDATED", "ADAPTER_READY", "ADAPTER_FAILED" }) do
  ns.E[name] = name
end

-- Event-Bus --------------------------------------------------------------
local listeners = {}

local function report(err)
  if type(geterrorhandler) == "function" then
    geterrorhandler()(err)
  else
    print("RestedUI error: " .. tostring(err))
  end
end

function ns.On(event, fn)
  local list = listeners[event]
  if not list then
    list = {}
    listeners[event] = list
  end
  for i = 1, #list do
    if list[i] == fn then return end
  end
  list[#list + 1] = fn
end

function ns.Off(event, fn)
  local list = listeners[event]
  if not list then return end
  for i = #list, 1, -1 do
    if list[i] == fn then table.remove(list, i) end
  end
end

function ns.Fire(event, ...)
  local list = listeners[event]
  if not list then return end
  -- Kopie, damit On/Off während des Feuerns nichts durcheinanderbringt
  local copy = {}
  for i = 1, #list do copy[i] = list[i] end
  for i = 1, #copy do
    local ok, err = pcall(copy[i], ...)
    if not ok then report(err) end
  end
end

-- SavedVariables ---------------------------------------------------------
local function deepCopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = deepCopy(x) end
  return t
end

function ns.ApplyDefaults(tbl, defaults)
  for k, v in pairs(defaults) do
    if tbl[k] == nil then
      tbl[k] = deepCopy(v)
    elseif type(v) == "table" and type(tbl[k]) == "table" then
      ns.ApplyDefaults(tbl[k], v)
    end
  end
  return tbl
end

ns.DEFAULTS = {
  window = { point = { "RIGHT", "UIParent", "RIGHT", -40, 0 }, scale = 1, locked = false, collapsed = false, shown = true },
  focus = { enabled = false, point = { "TOP", "UIParent", "TOP", 0, -14 } },
  showRXPWindow = false,
  failNoticeForVersion = nil,
}
ns.CDEFAULTS = {}

-- Slash-Befehle ------------------------------------------------------------
local SLASH_ACTIONS = { focus = true, rxp = true, reset = true, help = true }

function ns.ParseSlash(msg)
  local cmd = tostring(msg or ""):match("^%s*(%S*)") or ""
  cmd = cmd:lower()
  if cmd == "" then return "toggle" end
  if SLASH_ACTIONS[cmd] then return cmd end
  return "help"
end

function ns.SetRXPWindowShown(show)
  ns.db.showRXPWindow = show and true or false
  if ns.Adapter and ns.Adapter:IsReady() then
    ns.Adapter:SetRXPWindowVisible(ns.db.showRXPWindow)
  end
  if ns.GuideWindow and ns.GuideWindow.UpdateSettings then ns.GuideWindow:UpdateSettings() end
end

function ns.HandleSlash(msg)
  local action = ns.ParseSlash(msg)
  if not (ns.Adapter and ns.Adapter:IsReady()) and action ~= "help" then
    print(string.format(ns.L.FAIL_NOTICE, ns.Adapter and ns.Adapter:GetRXPVersion() or "?"))
    return
  end
  if action == "toggle" then
    ns.GuideWindow:Toggle()
  elseif action == "focus" then
    ns.FocusBar:SetEnabled(not ns.db.focus.enabled)
  elseif action == "rxp" then
    ns.SetRXPWindowShown(not ns.db.showRXPWindow)
  elseif action == "reset" then
    ns.GuideWindow:ResetPosition()
    ns.FocusBar:ResetPosition()
  else
    for line in tostring(ns.L.HELP):gmatch("[^\n]+") do print(line) end
  end
end

function RestedUI_ToggleFocus()
  if not (ns.Adapter and ns.Adapter:IsReady()) then return end
  if ns.FocusBar and ns.db then ns.FocusBar:SetEnabled(not ns.db.focus.enabled) end
end

-- Start ----------------------------------------------------------------------
function ns.Start()
  RestedUIDB = RestedUIDB or {}
  RestedUICharDB = RestedUICharDB or {}
  ns.db = ns.ApplyDefaults(RestedUIDB, ns.DEFAULTS)
  ns.cdb = ns.ApplyDefaults(RestedUICharDB, ns.CDEFAULTS)

  local ok, reason = ns.Adapter:Init()
  if not ok then
    local version = ns.Adapter:GetRXPVersion()
    if ns.db.failNoticeForVersion ~= version then
      print(string.format(ns.L.FAIL_NOTICE, version) .. " [" .. tostring(reason) .. "]")
      ns.db.failNoticeForVersion = version
    end
    return false
  end

  if ns.Adapter:IsRXPHiddenByUser() then
    print(ns.L.RXP_HIDDEN_HINT)
  end

  local started, err = pcall(function()
    ns.GuideWindow:Create()
    if ns.db.focus.enabled then ns.FocusBar:SetEnabled(true) end
    ns.Adapter:SetRXPWindowVisible(ns.db.showRXPWindow)
    ns.GuideWindow:Refresh()
  end)
  if not started then
    -- Anti-Ziel 1: niemand soll ohne Guide dastehen
    pcall(ns.Adapter.SetRXPWindowVisible, ns.Adapter, true)
    report(err)
    return false
  end
  return true
end

if CreateFrame then
  local loader = CreateFrame("Frame")
  loader:RegisterEvent("PLAYER_LOGIN")
  loader:SetScript("OnEvent", function() ns.Start() end)
end

BINDING_HEADER_RESTEDUI = "RestedUI"
BINDING_NAME_RESTEDUI_FOCUS = ns.L.BINDING_FOCUS

if SlashCmdList then
  SLASH_RESTEDUI1 = "/rui"
  SLASH_RESTEDUI2 = "/restedui"
  SlashCmdList.RESTEDUI = ns.HandleSlash
end
