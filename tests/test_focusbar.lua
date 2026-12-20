-- Fokusleiste: Kürzen langer Aufgabentexte
local function load()
  local ns = { W = {}, Theme = {}, ViewModel = {} }
  T.loadAddonFile("RestedUI/UI/FocusBar.lua", ns)
  return ns.FocusBar
end

local function validUtf8(s)
  local i, n = 1, #s
  while i <= n do
    local c = s:byte(i)
    local len = c < 0x80 and 1 or c >= 0xF0 and 4 or c >= 0xE0 and 3 or c >= 0xC2 and 2 or nil
    if not len or i + len - 1 > n then return false end
    for k = i + 1, i + len - 1 do
      local b = s:byte(k)
      if b < 0x80 or b > 0xBF then return false end
    end
    i = i + len
  end
  return true
end

-- Leiste mit nachgebauten Rahmen: merkt sich Skalierung, Lage, Flächen und Breiten
local function setup(window, focus)
  local listeners = {}
  local ns = { Theme = { RADIUS = { window = 10 } }, L = { NO_GUIDE = "-" }, E = {}, stringW = 100 }
  for _, e in ipairs({ "GUIDE_CHANGED", "STEP_CHANGED", "TASKS_UPDATED", "VISIBILITY_CHANGED", "APPEARANCE_CHANGED" }) do
    ns.E[e] = e
  end
  ns.On = function(e, fn) listeners[e] = listeners[e] or {}; table.insert(listeners[e], fn) end
  ns.Fire = function(e) for _, fn in ipairs(listeners[e] or {}) do fn() end end
  ns.Coalesce = function(fn) return fn end
  ns.FocusShown = function() return true end
  ns.DEFAULTS = { focus = { point = { "TOP", "UIParent", "TOP", 0, -14 } } }
  ns.db = { window = window, focus = focus or {} }
  local function frame()
    local f = { scripts = {}, scale = 1 }
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:SetScale(s) self.scale = s end
    function f:GetScale() return self.scale end
    function f:SetPoint(...) self.point = { ... } end
    function f:GetPoint() return unpack(self.point) end
    function f:SetWidth(w) self.width = w end
    function f:IsShown() return true end
    function f:SetFill(t, a) self.fill = { t, a } end
    function f:SetBorder(t, a) self.border = { t, a } end
    function f:GetStringWidth() return ns.stringW end
    return setmetatable(f, { __index = function(_, k)
      if type(k) == "string" and k:match("^%u") then return function() end end
    end })
  end
  ns.W = {
    Panel = function(_, _, fill, border, a)
      local f = frame(); f.fill, f.border = { fill, a }, { border }; return f
    end,
    Shadow = function(f) f._shadow = { SetAlpha = function(s, a) s.alpha = a end } end,
    Badge = frame, Text = frame, LayoutScale = function() return 1 end,
  }
  ns.Adapter = { GetCurrentIndex = function() end, GetGuide = function() end, GetActiveSteps = function() end }
  ns.ViewModel = { Build = function() return { state = "ok", title = "Guide" } end }
  T.loadAddonFile("RestedUI/UI/FocusBar.lua", ns)
  return ns, ns.FocusBar:Create()
end

return {
  -- CurseForge (cralor): Skalierung, Schriftgröße und Deckkraft galten nicht für die Fokus-Ansicht
  ["Fokusleiste übernimmt Deckkraft und Skalierung beim Anlegen"] = function()
    local _, f = setup({ scale = 0.5, bgAlpha = 0.4 })
    T.eq(f.scale, 0.5)
    T.eq(f.fill[1], "bg"); T.eq(f.fill[2], 0.4)
    T.eq(f.border[2], 0.4)
    T.eq(f._shadow.alpha, 0.45 * 0.4)
  end,

  ["Fokusleiste folgt den Reglern sofort"] = function()
    local ns, f = setup({ scale = 1, bgAlpha = 1 })
    ns.db.window.bgAlpha = 0.3
    ns.stringW = 200 -- größere Schrift: breiterer Text, gleiche Aufgabe
    ns.Fire("APPEARANCE_CHANGED")
    T.eq(f.fill[2], 0.3)
    T.eq(f.text.width, 202, "Text nicht abgeschnitten")
    T.eq(f.width, 258)
    ns.db.window.scale = 2
    ns.FocusBar:ApplyScale()
    T.eq(f.scale, 2)
  end,

  -- gespeichert wird in Bildschirm-Einheiten: der Ankerpunkt bleibt bei jeder Skalierung am selben Ort
  ["Skalieren verschiebt die Fokusleiste nicht"] = function()
    local ns, f = setup({ scale = 1 }, { point = { "TOPLEFT", "UIParent", "TOPLEFT", 100, -50 } })
    ns.db.window.scale = 2
    ns.FocusBar:ApplyScale()
    T.eq(f.point[4] * f.scale, 100); T.eq(f.point[5] * f.scale, -50)
    f.point = { "TOPLEFT", nil, "TOPLEFT", 30, -20 } -- gezogen bei 200 %
    f.scripts.OnDragStop(f)
    T.eq(ns.db.focus.point[4], 60); T.eq(ns.db.focus.point[5], -40)
    ns.FocusBar:ApplyScale()
    T.eq(f.point[4], 30); T.eq(f.point[5], -20)
  end,

  -- Nutzer: im Fokus ist das Zahnrad weg, Rechtsklick auf die Leiste öffnet die Einstellungen
  ["Rechtsklick auf die Fokusleiste öffnet die Einstellungen"] = function()
    local ns, f = setup({}, { enabled = true, rightClick = true })
    local opened = 0
    ns.GuideWindow = { OpenSettings = function() opened = opened + 1 end }
    f.scripts.OnMouseUp(f, "RightButton")
    T.eq(opened, 1); T.eq(ns.db.focus.enabled, true, "Fokus bleibt an")
    ns.db.focus.rightClick = false
    f.scripts.OnMouseUp(f, "RightButton")
    T.eq(opened, 1, "Schalter aus: Rechtsklick tut nichts")
  end,

  ["Fokus wählen schließt das Einstellungsfenster, Fokus verlassen dockt es ans Fenster"] = function()
    local ns = setup({ view = "normal" }, { enabled = false })
    ns.ViewOnFocus = function(on) return on and "focus" or "normal", "normal" end
    ns.WindowShown = function() return not ns.db.focus.enabled end
    local shown, docked = true, 0
    ns.GuideWindow = {
      settings = { IsShown = function() return shown end, Hide = function() shown = false end },
      DockSettings = function() docked = docked + 1 end,
    }
    ns.FocusBar:SetEnabled(true)
    T.eq(shown, false, "geschlossen")
    shown = true -- per Rechtsklick wieder offen
    ns.FocusBar:SetEnabled(true) -- Profilwechsel im Fokus
    T.eq(shown, true, "schon im Fokus: bleibt offen")
    ns.FocusBar:SetEnabled(false)
    T.eq(shown, true); T.eq(docked, 1)
  end,

  -- Spieltest-Fund: nach Bytes gekürzt zerteilte ein „ü“ an der Schnittstelle (Kästchen)
  ["Kürzen zerteilt keine Umlaute und zählt Zeichen"] = function()
    local FB = load()
    local text = string.rep("a", 46) .. "üüüüüü Ende"
    local out = FB.Shorten(text)
    T.truthy(validUtf8(out), out)
    T.eq(out, string.rep("a", 46) .. "ü...")
    T.eq(FB.Shorten("Kurz und gut"), "Kurz und gut")
    T.eq(FB.Shorten(string.rep("ä", 48)), string.rep("ä", 48), "48 Zeichen passen")
    local col = "|cffff0000" .. string.rep("x", 60) .. "|r"
    T.eq(FB.Shorten(col), col, "mit Farbcodes kürzt WoW selbst")
  end,
}
