-- Vollscan (ReplicateItems, max. alle 15 Minuten) und Schnellscan (gezielte Abfragen)
-- Version 1.1.0 mit 5 Optimierungen:
-- 1. Detailabfragen sparen (Cache)
-- 2. Beste Deals zuerst (Sortierung nach erwartetem Gewinn)
-- 3. Ein Klick weniger (Live-Preise direkt verwenden)
-- 4. Ballast entfernen (alte Items filtern)
-- 5. Tempo-Anzeige (Statistik)
local _, DH = ...
local S = {}
DH.Scanner = S

S.COOLDOWN      = 15 * 60
S.SLICE         = 1500      -- Auktionen pro Frame lesen (kein Ruckeln)
S.MAX_LEVELS    = 40        -- gespeicherte Preisstufen unter Händlerpreis pro Item
S.HIST_DAYS     = 14
S.state         = "idle"    -- idle | waiting | reading | pricing
S.progress      = 0

-- Neue Optimierungs-Einstellungen
S.CACHE_TTL         = 30    -- Sekunden, für die Cache-Werte gelten
S.LIVE_MAX_AGE      = 2     -- Sekunden, bis Live-Preise als veraltet gelten
S.PRUNE_DAYS        = 7     -- Tage, nach denen inaktive Items entfernt werden
S.SPEED_ENABLED     = true  -- Tempo-Anzeige aktivieren

-- Statistik für Tempo-Anzeige
S.stats = {
	lastDuration = 0,
	lastChecked = 0,
	lastDetails = 0,
	roundCount = 0,
}

local reader = CreateFrame("Frame")
reader:Hide()

local agg, total, index, scanStart
local pending = {}      -- itemIDs, deren Händlerpreis noch geladen wird
local pendingCount = 0

-- Cache für Detailabfragen (Vermeidung von redundanten Abfragen)
local detailCache = {}  -- [itemID] = { min=..., qty=..., t=..., levels=... }

function S:CooldownLeft()
	return math.max(0, (DH.db.lastReplicate or 0) + S.COOLDOWN - time())
end

function S:IsBusy() return S.state ~= "idle" end

function S:StatusText()
	if S.state == "waiting" then return "Warte auf Server…" end
	if S.state == "reading" then return string.format("Lese Auktionen… %d%%", S.progress * 100) end
	if S.state == "pricing" then return string.format("Lade Händlerpreise… (%d)", pendingCount) end
	if S.quickRunning then
		if S.quickPhase == "browse" then
			return string.format("Schnellscan: Sammeln %d/%d", S.quickDone or 0, S.quickTotal or 0)
		elseif S.quickPhase == "detail" then
			return string.format("Schnellscan: Details %d/%d (%.1fs)", S.quickDone or 0, S.quickTotal or 0,
				GetTime() - (S.quickStart or GetTime()))
		end
	end
	return nil
end

-- Tempo-Anzeige: Formatiert die letzte Scan-Dauer
function S:SpeedText()
	if not DH.settings.quickShowSpeed then return nil end
	if S.stats.lastDuration <= 0 then return nil end
	return string.format("Letzte Runde: %.1fs · %d Items · %d Details",
		S.stats.lastDuration, S.stats.lastChecked, S.stats.lastDetails)
end

----------------------------------------------------------------------
-- Cache-Verwaltung für Detailabfragen (Optimierung 1)
----------------------------------------------------------------------
local function CacheGet(itemID)
	local c = detailCache[itemID]
	if not c then return nil end
	if time() - c.t > S.CACHE_TTL then
		detailCache[itemID] = nil
		return nil
	end
	return c
end

local function CacheSet(itemID, min, qty, levels)
	detailCache[itemID] = {
		min = min,
		qty = qty,
		levels = levels,
		t = time(),
	}
end

local function CacheChanged(itemID, newMin, newQty)
	local c = detailCache[itemID]
	if not c then return true end
	return c.min ~= newMin or c.qty ~= newQty
end

----------------------------------------------------------------------
-- Ballast entfernen (Optimierung 4)
----------------------------------------------------------------------
local function PruneOldItems()
	local cutoff = time() - S.PRUNE_DAYS * 86400
	local m = DH:Market()
	local removed = 0
	
	for itemID, it in pairs(m.items) do
		-- Item wurde seit vielen Tagen nicht mehr im AH gesehen
		if (it.t or 0) < cutoff and (it.q or 0) == 0 then
			m.items[itemID] = nil
			removed = removed + 1
		elseif it.m and it.m > 0 then
			-- Händlerpreis zu niedrig für Mindestgewinn
			local vendor = DH:VendorPrice(itemID)
			if vendor and vendor > 0 then
				local veff = DH.Deals:EffectiveVendor(vendor)
				local stackSize = DH:StackSize(itemID)
				if not DH.Deals:Qualifies(it.m, veff, stackSize) then
					-- Kein Deal möglich, aber behalte für zukünftige scans
					-- Nur entfernen wenn sehr alt
					if (it.t or 0) < cutoff then
						m.items[itemID] = nil
						removed = removed + 1
					end
				end
			end
		end
	end
	
	if removed > 0 then
		DH:Print(string.format("Ballast entfernt: %d alte Items aus der Kandidatenliste.", removed))
	end
end

----------------------------------------------------------------------
-- Vollscan
----------------------------------------------------------------------
function S:StartFull()
	if not DH.ahOpen then
		DH:Print("Stell dich an einen Auktionator, dann geht's los.")
		return
	end
	if S.state ~= "idle" then return end
	local left = S:CooldownLeft()
	if left > 0 then
		DH:Print("Vollscan erst wieder in " .. DH:Clock(left) .. " erlaubt. Bis dahin: Schnellscan.")
		return
	end
	S.ownRequest = true
	C_AuctionHouse.ReplicateItems()
end

-- Mitbekommen, wenn wir oder ein anderes Addon (z. B. Auctionator) einen Vollscan anfordern
hooksecurefunc(C_AuctionHouse, "ReplicateItems", function()
	DH.db.lastReplicate = time()
	if S.state == "idle" then
		S.state = "waiting"
		S.waitStart = GetTime()
		local own = S.ownRequest
		S.ownRequest = nil
		if own then DH:Print("Vollscan angefordert… die Affen zählen.") end
		C_Timer.After(90, function()
			if S.state == "waiting" and GetTime() - S.waitStart >= 89 then
				S.state = "idle"
				DH:Print("Der Server hat nicht geantwortet (vermutlich lief gerade erst ein Vollscan). Später nochmal.")
				DH:RequestRefresh()
			end
		end)
		DH:RequestRefresh()
	end
end)

DH:On("REPLICATE_ITEM_LIST_UPDATE", function()
	-- Feuert mehrfach; nur das erste Mal nach einer Anforderung lesen
	if S.state ~= "waiting" then return end
	S.state = "reading"
	agg = {}
	total = C_AuctionHouse.GetNumReplicateItems() or 0
	index = 0
	scanStart = time()
	S.progress = 0
	reader:Show()
	DH:RequestRefresh()
end)

reader:SetScript("OnUpdate", function(self)
	if not DH.ahOpen then
		self:Hide()
		S.state = "idle"
		agg = nil
		DH:Print("Auktionshaus geschlossen – Scan abgebrochen.")
		DH:RequestRefresh()
		return
	end
	local last = math.min(total - 1, index + S.SLICE - 1)
	local GetInfo = C_AuctionHouse.GetReplicateItemInfo
	for i = index, last do
		local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = GetInfo(i)
		if itemID and count and count > 0 and buyout and buyout > 0 then
			local unit = math.floor(buyout / count)
			local a = agg[itemID]
			if not a then
				a = { lv = {}, q = 0, n = 0, m = unit }
				agg[itemID] = a
			end
			a.lv[unit] = (a.lv[unit] or 0) + count
			a.q = a.q + count
			a.n = a.n + 1
			if unit < a.m then a.m = unit end
			if count > 1 then a.multi = true end
		end
	end
	index = last + 1
	S.progress = total > 0 and (index / total) or 1
	if index >= total then
		self:Hide()
		S:Finalize()
	end
end)

-- Preisstufen unter Händlerpreis als flache Liste { p1, q1, p2, q2, ... } bauen
local function BuildLevels(a, vendor)
	local prices = {}
	for p in pairs(a.lv) do
		if p < vendor then table.insert(prices, p) end
	end
	if #prices == 0 then return nil end
	table.sort(prices)
	local flat = {}
	for i = 1, math.min(#prices, S.MAX_LEVELS) do
		flat[#flat + 1] = prices[i]
		flat[#flat + 1] = a.lv[prices[i]]
	end
	return flat
end

local function StoreItem(m, itemID, a, vendor, day)
	local it = m.items[itemID]
	if not it then it = {}; m.items[itemID] = it end
	it.m, it.q, it.n, it.t = a.m, a.q, a.n, scanStart
	it.lv = (vendor and vendor > 0) and BuildLevels(a, vendor) or nil
	if a.multi and not DH.db.kind[itemID] then DH.db.kind[itemID] = "c" end
	-- Tages-Tiefstpreis für die Datenbank
	local h = m.hist[itemID]
	if not h then h = {}; m.hist[itemID] = h end
	if not h[day] or a.m < h[day] then h[day] = a.m end
end

function S:Finalize()
	local m = DH:Market()
	local day = math.floor(time() / 86400)
	S.state = "pricing"
	wipe(pending)
	pendingCount = 0

	-- Items, die im neuen Scan fehlen, sind ausverkauft
	for itemID, it in pairs(m.items) do
		if not agg[itemID] then
			it.q, it.n, it.lv = 0, 0, nil
		end
	end

	local count = 0
	for itemID, a in pairs(agg) do
		count = count + 1
		local vendor = DH:VendorPrice(itemID, true)
		if vendor == nil then
			pending[itemID] = a
			pendingCount = pendingCount + 1
		end
		StoreItem(m, itemID, a, vendor, day)
	end

	-- Alte Historie aufräumen
	for itemID, h in pairs(m.hist) do
		local any = false
		for d in pairs(h) do
			if d < day - S.HIST_DAYS then h[d] = nil else any = true end
		end
		if not any then m.hist[itemID] = nil end
	end

	-- Ballast entfernen nach Vollscan
	PruneOldItems()
	
	m.lastScan = scanStart
	m.auctions = total
	m.itemCount = count
	S.lastSummary = { auctions = total, items = count }

	if pendingCount == 0 then
		S:Done()
	else
		-- Spätestens nach 20 Sekunden fertig melden; Nachzügler werden trotzdem eingepflegt
		C_Timer.After(20, function() if S.state == "pricing" then S:Done() end end)
	end
	DH.Deals:Compute()
end

function S:Done()
	S.state = "idle"
	local sum = S.lastSummary or {}
	if DH.Deals.dirty then DH.Deals:Compute() end
	local deals = DH.Deals.list and #DH.Deals.list or 0
	DH:Fire("SCAN_DONE", "full")
	DH:Print(string.format("Vollscan fertig: %s Auktionen, %s Items, |cff00ff96%d Deals|r.",
		DH:Num(sum.auctions), DH:Num(sum.items), deals))
	if deals > 0 then DH:Monkey() end
	-- Rohdaten erst freigeben, wenn keine Preise mehr ausstehen
	if pendingCount == 0 then agg = nil end
	DH:RequestRefresh()
end

DH:On("GET_ITEM_INFO_RECEIVED", function(itemID, success)
	local a = pending[itemID]
	if not a then return end
	pending[itemID] = nil
	pendingCount = pendingCount - 1
	local vendor = success and DH:VendorPrice(itemID) or nil
	if vendor and vendor > 0 then
		local m = DH:Market()
		StoreItem(m, itemID, a, vendor, math.floor(time() / 86400))
		DH.Deals:MarkDirty()
	end
	if pendingCount <= 0 then
		pendingCount = 0
		agg = nil
		if S.state == "pricing" then S:Done() end
	end
end)

----------------------------------------------------------------------
-- Schnellscan: nur Items, die zuletzt Deals waren oder knapp davor lagen
----------------------------------------------------------------------
function S:QuickCandidates()
	local m = DH:Market()
	local list = {}
	for itemID, it in pairs(m.items) do
		local v = (DH.db.vendor[itemID] or DH.db.vfix[itemID]) and DH:VendorPrice(itemID)
		if v and v > 0 and it.m and it.m < v * 1.25 and DH.Safety:Allowed(itemID) ~= false then
			table.insert(list, { id = itemID, gap = it.m / v })
		end
	end
	
	--Optimierung 2: Nach erwartetem Gewinn sortieren (nicht nur nach Gap)
	if DH.settings.quickSortByProfit then
		table.sort(list, function(a, b)
			local pa = DH.Deals:ExpectedProfit(a.id, a.gap * (DH:VendorPrice(a.id) or 1), 1)
			local pb = DH.Deals:ExpectedProfit(b.id, b.gap * (DH:VendorPrice(b.id) or 1), 1)
			if pa ~= pb then return pa > pb end
			return a.gap < b.gap
		end)
	else
		table.sort(list, function(a, b) return a.gap < b.gap end)
	end
	return list
end

-- Ablauf: 1) Sammelabfragen mit je 100 Items (Tiefstpreis) – sehr schnell
--         2) Nur Items, deren Tiefstpreis wirklich lohnt, bekommen eine Detailabfrage (Preisstufen)
S.BATCH = 100

local function QuickFinished()
	if not S.quickRunning then return end
	if S.quickPhase == "browse" and S.browseLeft > 0 then return end
	if S.quickPhase == "detail" and S.quickDone < S.quickTotal then return end
	if S.quickPhase == "browse" then
		-- Phase 2 starten: Detailabfragen
		S.quickPhase = "detail"
		
		-- Optimierung 1: Cache-Prüfung - nur Items abfragen, die sich geändert haben
		local list = {}
		local skipped = 0
		for _, id in ipairs(S.detailList) do
			local m = DH:Market()
			local it = m.items[id]
			local cached = CacheGet(id)
			if cached and it and not CacheChanged(id, it.m, it.q) then
				-- Cache nutzen: keine neue Abfrage nötig
				skipped = skipped + 1
				if it then
					it.lv = cached.levels
					it.live = cached.t
				end
			else
				table.insert(list, id)
			end
		end
		
		if skipped > 0 then
			DH:Print(string.format("Cache gespart: %d Detailabfragen übersprungen.", skipped))
		end
		
		S.quickTotal, S.quickDone = #list, 0
		S.stats.lastDetails = #list
		if #list == 0 then return QuickFinished() end
		
		for _, id in ipairs(list) do
			DH.Search:Query(id, function(result, itemID)
				S.quickDone = S.quickDone + 1
				if result then 
					S:ApplyLive(itemID, result)
					-- Cache aktualisieren
					local m = DH:Market()
					local it = m.items[itemID]
					if it then
						CacheSet(itemID, it.m, it.q, it.lv)
					end
				end
				QuickFinished()
				DH:RequestRefresh()
			end)
		end
		return
	end
	
	-- Schnellscan abgeschlossen
	S.quickRunning = false
	if DH.Deals.dirty then DH.Deals:Compute() end
	local secs = GetTime() - (S.quickStart or GetTime())
	local n = #DH.Deals.list
	
	-- Optimierung 5: Tempo-Statistik aktualisieren
	S.stats.lastDuration = secs
	S.stats.lastChecked = S.quickChecked or 0
	S.stats.roundCount = S.stats.roundCount + 1
	
	DH:Fire("SCAN_DONE", "quick")
	-- Neue Treffer = Items, die beim letzten Lauf noch kein Deal waren
	local fresh = 0
	local seen = S.lastDealIDs or {}
	local now = {}
	for _, d in ipairs(DH.Deals.list) do
		now[d.id] = true
		if not seen[d.id] then fresh = fresh + 1 end
	end
	S.lastDealIDs = now
	if not S.quickAuto then
		local speedMsg = ""
		if DH.settings.quickShowSpeed then
			speedMsg = string.format(" (%.1fs, %d Items, %d Details)", secs, S.quickChecked or 0, S.stats.lastDetails)
		end
		DH:Print(string.format("Schnellscan fertig in %d Sek.: %d Items geprüft, |cff00ff96%d Deals|r.%s", 
			secs, S.quickChecked or 0, n, speedMsg))
		if n > 0 then DH:Monkey() end
	elseif fresh > 0 then
		-- Wiederholung: nur melden, wenn neue Deals aufgetaucht sind
		DH:Print(string.format("Neue Deals: |cff00ff96%d|r (insgesamt %d).", fresh, n))
		DH:Monkey()
	end
	S.lastDealCount = n
	S:ScheduleRepeat()
	DH:RequestRefresh()
end

----------------------------------------------------------------------
-- Wiederholung (Kontrollkästchen "Wdh."): nur solange das AH offen ist und
-- das DiamantenHände-Fenster sichtbar ist. Kein Kauf passiert automatisch.
----------------------------------------------------------------------
S.INTERVALS = { 1, 5, 10, 20, 30, 60 }

function S:ScheduleRepeat(now)
	if DH.settings.quickRepeat and DH.ahOpen and not S.quickStopped then
		S.nextQuick = GetTime() + (now and 0.5 or math.max(1, DH.settings.quickInterval or 1))
	else
		S.nextQuick = nil
	end
end

function S:SetRepeat(on)
	DH.settings.quickRepeat = on and true or false
	S.quickStopped = false
	if on and not S.quickRunning then S:ScheduleRepeat(true) elseif not on then S.nextQuick = nil end
	DH:RequestRefresh()
end

function S:CycleInterval(dir)
	local cur = DH.settings.quickInterval or 1
	local idx = 1
	for i, v in ipairs(S.INTERVALS) do if v == cur then idx = i end end
	idx = idx + (dir or 1)
	if idx > #S.INTERVALS then idx = 1 elseif idx < 1 then idx = #S.INTERVALS end
	DH.settings.quickInterval = S.INTERVALS[idx]
	if S.nextQuick then S:ScheduleRepeat() end
	DH:RequestRefresh()
end

local function CanRepeatNow()
	if not DH.ahOpen or S.quickRunning or S.state ~= "idle" then return false end
	-- Während eines Kaufs nicht dazwischenfunken
	local bs = DH.Buyer and DH.Buyer.state
	if bs == "live" or bs == "quoting" or bs == "confirm" or bs == "buying" then return false end
	-- Nur wenn unser Fenster sichtbar ist (sonst stört es die normale AH-Suche)
	if not (DH.UI and DH.UI.frame and DH.UI.frame:IsShown()) then return false end
	return true
end

local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
	acc = acc + (elapsed or 0)
	if acc < 0.5 then return end
	acc = 0
	if S.nextQuick and GetTime() >= S.nextQuick and CanRepeatNow() then
		S.nextQuick = nil
		S:StartQuick(true)
		if not S.quickRunning then S:ScheduleRepeat() end
	end
end)

function S:StartQuick(auto)
	if not DH.ahOpen then
		if not auto then DH:Print("Stell dich an einen Auktionator.") end
		return
	end
	if not auto and (S.quickRunning or S.nextQuick) then
		-- Knopf während Lauf oder Wartezeit: alles stoppen
		local wasWaiting = not S.quickRunning
		S.quickRunning = false
		S.nextQuick = nil
		S.quickStopped = true
		DH.Search:Clear()
		DH.Search:ClearBrowse()
		DH:Print(wasWaiting and "Wiederholung pausiert. Schnellscan startet sie wieder." or "Schnellscan gestoppt.")
		DH:RequestRefresh()
		return
	end
	if S.quickRunning then return end
	local list = S:QuickCandidates()
	if #list == 0 then
		if not auto then DH:Print("Noch keine Kandidaten – zuerst einen Vollscan machen.") end
		return
	end
	S.quickStopped = false
	S.quickAuto = auto and true or false
	if not auto then S.lastDealCount = #DH.Deals.list end
	S.quickRunning = true
	S.quickStart = GetTime()
	S.quickPhase = "browse"
	S.quickChecked = #list
	S.detailList = {}
	local batches = math.ceil(#list / S.BATCH)
	S.browseLeft = batches
	S.quickTotal, S.quickDone = batches, 0
	local m = DH:Market()
	local veffOf = function(id) return DH.Deals:EffectiveVendor(DH:VendorPrice(id) or 0) end
	for bi = 1, batches do
		local ids = {}
		for i = (bi - 1) * S.BATCH + 1, math.min(#list, bi * S.BATCH) do ids[#ids + 1] = list[i].id end
		DH.Search:Browse(ids, function(result, sent)
			if not S.quickRunning then return end
			S.browseLeft = S.browseLeft - 1
			S.quickDone = S.quickDone + 1
			for _, id in ipairs(sent) do
				local r = result and result[id]
				local it = m.items[id]
				if r then
					if it then it.m = r.min; it.q = r.qty end
					if DH.Deals:Qualifies(r.min, veffOf(id), DH:StackSize(id)) then
						table.insert(S.detailList, id)
					elseif it then
						it.lv, it.live = nil, time()   -- nichts mehr unter Händlerpreis
					end
				elseif result and it then
					it.lv, it.q, it.live = nil, 0, time()  -- ausverkauft
				end
			end
			DH.Deals:MarkDirty()
			QuickFinished()
			DH:RequestRefresh()
		end)
	end
	if not auto then DH:Print(string.format("Schnellscan: %d Items in %d Sammelabfragen …", #list, batches)) end
	DH:RequestRefresh()
end

function S:QuickText()
	if not S.quickRunning then
		if S.nextQuick then
			return string.format("Stopp (nächster in %ds)", math.max(0, math.ceil(S.nextQuick - GetTime())))
		end
		return nil
	end
	if S.quickPhase == "browse" then
		return string.format("Stopp (Sammeln %d/%d)", S.quickDone or 0, S.quickTotal or 0)
	end
	return string.format("Stopp (Details %d/%d)", S.quickDone or 0, S.quickTotal or 0)
end

-- Live-Ergebnis in die Datenbank übernehmen
function S:ApplyLive(itemID, result)
	local m = DH:Market()
	local it = m.items[itemID]
	if not it then it = {}; m.items[itemID] = it end
	local vendor = DH:VendorPrice(itemID, true) or 0
	local q, minP = 0, nil
	local flat = {}
	for _, l in ipairs(result.levels) do
		q = q + l.qty
		if not minP or l.price < minP then minP = l.price end
		if l.price < vendor and #flat < S.MAX_LEVELS * 2 then
			flat[#flat + 1] = l.price
			flat[#flat + 1] = l.qty
		end
	end
	it.q, it.m, it.t = q, minP or it.m, time()
	it.lv = (#flat > 0) and flat or nil
	it.live = time()
	DH.Deals:MarkDirty()
end

DH:Listen("AH_OPEN", function()
	if DH.settings.autoScan and S:CooldownLeft() == 0 then
		C_Timer.After(1.5, function()
			if DH.ahOpen and S.state == "idle" and S:CooldownLeft() == 0 then S:StartFull() end
		end)
	end
end)

DH:Listen("AH_CLOSE", function()
	S.quickRunning = false
	S.nextQuick = nil
end)

DH:Listen("AH_OPEN", function()
	S.quickStopped = false
	if DH.settings.quickRepeat then
		C_Timer.After(2, function() if DH.ahOpen and not S.quickRunning then S:ScheduleRepeat(true) end end)
	end
end)
