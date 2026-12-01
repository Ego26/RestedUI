local ADDON, ns = ...

-- Verlauf der tatsächlich besuchten Schritte (wie Zygors „Zurück“):
-- leere oder automatisch übersprungene Schritte landen nie im Verlauf.
-- Ein Cursor zeigt auf eine Position in der Liste; nil = beim aktuellen Schritt.
local History = {}
ns.History = History

function History.Record(list, index, max)
  if list[#list] ~= index then list[#list + 1] = index end
  max = max or 100
  while #list > max do table.remove(list, 1) end
end

function History.Back(list, cursor, current)
  -- Cursor aus einer alten (längeren) Liste nie über das Ende hinaus verwenden
  local from = math.min(cursor or (#list + 1), #list + 1)
  for i = from - 1, 1, -1 do
    if list[i] ~= current then return i end
  end
  return nil
end

function History.Forward(list, cursor, current)
  if not cursor then return nil end
  for i = cursor + 1, #list do
    if list[i] ~= current then return i end
  end
  return nil
end
