local ADDON, ns = ...

-- 3D-Porträts ohne Nähe: SetCreature zeigt nichts, solange das Spiel die Kreatur nicht kennt – das
-- passiert sonst erst, wenn sie in Sichtweite kommt. Eine unsichtbare Tooltip-Abfrage des Kreatur-Links
-- holt ihre Daten vom Server; danach lädt das Modell. Spieltest: Porträts erschienen erst in der Nähe.
local CC = {}
ns.CreatureCache = CC

CC.RETRY = { 0.3, 0.7, 1.5, 3, 5 } -- s zwischen den Nachlade-Versuchen
CC.QUERY_EVERY = 5                  -- s: dieselbe Kreatur höchstens so oft anfragen

local asked = {}
local pending = setmetatable({}, { __mode = "k" }) -- Modell → Kreatur, die gerade nachgeladen wird
local scanTip

function CC.Query(id)
  id = tonumber(id)
  if not id then return end
  local now = GetTime and GetTime() or 0
  if asked[id] and now - asked[id] < CC.QUERY_EVERY then return end
  asked[id] = now
  local link = "unit:Creature-0-0-0-0-" .. id
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    pcall(C_TooltipInfo.GetHyperlink, link)
    return
  end
  if not (CreateFrame and WorldFrame) then return end
  scanTip = scanTip or CreateFrame("GameTooltip", "RestedUICreatureScan", nil, "GameTooltipTemplate")
  pcall(function()
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTip:SetHyperlink(link)
    scanTip:Hide()
  end)
end

-- Name, wie das Spiel ihn zeigt (Forever übersetzt NPCs anders als RestedXP: „Ausgrabungsleiter Stormpike“
-- statt „Sturmlanze“). Aus derselben Tooltip-Abfrage; fehlt die Kreatur noch, fragt das den Server an.
local names = {}
function CC.Name(id)
  id = tonumber(id)
  if not id then return nil end
  if names[id] then return names[id] end
  local link = "unit:Creature-0-0-0-0-" .. id
  local name
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    local line = ok and type(data) == "table" and type(data.lines) == "table" and data.lines[1]
    name = type(line) == "table" and line.leftText or nil
  elseif CreateFrame and WorldFrame then
    scanTip = scanTip or CreateFrame("GameTooltip", "RestedUICreatureScan", nil, "GameTooltipTemplate")
    pcall(function()
      scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
      scanTip:SetHyperlink(link)
      local fs = _G.RestedUICreatureScanTextLeft1
      name = fs and fs:GetText()
      scanTip:Hide()
    end)
  end
  if type(name) ~= "string" or name == "" or (issecretvalue and issecretvalue(name)) then return nil end
  names[id] = name
  return name
end

local function loaded(model)
  if not model.GetModelFileID then return true end -- ohne API nicht prüfbar: als geladen werten
  local ok, fid = pcall(model.GetModelFileID, model)
  return not ok or (fid ~= nil and fid ~= 0)
end

-- Modell für Kreatur id laden; ist es leer, beim Server anfragen und nachladen.
-- isCurrent() = noch derselbe NPC im Fenster; done(ok) optional, wenn fertig.
function CC.Load(model, id, isCurrent, done)
  -- läuft schon (Fenster aktualisiert sich alle ~2 s): keine zweite Kette
  if pending[model] == id then return true end
  local ok = pcall(model.SetCreature, model, id)
  if not ok then if done then done(false) end return false end
  if loaded(model) then if done then done(true) end return true end
  CC.Query(id)
  if not (C_Timer and C_Timer.After) then return true end
  local attempt = 0
  pending[model] = id
  local function finish(result)
    if pending[model] == id then pending[model] = nil end
    if done and result ~= nil then done(result) end
  end
  local function retry()
    attempt = attempt + 1
    if isCurrent and not isCurrent() then return finish(nil) end
    pcall(model.SetCreature, model, id)
    if loaded(model) then return finish(true) end
    if attempt >= #CC.RETRY then return finish(false) end
    CC.Query(id)
    C_Timer.After(CC.RETRY[attempt + 1], retry)
  end
  C_Timer.After(CC.RETRY[1], retry)
  return true
end
