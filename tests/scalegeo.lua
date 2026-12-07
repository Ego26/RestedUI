-- Bildschirm-Modell zum Skalieren: wo liegt ein Punkt des Rahmens (pivot) auf dem Bildschirm?
-- UIParent 1000×800; Versatz und Größe zählen in Einheiten des Rahmens (mal Skalierung).
local G = {}
local function frac(p)
  local fx = p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5
  local fy = p:find("TOP") and 1 or p:find("BOTTOM") and 0 or 0.5
  return fx, fy
end
function G.OnScreen(point, w, h, scale, pivot)
  local rx, ry = frac(point[3])
  local ax, ay = frac(point[1])
  local px, py = frac(pivot)
  return 1000 * rx + (point[4] + (px - ax) * w) * scale, 800 * ry + (point[5] + (py - ay) * h) * scale
end
-- Rahmen-Attrappe mit Größe, Skalierung und gesetztem Punkt
function G.Frame(w, h, scale)
  local f = { scale = scale, w = w, h = h }
  function f:GetScale() return self.scale end
  function f:SetScale(s) self.scale = s end
  function f:GetWidth() return self.w end
  function f:GetHeight() return self.h end
  function f:ClearAllPoints() self.point = nil end
  function f:SetPoint(p, _, rp, x, y) self.point = { p, "UIParent", rp, x, y } end
  return f
end
return G
