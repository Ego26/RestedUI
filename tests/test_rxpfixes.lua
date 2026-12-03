-- RestedXPs Hauptknöpfe (RXPV2Button mit SetPrimary): hellgelber Grund mit heller Schrift, kaum lesbar
-- (Spieltest: „Copy Link“ im Feedback-Formular, „Import Spliced String“ im Guide-Import).
-- RestedUI setzt zur Laufzeit nur die Schrift der Hauptknöpfe dunkel.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/UI/RXPFixes.lua", ns)
  return ns.RXPFixes
end

-- Nachbau des RestedXP-Bauteils: UpdateSubTheme setzt immer die helle Standardschrift
local LIGHT = { 0.9, 0.9, 0.9, 1 }
local function constructor()
  local w = { primary = false, text = {} }
  function w.text:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
  function w:UpdateSubTheme() self.text:SetTextColor(unpack(LIGHT)) end
  function w:SetPrimary(p) self.primary = not not p; self:UpdateSubTheme() end
  function w:OnAcquire() self.primary = false; self:UpdateSubTheme() end
  return w
end

local function gui()
  return { WidgetRegistry = { RXPV2Button = constructor, Other = constructor } }
end

return {
  ["Hauptknopf bekommt dunkle Schrift"] = function()
    local F = load()
    local g = gui()
    T.eq(F.Install(g), true)
    local b = g.WidgetRegistry.RXPV2Button()
    b:SetPrimary(true)
    T.eq(b.text.color[1], F.PRIMARY_TEXT[1])
  end,

  ["normaler Knopf und wiederverwendeter Knopf behalten die helle Schrift"] = function()
    local F = load()
    local g = gui()
    F.Install(g)
    local b = g.WidgetRegistry.RXPV2Button()
    b:SetPrimary(true)
    b:OnAcquire() -- aus dem Pool wieder ausgegeben, jetzt kein Hauptknopf
    T.eq(b.text.color[1], LIGHT[1])
    local c = g.WidgetRegistry.RXPV2Button()
    c:SetPrimary(false)
    T.eq(c.text.color[1], LIGHT[1])
  end,

  ["andere Bauteile bleiben unberührt, doppelt einbauen schadet nicht"] = function()
    local F = load()
    local g = gui()
    F.Install(g)
    T.eq(g.WidgetRegistry.Other, constructor)
    T.eq(F.Install(g), false)
    local b = g.WidgetRegistry.RXPV2Button()
    b:SetPrimary(true)
    T.eq(b.text.color[1], F.PRIMARY_TEXT[1])
  end,

  ["ohne RestedXP-Bauteil passiert nichts"] = function()
    local F = load()
    T.eq(F.Install({ WidgetRegistry = {} }), false)
    T.eq(F.Install(nil), false)
  end,

  ["neu angemeldetes Bauteil wird wieder eingebaut"] = function()
    local F = load()
    local g = gui()
    F.Install(g)
    g.WidgetRegistry.RXPV2Button = constructor -- RestedXP meldet eine neue Fassung an
    T.eq(F.Install(g), true)
    local b = g.WidgetRegistry.RXPV2Button()
    b:SetPrimary(true)
    T.eq(b.text.color[1], F.PRIMARY_TEXT[1])
  end,
}
