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

-- Name und Untertitel, wie das Spiel sie zeigt (Forever übersetzt NPCs anders als RestedXP und Questie:
-- „Ausgrabungsleiter Stormpike“ statt „Sturmlanze“/„Prospector Stormpike“). Aus derselben Tooltip-Abfrage;
-- fehlt die Kreatur noch, fragt das den Server an (dann nil, beim nächsten Mal da).
local info, tried = {}, {}

local function text(s)
  if type(s) ~= "string" or s == "" or (issecretvalue and issecretvalue(s)) then return nil end
  return s
end

local function tipLines(id)
  local link = "unit:Creature-0-0-0-0-" .. id
  local out = {}
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    local lines = ok and type(data) == "table" and type(data.lines) == "table" and data.lines or {}
    for i = 1, 2 do out[i] = type(lines[i]) == "table" and text(lines[i].leftText) or nil end
  elseif CreateFrame and WorldFrame then
    scanTip = scanTip or CreateFrame("GameTooltip", "RestedUICreatureScan", nil, "GameTooltipTemplate")
    pcall(function()
      scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
      scanTip:SetHyperlink(link)
      for i = 1, 2 do
        local fs = _G["RestedUICreatureScanTextLeft" .. i]
        out[i] = fs and text(fs:GetText()) or nil
      end
      scanTip:Hide()
    end)
  end
  return out
end

-- Zweite Zeile ist der Titel („<Gastwirtin>“), außer es ist schon die Stufenzeile
local function subtitle(line)
  if not line then return nil end
  local fmt = _G.TOOLTIP_UNIT_LEVEL or _G.UNIT_LEVEL_TEMPLATE or ""
  local prefix = (fmt:match("^(.-)%%") or ""):gsub("%s+$", "")
  if prefix ~= "" and line:sub(1, #prefix) == prefix then return nil end
  return line:match("^<(.+)>$") or line
end

function CC.Info(id)
  id = tonumber(id)
  if not id then return nil end
  if info[id] then return info[id] end
  -- unbekannt: höchstens alle QUERY_EVERY s neu fragen (der Pfeil fragt zweimal pro Sekunde)
  local now = GetTime and GetTime() or 0
  if tried[id] and now - tried[id] < CC.QUERY_EVERY then return nil end
  local lines = tipLines(id)
  if not lines[1] then tried[id] = now; return nil end
  info[id] = { name = lines[1], sub = subtitle(lines[2]) }
  return info[id]
end

function CC.Name(id)
  local e = CC.Info(id)
  return e and e.name or nil
end

function CC.Sub(id)
  local e = CC.Info(id)
  return e and e.sub or nil
end

-- Name aus dem Spiel, sonst fallback (Kreatur unbekannt, keine Nummer, Fehler)
function CC.NameOr(id, fallback)
  if not id then return fallback end
  local ok, name = pcall(CC.Name, id)
  return ok and name or fallback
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
  -- erst leeren: ohne Daten lässt SetCreature das vorige Modell stehen, und das galt als geladen (Spieltest: der
  -- blaue Raptor des vorigen Schritts statt „Großknecht der Venture Co.“)
  if model.ClearModel then pcall(model.ClearModel, model) end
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
