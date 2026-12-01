-- Teil 7: Questgeber und Ort aus RestedXP-Guide-Texten (ohne Questie)
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/GuideQuests.lua", ns)
  return ns.GuideQuests
end

-- Ortsauflösung wie der Adapter (RestedXP GetMapInfo): „Zone“ → Zonenkoordinaten 0–1,
-- „Karte/Kontinent“ → Weltkoordinaten
local ZONES = { Wetlands = 1437, ["Stormwind City"] = 1453 }
local function resolve(zone, x, y)
  local sub, cont = zone:match("^(.-)/(%d+)$")
  if sub then
    return { uiMap = tonumber(sub), world = { wx = tonumber(x), wy = tonumber(y), instance = tonumber(cont) } }
  end
  local id = ZONES[zone] or tonumber(zone)
  if id then return { uiMap = id, x = tonumber(x) / 100, y = tonumber(y) / 100 } end
end

-- echter Ausschnitt aus „RXPReloaded Vanilla“ (Era.lua), gekürzt
local TEXT = [[
#name 32-33 Hillsbrad/Arathi
step
#completewith next
.goto Wetlands,10.79,59.79,10,0
.goto Wetlands,10.78,59.57,15 >>|cRXP_WARN_Quickly run back outside the Inn|r
step
>>Talk to |cRXP_FRIENDLY_Vincent|r
.turnin 1301 >>Turn in James Hyal
.accept 1302 >>Accept James Hyal
.target +Vincent Hyal
.goto Wetlands,10.83,60.40
step
.goto Stormwind City,49.2,30.4
.accept 1301 >>Accept James Hyal
.target Connor Rivers
step
.accept 500 >>Accept Ohne Ort
]]

-- echter Ausschnitt aus Forever_DE.lua: Weltkoordinaten „Karte/Kontinent“, deutscher Text
local FOREVER_DE = [[
step << Mage
.goto 1453/0,845.37,-9008.89
>>|Tinterface/worldmap/chatbubble_64grey.blp:20|tSprecht mit |cRXP_FRIENDLY_Archmage Malin|r
.accept 690 >> Annehmen: Malins Bitte
.target Archmage Malin
step
>>|Tinterface/worldmap/chatbubble_64grey.blp:20|tSprecht mit |cRXP_FRIENDLY_Connor Rivers|r
.accept 1301 >> Annehmen: James Hyal
>>Sprecht mit |cRXP_FRIENDLY_Ariena Stormfeather|r
.turnin 999 >> Gebt X ab
.target Ariena Stormfeather
.target Connor Rivers
.goto 1453/0,834.75,-9102.30
]]

return {
  ["Annahme mit Questgeber und Ort aus demselben Schritt (goto auch nach accept)"] = function()
    local idx = load().Parse(TEXT, resolve)
    local q = idx[1302]
    T.truthy(q, "1302 gefunden")
    T.eq(q.name, "James Hyal")
    T.eq(#q.starters, 1)
    T.eq(q.starters[1].name, "Vincent Hyal", "Plus vor dem Namen entfernt")
    T.eq(q.starters[1].uiMap, 1437)
    T.near(q.starters[1].x, 0.1083); T.near(q.starters[1].y, 0.6040)
    local s = idx[1301].starters[1]
    T.eq(s.name, "Connor Rivers"); T.eq(s.uiMap, 1453); T.near(s.x, 0.492)
  end,

  ["Forever-Format: Weltkoordinaten, deutscher Name, Questgeber aus der Sprecht-mit-Zeile"] = function()
    local idx = load().Parse(FOREVER_DE, resolve)
    local q = idx[690]
    T.eq(q.name, "Malins Bitte", "„Annehmen:“ entfernt")
    T.eq(q.starters[1].name, "Archmage Malin")
    T.eq(q.starters[1].uiMap, 1453)
    T.near(q.starters[1].world.wx, 845.37); T.near(q.starters[1].world.wy, -9008.89)
    T.eq(q.starters[1].world.instance, 0)
    -- mehrere NPCs im Schritt: der vor dem .accept genannte ist der Questgeber
    T.eq(idx[1301].starters[1].name, "Connor Rivers")
  end,

  ["Annahme ohne Ort: Questgeber unbekannt, keine Koordinaten"] = function()
    local q = load().Parse(TEXT, resolve)[500]
    T.truthy(q)
    T.eq(q.starters[1].uiMap, nil)
    T.eq(q.name, "Ohne Ort")
  end,

  ["mehrere Guides: Questgeber zusammenführen, doppelte nicht zweimal"] = function()
    local GQ = load()
    local idx = GQ.Merge({}, GQ.Parse(TEXT, resolve))
    idx = GQ.Merge(idx, GQ.Parse(TEXT, resolve))
    T.eq(#idx[1302].starters, 1)
  end,

  ["unbekannte Zone: Ort fällt weg, Name bleibt"] = function()
    local q = load().Parse("step\n.goto Nirgendwo,1,2\n.accept 7 >>Accept X\n.target Y\n", resolve)[7]
    T.eq(q.starters[1].name, "Y"); T.eq(q.starters[1].uiMap, nil)
  end,
}
