local ADDON, ns = ...

-- Kleine Korrekturen an RestedXP-Fenstern, die RestedUI selbst öffnet (Guide-Import, Feedback).
-- Nur zur Laufzeit, kein übernommener Code: ändert RestedXP sein Bauteil, greift die Korrektur
-- einfach nicht mehr.
local Fix = {}
ns.RXPFixes = Fix

-- RestedXPs Hauptknöpfe (RXPV2Button mit SetPrimary) haben einen hellgelben Grund, aber die helle
-- Standardschrift → kaum lesbar. Nur die Schrift der Hauptknöpfe wird dunkel.
Fix.PRIMARY_TEXT = { 0.07, 0.07, 0.09, 1 }

function Fix.WrapButton(widget)
  if type(widget) ~= "table" or widget.restedUIFixed or type(widget.UpdateSubTheme) ~= "function" then
    return widget
  end
  local original = widget.UpdateSubTheme
  widget.UpdateSubTheme = function(this, ...)
    original(this, ...)
    local text = this.text
    if this.primary and type(text) == "table" and text.SetTextColor then
      text:SetTextColor(unpack(Fix.PRIMARY_TEXT))
    end
  end
  widget.restedUIFixed = true
  return widget
end

-- Bauplan des Knopfs in AceGUI einwickeln; true, wenn (neu) eingebaut
function Fix.Install(gui)
  local registry = type(gui) == "table" and gui.WidgetRegistry
  local build = type(registry) == "table" and registry.RXPV2Button
  if type(build) ~= "function" or build == Fix.wrapped then return false end
  Fix.wrapped = function(...) return Fix.WrapButton(build(...)) end
  registry.RXPV2Button = Fix.wrapped
  return true
end

-- beim Laden von RestedUI: RestedXP ist schon geladen; meldet es den Knopf erst später (neu) an,
-- fängt der Haken das ab
function Fix:Start()
  local gui = LibStub and LibStub("AceGUI-3.0", true)
  if not gui then return false end
  Fix.Install(gui)
  if hooksecurefunc and not Fix.hooked and type(gui.RegisterWidgetType) == "function" then
    Fix.hooked = true
    hooksecurefunc(gui, "RegisterWidgetType", function(_, name)
      if name == "RXPV2Button" then Fix.Install(gui) end
    end)
  end
  return true
end

if LibStub then pcall(Fix.Start, Fix) end
