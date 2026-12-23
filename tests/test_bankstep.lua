-- Bank-Schritt ohne etwas zum Einlagern (Nutzerwunsch, Gimblethorn in Tanaris): RestedXP hakt die Bank-Zeile ab,
-- schickt aber trotzdem zum Bankier. Wie Zygor: nichts dabei → Schritt erledigt.
local function load()
  local ns = {}
  T.loadAddonFile("RestedUI/Quest/BankStep.lua", ns)
  return ns.BankStep
end

local function bankStep(extra)
  local els = {
    { tag = "goto", zone = 1446, x = 52.3, y = 28.9 },
    { tag = nil, textOnly = true, text = "Sprecht mit Gimblethorn" },
    { tag = "bankdeposit", items = { 8684, 5051 }, text = "Pack folgende Items in deine Bank:" },
    { textOnly = true, text = "[Fool's Stout Bericht]" },
    { tag = "target", textOnly = true },
  }
  for _, e in ipairs(extra or {}) do els[#els + 1] = e end
  return { elements = els }
end

local function bags(t) return function(id) return t[id] or 0 end end

return {
  ["Nichts davon in den Taschen: Schritt kann übersprungen werden"] = function()
    local BS = load()
    T.eq(BS.NothingToDeposit(bankStep(), bags({})), true)
    T.eq(BS.NothingToDeposit(bankStep(), bags({ [5051] = 2 })), false, "Roc Gizzard dabei")
  end,

  ["Schritt verlangt noch etwas anderes: bleibt"] = function()
    local BS = load()
    T.eq(BS.NothingToDeposit(bankStep({ { tag = "turnin", questId = 1 } }), bags({})), false)
    T.eq(BS.NothingToDeposit(bankStep({ { tag = "bankwithdraw", items = { 1 } } }), bags({})), false, "Abholen: Bank unbekannt")
  end,

  ["Kein Bank-Schritt oder Gegenstände nur als Namen: nichts tun"] = function()
    local BS = load()
    T.eq(BS.NothingToDeposit({ elements = { { tag = "goto" } } }, bags({})), false)
    T.eq(BS.NothingToDeposit({ elements = { { tag = "bankdeposit", items = { "Fool's Stout Report" } } } }, bags({})), false)
    T.eq(BS.NothingToDeposit(nil, bags({})), false)
  end,
}
