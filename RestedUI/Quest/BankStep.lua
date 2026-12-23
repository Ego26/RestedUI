local ADDON, ns = ...

-- Bank-Schritt ohne etwas zum Einlagern (Nutzerwunsch, Gimblethorn in Tanaris): RestedXP hakt „.bankdeposit“ ab,
-- sobald keiner der Gegenstände in den Taschen ist, lässt den Weg zum Bankier aber offen. Wie Zygor gilt so ein
-- Schritt dann als erledigt – nur wenn er sonst nichts verlangt (Abholen bleibt: was in der Bank liegt, ist unbekannt).
local BS = {}
ns.BankStep = BS

-- Elemente, die einen reinen Bank-Schritt nicht aufhalten sollen
local PASSIVE = { ["goto"] = true, target = true }

-- step = RestedXP-Schritt; count(id) = Anzahl in den Taschen → true, wenn nichts einzulagern ist
function BS.NothingToDeposit(step, count)
  if type(step) ~= "table" or type(step.elements) ~= "table" then return false end
  local any = false
  for _, el in ipairs(step.elements) do
    if type(el) == "table" then
      if el.tag == "bankdeposit" then
        if type(el.items) ~= "table" or #el.items == 0 then return false end
        for _, id in ipairs(el.items) do
          -- Name statt Nummer: Anzahl nicht sicher feststellbar
          if not tonumber(id) then return false end
          if (count(tonumber(id)) or 0) > 0 then return false end
        end
        any = true
      elseif not (el.textOnly or PASSIVE[el.tag]) then
        return false
      end
    end
  end
  return any
end
