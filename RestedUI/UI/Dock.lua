local ADDON, ns = ...

-- Andock-Leiste: RestedXPs „Aktive Ziele“ und „Aktive Gegenstände“ sitzen in
-- RestedUI-Optik unter (oder über) dem Guide-Fenster. Die Rahmen enthalten
-- geschützte Knöpfe: Position nur außerhalb des Kampfs setzen, sonst nachholen.
-- Kein Anker am Guide-Fenster, sonst würde es im Kampf mitgesperrt.
-- OVERHANG: RestedXPs Titel-Reiter ragt 8 px über den Rahmen (UI/V2/Core.lua:338-340)
local Dock = { GAP = 6, OVERHANG = 10, styled = setmetatable({}, { __mode = "k" }) }
ns.Dock = Dock

-- Reine Berechnung in Bildschirmpixeln. Liefert je sichtbarem Panel die
-- linke obere Ecke des Rahmens {x, y} (verborgene: nil) und "below"/"above".
-- overhang = Platz für den Titel-Reiter über dem Rahmen.
-- place (optional, vom Spieler gezogen): feste linke obere Ecke der ersten Leiste auf dem Bildschirm,
-- unabhängig vom Fenster (Reddit: gezogen wanderten sie beim Ein- und Ausklappen mit); side = "custom"
function Dock.Compute(anchor, panels, screenH, gap, overhang, place)
  gap, overhang = gap or Dock.GAP, overhang or 0
  local maxH = 0
  for _, p in ipairs(panels) do
    if p.shown and p.h > maxH then maxH = p.h end
  end
  local side, top = "below", anchor.bottom - gap - overhang
  local left = anchor.left
  if place then
    side, top, left = "custom", place.y, place.x
  elseif top - maxH < 0 then
    side = "above"
    top = math.min(anchor.top + gap + maxH, (screenH or math.huge) - overhang)
  end
  local positions, x = {}, left
  for i, p in ipairs(panels) do
    if p.shown then
      positions[i] = { x = x, y = top }
      x = x + p.w + gap
    end
  end
  return positions, side
end

-- Gespeicherter Versatz zum Fenster (ältere Versionen) → feste Lage, dort wo die Leiste gerade steht
function Dock.MigrateOffset(dock, anchor)
  if not (dock and dock.offset) then return end
  if not dock.pos then dock.pos = { x = anchor.left + dock.offset.x, y = anchor.bottom + dock.offset.y } end
  dock.offset = nil
end

local inCombat = ns.InCombat

-- Eigener Hintergrund und Titel in RestedUI-Optik (einmal je Rahmen)
function Dock:Style(p)
  if not (ns.W and ns.Theme and CreateFrame) then return end
  local bg = self.styled[p.frame]
  if not bg then
    bg = ns.W.Panel(p.frame, ns.Theme.RADIUS.card, "card", "border")
    -- reicht über den Titel-Reiter, damit der Titel nicht auf der Kante sitzt
    bg:SetPoint("TOPLEFT", p.frame, "TOPLEFT", 0, Dock.OVERHANG)
    bg:SetPoint("BOTTOMRIGHT", p.frame, "BOTTOMRIGHT", 0, 0)
    bg:SetFrameLevel(p.frame:GetFrameLevel())
    bg:EnableMouse(false)
    self.styled[p.frame] = bg
    self:MakeDraggable(p.frame)
  end
  local a = ns.db and ns.db.window.bgAlpha or 1
  bg:SetFill("card", a)
  bg:SetBorder("border", a)
  if p.titleText.SetFont then
    ns.W.TrackFont(p.titleText, 10, "semibold")
    p.titleText:SetTextColor(ns.Theme.RGBA("muted"))
  end
end

-- Am Titel greifen und ziehen (nicht im Kampf: geschützte Knöpfe); der neue Platz wird als
-- Versatz zum Fenster gespeichert, die Leiste folgt dem Fenster weiter. Rechtsklick: andocken.
function Dock:MakeDraggable(frame)
  local h = CreateFrame("Frame", nil, frame)
  -- nur der Titel-Reiter über dem Rahmen (+4 px), damit keine Zielknöpfe verdeckt werden
  h:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, Dock.OVERHANG)
  h:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, Dock.OVERHANG)
  h:SetHeight(Dock.OVERHANG + 4)
  h:SetFrameLevel(frame:GetFrameLevel() + 5)
  h:EnableMouse(true)
  h:RegisterForDrag("LeftButton")

  -- Ziehen beenden: Position übernehmen (save) oder verwerfen; nie im Kampf an geschützten Rahmen
  local function finish(save)
    if Dock.dragging ~= frame then return end
    Dock.dragging = nil
    if not (inCombat() and frame.IsProtected and frame:IsProtected()) then
      frame:StopMovingOrSizing()
      if frame.SetUserPlaced then pcall(frame.SetUserPlaced, frame, false) end
    end
    if save then
      local ps = frame:GetEffectiveScale()
      local left, top = frame:GetLeft(), frame:GetTop()
      local pos = Dock.lastPositions
      -- Verschiebung dieses Rahmens auf die ganze Leiste übertragen (erste Leiste = Bezug)
      local mine, first
      for i, p in ipairs(ns.Adapter:GetDockPanels()) do
        if pos and pos[i] then
          first = first or pos[i]
          if p.frame == frame then mine = pos[i] end
        end
      end
      if left and top and mine and first then
        local dx, dy = left * ps - mine.x, top * ps - mine.y
        ns.db.dock = ns.db.dock or {}
        ns.db.dock.pos, ns.db.dock.offset = { x = first.x + dx, y = first.y + dy }, nil
      end
    end
    Dock:Schedule()
  end

  h:SetScript("OnDragStart", function()
    if inCombat() then return end
    frame:SetMovable(true)
    frame:StartMoving()
    Dock.dragging = frame
  end)
  h:SetScript("OnDragStop", function() finish(true) end)
  -- RestedXP blendet die Leiste aus (z. B. Ziel tot) oder Kampf beginnt: Ziehen sauber abbrechen
  h:SetScript("OnHide", function() finish(false) end)
  h:RegisterEvent("PLAYER_REGEN_DISABLED")
  h:SetScript("OnEvent", function() finish(true) end)
  h:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and ns.db.dock then
      ns.db.dock.pos, ns.db.dock.offset = nil, nil
      Dock:Schedule()
    end
  end)
  h:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(ns.L.DOCK_TIP, 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  h:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Dock:Update()
  if not self.started or self.dragging then return end
  if inCombat() then
    self.pending = true
    return
  end
  self.pending = false
  ns.Adapter:PrepareDockPanels(function() Dock:Schedule() end) -- erfasst später entstandene Rahmen
  local gw = ns.GuideWindow and ns.GuideWindow.frame
  if not (gw and gw:IsShown()) then return end
  local left, top, bottom = gw:GetLeft(), gw:GetTop(), gw:GetBottom()
  if not (left and top and bottom) then return end
  -- abgesetztes „Danach“ unter dem Fenster gehört zur Höhe dazu
  local shell = ns.GuideWindow.shellBottom
  if shell and shell:IsShown() and shell.GetBottom and shell:GetBottom() then bottom = shell:GetBottom() end
  local s = gw:GetEffectiveScale()
  local anchor = { left = left * s, top = top * s, bottom = bottom * s }

  local panels = ns.Adapter:GetDockPanels()
  local specs, maxScale = {}, 0
  for i, p in ipairs(panels) do
    local ps = p.frame:GetEffectiveScale()
    if ps > maxScale then maxScale = ps end
    specs[i] = { w = p.frame:GetWidth() * ps, h = p.frame:GetHeight() * ps, shown = p.frame:IsShown() }
    self:Style(p)
  end
  local screenH = UIParent:GetHeight() * UIParent:GetEffectiveScale()
  local dock = ns.db and ns.db.dock
  Dock.MigrateOffset(dock, anchor)
  local positions = Dock.Compute(anchor, specs, screenH, Dock.GAP, Dock.OVERHANG * maxScale, dock and dock.pos)
  self.lastPositions = positions
  for i, p in ipairs(panels) do
    local pos = positions[i]
    if pos then
      local ps = p.frame:GetEffectiveScale()
      p.frame:ClearAllPoints()
      p.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x / ps, pos.y / ps)
    end
  end
end

-- höchstens einmal pro Frame neu andocken
function Dock:Schedule()
  if not self.started or self.scheduled then return end
  self.scheduled = true
  C_Timer.After(0, function()
    Dock.scheduled = false
    -- kein Lua-Fehler-Popup bei jedem Schrittwechsel, falls die Leiste klemmt
    local ok, err = pcall(Dock.Update, Dock)
    if not ok and ns.ReportError then ns.ReportError(err) end
  end)
end

function Dock:OnCombatEnd()
  if self.pending then self:Update() end
end

function Dock:Start()
  local ok, reason = ns.Adapter:PrepareDockPanels(function() Dock:Schedule() end)
  if not ok and reason ~= "missing: dock windows" then
    self.reason = reason
    return false
  end
  self.started = true
  local function schedule() Dock:Schedule() end
  for _, e in ipairs({ "WINDOW_MOVED", "GUIDE_CHANGED", "STEP_CHANGED", "APPEARANCE_CHANGED" }) do
    ns.On(ns.E[e], schedule)
  end
  if CreateFrame then
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function() Dock:OnCombatEnd() end)
  end
  self:Schedule()
  return true
end
