-- Schrittliste (Klick auf „Schritt X von Y“): Stand aus dem Spiel statt nur nach Position (Nutzerwunsch, wie RestedXPs
-- Liste und die Guide-Auswahl)
local function load()
  local ns = { L = {} }
  T.loadAddonFile("RestedUI/UI/StepList.lua", ns)
  return ns.StepList
end

return {
  ["Zeile: erledigt grau mit Haken, offen hell, aktuell gold, ohne Quest-Stand nach Position"] = function()
    local SL = load()
    local done = SL.RowLook("done", 30, 20, true)
    T.eq(done.check, true); T.eq(done.alpha, 0.5)
    local open = SL.RowLook("open", 5, 20, true)
    T.eq(open.check, false); T.eq(open.alpha, 1, "offen bleibt hell, auch wenn es hinter dir liegt")
    T.eq(SL.RowLook(nil, 5, 20, true).alpha, 0.5, "Laufen hinter dir: grau")
    T.eq(SL.RowLook(nil, 25, 20, true).alpha, 1)
    local cur = SL.RowLook("done", 20, 20, true)
    T.eq(cur.color, "gold"); T.eq(cur.alpha, 1, "aktueller Schritt nie grau")
  end,

  ["Schalter aus: wie bisher nur nach Position"] = function()
    local SL = load()
    local r = SL.RowLook("done", 30, 20, false)
    T.eq(r.check, false); T.eq(r.alpha, 1)
    T.eq(SL.RowLook("open", 5, 20, false).alpha, 0.5)
  end,

  ["Offene Schritte zählen"] = function()
    local SL = load()
    T.eq(SL.OpenCount({ { index = 1 }, { index = 4 }, { index = 7 } }, { [1] = "open", [4] = "done", [7] = "open" }), 2)
    T.eq(SL.OpenCount({ { index = 1 } }, nil), 0)
  end,
}
