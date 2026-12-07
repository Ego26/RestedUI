local ADDON, ns = ...

-- Flugzeiten (Nutzer-Kommentar: Fluguhr fehlte). RestedXP kennt viele Strecken nicht (etwa beim ersten
-- Flug); dann misst RestedUI selbst – vom Abheben bis zur Landung, für alle Charaktere gemeinsam
-- (ns.gdb.flights[Fraktion][Start][Ziel] = Sekunden). Ohne Messung: Schätzung aus Restentfernung.
local FT = {}
ns.FlightTimes = FT

FT.SPEED = 32 -- Yards/s, falls das Spiel im Flug keine Geschwindigkeit nennt
FT.MIN_SEC, FT.MAX_SEC = 10, 1800
FT.TICK = 0.5

function FT.Get(store, faction, a, b)
  local f = store and faction and store[faction]
  if not (f and a and b) then return nil end
  local t = f[a] and f[a][b]
  if t == nil then t = f[b] and f[b][a] end -- Gegenrichtung als Schätzung (wie RestedXP)
  return t
end

function FT.Record(store, faction, a, b, sec)
  if not (store and faction and a and b and sec) or a == b then return false end
  if sec < FT.MIN_SEC or sec > FT.MAX_SEC then return false end
  store[faction] = store[faction] or {}
  store[faction][a] = store[faction][a] or {}
  store[faction][a][b] = math.floor(sec + 0.5)
  return true
end

function FT.Estimate(player, dest, speed)
  if not (player and dest and player.wx and dest.wx) or player.instance ~= dest.instance then return nil end
  local dx, dy = dest.wx - player.wx, dest.wy - player.wy
  local v = (speed and speed > 0) and speed or FT.SPEED
  return math.sqrt(dx * dx + dy * dy) / v
end

-- Restzeit: RestedXPs Flugzeit, sonst gelernte, sonst Schätzung → left, approx, total
function FT.Left(fi, now, learned, estimate)
  if not (fi and fi.started) then return nil end
  local total = fi.sec or learned
  if total then return math.max(0, total - (now - fi.started)), false, total end
  local est = estimate and estimate()
  if est then return math.max(0, est), true, nil end
  return nil
end

-- beim Abheben gemerkter Flug (ns.cdb.flight) nach einem Reload im Flug: gilt, wenn die Spieluhr seitdem
-- weiterlief (kein Neustart) und es nicht länger her ist als ein Flug dauern kann
function FT.Resume(saved, now)
  if not (saved and saved.takeoff and now) then return nil end
  if now < saved.takeoff or now - saved.takeoff > FT.MAX_SEC then return nil end
  return { takeoff = saved.takeoff, dest = saved.dest }
end

-- Spiel ---------------------------------------------------------------------------------------------
local function faction() return UnitFactionGroup and UnitFactionGroup("player") end

-- RestedXPs Flug passt zu diesem Abheben (sonst ist es ein alter Eintrag eines früheren Flugs)
local function flightInfo(self)
  local fi = ns.Adapter and ns.Adapter.GetFlightInfo and ns.Adapter:GetFlightInfo()
  if fi and self.takeoff and math.abs(fi.started - self.takeoff) < 5 then return fi end
  local dest = ns.TaxiHint and ns.TaxiHint.DestId and ns.TaxiHint:DestId()
  return { started = self.takeoff, dest = dest }
end

local function destNode(id)
  if not id then return nil end
  for _, n in ipairs(ns.Adapter:GetFlightNodes() or {}) do
    if n.id == id then return n end
  end
  return nil
end

-- laufender Flug: { name, left, approx, total } oder nil
function FT:Current()
  if not self.flying then return nil end
  local fi = flightInfo(self)
  local node = destNode(fi.dest)
  local learned = FT.Get(ns.gdb and ns.gdb.flights, faction(), fi.src, fi.dest)
  local left, approx, total = FT.Left(fi, GetTime(), learned, function()
    local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
    local speed = GetUnitSpeed and GetUnitSpeed("player") or 0
    return FT.Estimate(ns.Geo.PlayerPoint(HBD), node, speed)
  end)
  local name = node and node.name
  if not name and fi.dest and _G.RXPCData and _G.RXPCData.flightPaths then name = _G.RXPCData.flightPaths[fi.dest] end
  return { name = name, left = left, approx = approx, total = total }
end

-- Abheben und Landen beobachten; bei der Landung die Dauer merken
function FT:Start()
  if self.driver or not CreateFrame then return end
  self.driver = CreateFrame("Frame")
  local acc = 0
  self.driver:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < FT.TICK then return end
    acc = 0
    local onTaxi = UnitOnTaxi and UnitOnTaxi("player") and true or false
    local first = not FT.observed
    FT.observed = true
    if onTaxi == (FT.flying or false) then return end
    if onTaxi then
      -- nach einem Reload im Flug: gemerkten Start und Ziel weiterverwenden (Spieltest: Ziel und Linie fehlten)
      local r = first and FT.Resume(ns.cdb and ns.cdb.flight, GetTime())
      if r then
        FT.flying, FT.takeoff = true, r.takeoff
        if r.dest and ns.TaxiHint and not ns.TaxiHint.destId then ns.TaxiHint.destId = r.dest end
      else
        FT.flying, FT.takeoff = true, GetTime()
        if ns.cdb then
          ns.cdb.flight = { takeoff = FT.takeoff, dest = ns.TaxiHint and ns.TaxiHint.DestId and ns.TaxiHint:DestId() }
        end
      end
    else
      if ns.cdb then ns.cdb.flight = nil end
      local fi = flightInfo(FT)
      if fi.src and ns.gdb then
        ns.gdb.flights = ns.gdb.flights or {}
        FT.Record(ns.gdb.flights, faction(), fi.src, fi.dest, GetTime() - fi.started)
      end
      FT.flying, FT.takeoff = false, nil
    end
    ns.Fire(ns.E.FLIGHT_CHANGED)
  end)
end
