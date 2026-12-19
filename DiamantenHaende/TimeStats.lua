-- Kaufzeiten: sammelt nach jedem Scan, wie viel Gewinn gerade im AH liegt,
-- aufgeteilt nach Wochentag und Stunde (7 x 24 Felder).
local _, DH = ...
local T = {}
DH.TimeStats = T

T.DAYS = { "Mo", "Di", "Mi", "Do", "Fr", "Sa", "So" }

local function db() return DH.db.times end

-- Wochentag 1 = Montag ... 7 = Sonntag, Stunde 0..23
function T:Slot(t)
	local d = date("*t", t or time())
	local wd = ((d.wday + 5) % 7) + 1
	return wd, d.hour, wd * 24 + d.hour
end

local function Cell(key)
	local b = db().b
	local c = b[key]
	if not c then
		c = { n = 0, d = 0, p = 0, hit = 0, bp = 0, bn = 0 }
		b[key] = c
	end
	return c
end

-- Nach jedem Scan: Anzahl Deals und gesamter möglicher Gewinn
function T:RecordScan(kind)
	local list = DH.Deals.list
	local profit = 0
	for _, d in ipairs(list) do profit = profit + (d.profit or 0) end
	local _, _, key = T:Slot()
	local c = Cell(key)
	-- Eng hintereinander laufende Wiederholungen nicht übergewichten:
	-- pro Feld höchstens ein Messpunkt alle 2 Minuten
	local now = time()
	if c.last and now - c.last < 120 and kind == "quick" then
		-- letzten Messpunkt durch den neueren ersetzen (Mittel bleibt fair)
		c.d = c.d - (c.lastD or 0) + #list
		c.p = c.p - (c.lastP or 0) + profit
		c.hit = c.hit - (c.lastHit or 0) + ((#list > 0) and 1 or 0)
	else
		c.n = c.n + 1
		c.d = c.d + #list
		c.p = c.p + profit
		c.hit = c.hit + ((#list > 0) and 1 or 0)
	end
	c.last, c.lastD, c.lastP, c.lastHit = now, #list, profit, (#list > 0) and 1 or 0
	if (db().since or 0) == 0 then db().since = now end
end

function T:RecordBuy(profit)
	local _, _, key = T:Slot()
	local c = Cell(key)
	c.bn = c.bn + 1
	c.bp = c.bp + (profit or 0)
	if (db().since or 0) == 0 then db().since = time() end
end

-- Wert eines Feldes für die gewählte Kennzahl (nil = keine Daten)
function T:Value(wd, hour, metric)
	local c = db().b[wd * 24 + hour]
	if not c then return nil end
	if metric == "bought" then
		if c.bn == 0 and c.n == 0 then return nil end
		return c.bp, c
	end
	if c.n == 0 then return nil end
	if metric == "deals" then return c.d / c.n, c end
	if metric == "chance" then return c.hit / c.n, c end
	return c.p / c.n, c
end

-- Beste Felder (mit Mindestanzahl Messungen)
function T:Best(metric, count, minN)
	local out = {}
	for wd = 1, 7 do
		for h = 0, 23 do
			local v, c = T:Value(wd, h, metric)
			if v and v > 0 and (metric == "bought" or c.n >= (minN or 2)) then
				out[#out + 1] = { wd = wd, h = h, v = v, n = c.n }
			end
		end
	end
	table.sort(out, function(a, b) return a.v > b.v end)
	while #out > (count or 3) do table.remove(out) end
	return out
end

-- Bester Zeitraum je Stunde über alle Tage (für "Wann lohnt es sich heute noch?")
function T:Totals()
	local n, cells = 0, 0
	for _, c in pairs(db().b) do n = n + c.n; cells = cells + 1 end
	return n, cells, db().since
end

function T:Reset()
	wipe(db().b)
	db().since = 0
	DH:Print("Kaufzeiten-Statistik zurückgesetzt.")
	DH:Fire("TIMES_UPDATED")
end

DH:Listen("SCAN_DONE", function(kind)
	T:RecordScan(kind)
	DH:Fire("TIMES_UPDATED")
end)

DH:Listen("DEAL_BOUGHT", function(_, profit)
	T:RecordBuy(profit)
	DH:Fire("TIMES_UPDATED")
end)
