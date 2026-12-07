local ADDON, ns = ...

-- Heimat setzen wie Zygor (Spieltest): Gastwirt im „Heimat“-Schritt ansprechen → RestedUI wählt die
-- Gesprächsoption, das Spiel zeigt den Bestätigungsdialog; bestätigen tut der Spieler selbst.
-- Umschalttaste gedrückt: nichts automatisch. RestedXPs Schalter „Ruhestein automatisch binden“ gilt.
local G = {}
ns.Gossip = G

-- Gesprächssymbole des Gastwirts (Interface/GossipFrame/BinderGossipIcon, auch die neuere Fassung)
local BINDER_ICONS = { [132052] = true, [136458] = true }

-- options: { icon, name, type?, gossipOptionID? } → Platz und Option der Heimat-Wahl
function G.BinderIndex(options)
  for i, o in ipairs(options or {}) do
    if o.type == "binder" or BINDER_ICONS[o.icon] then return i, o end
  end
  return nil
end

-- offene „.home“-Aufgabe in einem aktiven Schritt
function G.WantsHome(steps)
  for _, step in ipairs(steps or {}) do
    for _, t in ipairs(step.tasks or {}) do
      if t.kind == "home" and not (t.completed or t.skipped) then return true end
    end
  end
  return false
end

-- „.home >> Text“ ohne Ortsnummer hakt RestedXP nur beim Binden ab. Steht der schon gebundene Ort im
-- Aufgabentext (Spieltest: Guide gewechselt, „Bindet euren Ruhestein in Süderstade“), ist sie erledigt.
function G.AlreadyBound(text, bindLocation)
  if type(text) ~= "string" or type(bindLocation) ~= "string" or bindLocation == "" then return false end
  local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cRXP_%u+_", ""):gsub("|r", "")
  return plain:find(bindLocation, 1, true) ~= nil
end

-- Namensunabhängig (Spieltest: Client „Southshore“, deutscher Guide „Süderstade“): beim Binden
-- gemerkter Gastwirt (bind = { npcId, npc, location }) ist der NPC dieses Schritts und der
-- Heimatort hat sich seitdem nicht geändert
function G.BoundHere(step, bind, current)
  if not (bind and step and step.npc and current and bind.location == current) then return false end
  if step.npc.id and bind.npcId then return step.npc.id == bind.npcId end
  return step.npc.name ~= nil and step.npc.name == bind.npc
end

-- Am Ziel des Schritts (≤ 100 yd) nennt das Spiel den Unterbereich – gleiche Namensquelle wie
-- GetBindLocation (Spieltest: vorher gebunden, Guide schreibt „Süderstade“, Spiel „Southshore“)
local NEAR_YD = 100
function G.BoundBySubzone(subzone, bindLocation, dist)
  return type(subzone) == "string" and subzone ~= "" and subzone == bindLocation
    and dist ~= nil and dist <= NEAR_YD
end

-- Entfernung des Spielers zum Ort des Schritts (Yards) oder nil
local function distToStep(step)
  local loc = step and step.location
  local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
  if not (loc and loc.mapID and loc.x and loc.y and HBD) then return nil end
  local me = ns.Geo.PlayerPoint(HBD)
  local p = ns.Geo.ZonePoint(HBD, loc.mapID, loc.x / 100, loc.y / 100)
  if not (me and p and me.instance == p.instance) then return nil end
  return ns.Geo.Distance(me.wx, me.wy, p.wx, p.wy)
end

-- beim Binden merken (Charakterdaten), bei welchem Gastwirt und welcher Ort danach gilt
function G.RememberBind()
  if not ns.cdb then return end
  local guid = UnitGUID and UnitGUID("npc")
  ns.cdb.bind = {
    npcId = ns.NpcBook and ns.NpcBook.IdFromGUID(guid) or nil,
    npc = UnitName and UnitName("npc") or nil,
    location = GetBindLocation and GetBindLocation() or nil,
  }
end

function G.CheckBound()
  local bind = GetBindLocation and GetBindLocation()
  if not bind then return end
  for _, step in ipairs(ns.Adapter:GetActiveSteps()) do
    for _, t in ipairs(step.tasks or {}) do
      if t.kind == "home" and not (t.completed or t.skipped) and not (t.ref and t.ref.location)
         and (G.AlreadyBound(t.text, bind) or G.BoundHere(step, ns.cdb and ns.cdb.bind, bind)
              or G.BoundBySubzone(GetSubZoneText and GetSubZoneText(), bind, distToStep(step))) then
        ns.Adapter:CompleteTask(t)
      end
    end
  end
end

-- Gesprächsoptionen beider Schnittstellen in einer Form
local function gossipOptions()
  if C_GossipInfo and C_GossipInfo.GetOptions then
    local ok, list = pcall(C_GossipInfo.GetOptions)
    return ok and list or {}
  end
  local out, raw = {}, { GetGossipOptions and GetGossipOptions() }
  for i = 1, #raw, 2 do out[#out + 1] = { name = raw[i], type = raw[i + 1] } end
  return out
end

local function choose(i, o)
  if o.gossipOptionID and C_GossipInfo and C_GossipInfo.SelectOption then
    C_GossipInfo.SelectOption(o.gossipOptionID)
  elseif SelectGossipOption then
    SelectGossipOption(i)
  end
end

function G.OnGossipShow()
  if IsShiftKeyDown and IsShiftKeyDown() then return end
  if not ns.Adapter:IsBindAutomationEnabled() then return end
  if not G.WantsHome(ns.Adapter:GetActiveSteps()) then return end
  -- einen Takt später: falls RestedXP schon gewählt hat, ist das Gespräch zu
  C_Timer.After(0, function()
    local frame = _G.GossipFrame
    if frame and not frame:IsShown() then return end
    if StaticPopup_Visible and StaticPopup_Visible("CONFIRM_BINDER") then return end
    local i, o = G.BinderIndex(gossipOptions())
    if i then choose(i, o) end
  end)
end

function G.Start()
  local function check()
    local ok, err = pcall(G.CheckBound)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end
  local later = ns.Coalesce(G.CheckBound)
  for _, e in ipairs({ "STEP_CHANGED", "GUIDE_CHANGED", "TASKS_UPDATED" }) do ns.On(ns.E[e], later) end
  check()
  local f = CreateFrame("Frame")
  f:RegisterEvent("GOSSIP_SHOW")
  f:RegisterEvent("HEARTHSTONE_BOUND")
  -- Unterbereich gewechselt (z. B. in Southshore angekommen): Heimat-Schritt erneut prüfen
  f:RegisterEvent("ZONE_CHANGED")
  f:RegisterEvent("ZONE_CHANGED_INDOORS")
  local HANDLER = { HEARTHSTONE_BOUND = G.RememberBind, GOSSIP_SHOW = G.OnGossipShow,
                    ZONE_CHANGED = G.CheckBound, ZONE_CHANGED_INDOORS = G.CheckBound }
  f:SetScript("OnEvent", function(_, event)
    local ok, err = pcall(HANDLER[event])
    if not ok and ns.ReportError then ns.ReportError(err) end
  end)
end
