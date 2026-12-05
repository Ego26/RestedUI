local ADDON, ns = ...

-- Runder Knopf am Minimap-Rand: Linksklick Einstellungen, Rechtsklick Guide-Fenster.
-- Ziehen verschiebt ihn entlang des Rands (Winkel gespeichert).
local MB = {}
ns.MinimapButton = MB

MB.RADIUS = 80

-- Winkel in Grad (0° rechts, gegen den Uhrzeigersinn) → Versatz zur Minimap-Mitte
function MB.Position(angleDeg, radius)
  local a = math.rad(angleDeg)
  return math.cos(a) * radius, math.sin(a) * radius
end

function MB.Angle(dx, dy)
  return math.deg(math.atan2(dy, dx)) % 360
end

function MB:Place()
  local b, mm = self.button, _G.Minimap
  if not (b and mm) then return end
  local radius = (mm:GetWidth() / 2) + 8
  local x, y = MB.Position(ns.db.minimap.angle or 200, radius)
  b:ClearAllPoints()
  b:SetPoint("CENTER", mm, "CENTER", x, y)
end

function MB:Create()
  local mm = _G.Minimap
  if self.button or not mm then return end
  local Theme = ns.Theme
  local b = CreateFrame("Button", "RestedUIMinimapButton", mm)
  b:SetSize(30, 30)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(mm:GetFrameLevel() + 8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  ns.W.SmoothTexture(b.bg, Theme.TEX.circle)
  b.bg:SetAllPoints()
  b.bg:SetVertexColor(Theme.RGBA("bg"))
  b.ring = b:CreateTexture(nil, "BORDER")
  ns.W.SmoothTexture(b.ring, Theme.TEX.ring)
  b.ring:SetAllPoints()
  b.ring:SetVertexColor(Theme.RGBA("gold"))
  b.logo = b:CreateTexture(nil, "ARTWORK")
  ns.W.SmoothTexture(b.logo, Theme.TEX.logoSmall)
  b.logo:SetSize(22, 22)
  b.logo:SetPoint("CENTER", 0, 0)
  -- wie RestedXPs Minimap-Knopf: Linksklick Guide-Fenster, Rechtsklick Einstellungen
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      if ns.OptionsWindow then ns.OptionsWindow:Toggle() end
    elseif ns.GuideWindow then
      ns.GuideWindow:Toggle()
    end
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local cx, cy = mm:GetCenter()
      local mx, my = GetCursorPosition()
      local s = mm:GetEffectiveScale()
      ns.db.minimap.angle = MB.Angle(mx / s - cx, my / s - cy)
      MB:Place()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("RestedUI", 1, 1, 1)
    GameTooltip:AddLine(ns.L.OPT_MINIMAP_TIP, nil, nil, nil, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  self.button = b
  self:Place()
  b:SetShown(not ns.db.minimap.hide)
end
