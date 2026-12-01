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
