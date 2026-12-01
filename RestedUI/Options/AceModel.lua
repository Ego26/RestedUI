local ADDON, ns = ...

-- Reines Modell für AceConfig-3.0-Optionstabellen (Regeln wie AceConfigDialog-3.0):
-- Vererbung, info-Tabelle, Funktions-/Methodenwerte, Sortierung, get/set/validate/confirm.
local AM = { appName = "RestedXP Guides" }
ns.AceModel = AM

local INHERITED = { get = true, set = true, func = true, confirm = true, validate = true,
                    disabled = true, hidden = true, handler = true }
local LITERAL = { name = true, desc = true, icon = true, usage = true, width = true, image = true, fontSize = true }
local KINDS = { toggle = true, range = true, select = true, multiselect = true, input = true, execute = true,
                color = true, header = true, description = true, keybinding = true, group = true }

-- Knoten entlang des Pfads (Wurzel zuerst)
local function chain(options, path)
  local nodes, node = { options }, options
  for _, k in ipairs(path) do
    node = node and node.args and node.args[k]
    nodes[#nodes + 1] = node
  end
  return nodes
end

function AM.Member(options, path, key)
  if not INHERITED[key] then
    local nodes = chain(options, path)
    local leaf = nodes[#nodes]
    return leaf and leaf[key]
  end
  local value
  for _, n in ipairs(chain(options, path)) do
    if n and n[key] ~= nil then value = n[key] end
  end
  return value
end

function AM.Info(appName, options, path, option)
  local info = { options = options, appName = appName, arg = option and option.arg,
                 option = option, type = option and option.type, uiType = "dialog", uiName = "RestedUI-1.0" }
  info[0] = appName
  for i, k in ipairs(path) do info[i] = k end
  info.handler = AM.Member(options, path, "handler")
  return info
end

-- Wert eines Members auswerten → ok, ...Rückgaben
local function evalRaw(appName, options, path, option, key, ...)
  local v = INHERITED[key] and AM.Member(options, path, key) or option[key]
  if type(v) == "function" then
    return pcall(v, AM.Info(appName, options, path, option), ...)
  elseif type(v) == "string" and not LITERAL[key] then
    local handler = AM.Member(options, path, "handler")
    local method = type(handler) == "table" and handler[v]
    if type(method) == "function" then
      return pcall(method, handler, AM.Info(appName, options, path, option), ...)
    end
    return true, v
  end
  return true, v
end

local function pack(ok, ...)
  if not ok then return nil end
  return ...
end

-- Name/Beschreibung: RestedXPs deutsche Texte mit Umlauten (ns.Umlaut, Spieltest)
local TEXT_KEYS = { name = true, desc = true }
local function umlaut(key, v, ...)
  if TEXT_KEYS[key] and type(v) == "string" and ns.Umlaut then return ns.Umlaut.Fix(v), ... end
  return v, ...
end

function AM.Eval(options, path, option, key, ...)
  return umlaut(key, pack(evalRaw(AM.appName, options, path, option, key, ...)))
end

local function evalHidden(appName, options, path, option)
  local ok, v = evalRaw(appName, options, path, option, "hidden")
  if not ok then return true end -- Fehler → lieber verstecken
  return v and true or false
end

local function orderOf(options, path, option)
  local o = pack(evalRaw(AM.appName, options, path, option, "order"))
  return tonumber(o) or 100
end

function AM.Children(options, path, appName)
  appName = appName or AM.appName
  local nodes = chain(options, path)
  local group = nodes[#nodes]
  local out = {}
  for key, opt in pairs(group and group.args or {}) do
    local p = {}
    for i, k in ipairs(path) do p[i] = k end
    p[#p + 1] = key
    if type(opt) == "table" and not evalHidden(appName, options, p, opt) then
      out[#out + 1] = { key = key, option = opt, path = p, order = orderOf(options, p, opt) }
    end
  end
  table.sort(out, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return tostring(a.key) < tostring(b.key)
  end)
  return out
end

function AM.Groups(options, appName)
  local out = {}
  for _, c in ipairs(AM.Children(options, {}, appName)) do
    if c.option.type == "group" then
      local name = umlaut("name", pack(evalRaw(appName or AM.appName, options, c.path, c.option, "name")))
      out[#out + 1] = { key = c.key, name = name or c.key, path = c.path, option = c.option }
    end
  end
  return out
end

function AM.Get(appName, options, path, option, ...)
  return pack(evalRaw(appName, options, path, option, "get", ...))
end

function AM.Commit(appName, options, path, option, ...)
  local key = option.type == "execute" and "func" or "set"
  local ok, err = evalRaw(appName, options, path, option, key, ...)
  if not ok then return "error", err end
  return "ok"
end

-- Gesperrt? Ein Fehler in der disabled-Funktion zählt als gesperrt (lieber nicht bedienbar)
function AM.IsDisabled(options, path, option)
  local ok, v = evalRaw(AM.appName, options, path, option, "disabled")
  if not ok then return true end
  return v and true or false
end

function AM.Set(appName, options, path, option, ...)
  -- wie AceConfigDialog: execute ohne validate; nil/false/String = ungültig, sonst gültig
  if option.type ~= "execute" and AM.Member(options, path, "validate") ~= nil then
    local ok, res = evalRaw(appName, options, path, option, "validate", ...)
    if not ok then return "invalid", tostring(res) end
    if not res or type(res) == "string" then
      return "invalid", type(res) == "string" and res or "invalid"
    end
  end
  local confirm = AM.Member(options, path, "confirm")
  if confirm ~= nil and confirm ~= false then
    local text
    if confirm == true then
      text = option.confirmText or option.name
    else
      local ok, res = evalRaw(appName, options, path, option, "confirm", ...)
      if ok and res then text = type(res) == "string" and res or (option.confirmText or option.name) end
    end
    if text then return "confirm", text end
  end
  return AM.Commit(appName, options, path, option, ...)
end

function AM.Kind(option)
  if type(option) ~= "table" then return "unsupported" end
  if option.dialogControl then return "unsupported" end
  return KINDS[option.type] and option.type or "unsupported"
end
