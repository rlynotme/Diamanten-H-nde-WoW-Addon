-- Gezielte Live-Abfragen einzelner Items (gedrosselt, Blizzard-Limit: 100 pro Minute)
local _, DH = ...
local Search = {}
DH.Search = Search

local MIN_INTERVAL = 0.5   -- Sekunden zwischen zwei Einzelabfragen; zusätzlich wartet jede Abfrage auf Blizzards Freigabe
local TIMEOUT      = 4

local queue   = {}   -- { itemID, callback, prio }
local current = nil  -- laufende Abfrage
local lastSend = 0
local browse = nil   -- laufende Sammelabfrage (Schnellscan)

local function Sorts()
	local priceSort = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0
	return { { sortOrder = priceSort, reverseSort = false } }
end

local function ItemKeyFor(itemID, withLevel)
	local ilvl = 0
	if withLevel then
		local _, _, _, itemLevel = (C_Item and C_Item.GetItemInfo or GetItemInfo)(itemID)
		ilvl = itemLevel or 0
	end
	return C_AuctionHouse.MakeItemKey(itemID, ilvl)
end

-- Ergebnis-Format für Rückrufe:
--   kind = "c" (Handelsware) oder "i" (Einzelauktionen)
--   levels = { {price=, qty=}, ... } aufsteigend nach Stückpreis
--   auctions (nur "i") = { {id=, buyout=, qty=, unit=}, ... } aufsteigend
local function Finish(result)
	local c = current
	current = nil
	if c and c.callback then
		local ok, err = pcall(c.callback, result, c.itemID)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
	C_Timer.After(MIN_INTERVAL, function() Search:Pump() end)
end

function Search:Pump()
	if current or browse or #queue == 0 or not DH.ahOpen then return end
	if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
		C_Timer.After(0.5, function() Search:Pump() end)
		return
	end
	local wait = MIN_INTERVAL - (GetTime() - lastSend)
	if wait > 0 then
		C_Timer.After(wait, function() Search:Pump() end)
		return
	end
	local job = table.remove(queue, 1)
	current = job
	lastSend = GetTime()
	local kind = DH.db.kind[job.itemID]
	if not kind then kind = (DH:StackSize(job.itemID) > 1) and "c" or "i" end
	job.guess = kind
	job.key = ItemKeyFor(job.itemID, kind == "i" and not job.plainKey)
	C_AuctionHouse.SendSearchQuery(job.key, Sorts(), true)
	local token = job
	C_Timer.After(TIMEOUT, function()
		if current == token then
			-- Bei Einzelauktionen einmal ohne Itemstufe probieren
			if token.guess == "i" and not token.plainKey then
				token.plainKey = true
				current = nil
				table.insert(queue, 1, token)
				Search:Pump()
			else
				Finish(nil)
			end
		end
	end)
end

-- prio = true: vorne einreihen (z. B. ausgewählter Deal)
function Search:Query(itemID, callback, prio)
	-- Doppelte Aufträge zusammenfassen
	for i, job in ipairs(queue) do
		if job.itemID == itemID then
			job.callback = callback or job.callback
			if prio and i > 1 then table.remove(queue, i); table.insert(queue, 1, job) end
			Search:Pump()
			return
		end
	end
	local job = { itemID = itemID, callback = callback }
	if prio then table.insert(queue, 1, job) else table.insert(queue, job) end
	Search:Pump()
end

function Search:Clear()
	wipe(queue)
end

function Search:QueueSize() return #queue + (current and 1 or 0) end

----------------------------------------------------------------------
-- Ergebnisse lesen
----------------------------------------------------------------------
function Search:ReadCommodity(itemID)
	local levels = {}
	local n = C_AuctionHouse.GetNumCommoditySearchResults(itemID) or 0
	local last
	for i = 1, n do
		local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
		if r and r.unitPrice and r.quantity then
			local q = r.quantity - (r.numOwnerItems or 0)
			if q > 0 then
				if last and last.price == r.unitPrice then
					last.qty = last.qty + q
				else
					last = { price = r.unitPrice, qty = q }
					table.insert(levels, last)
				end
			end
		end
	end
	table.sort(levels, function(a, b) return a.price < b.price end)
	return levels
end

-- WICHTIG (Forever): Eine Zeile der Item-Suche bündelt mehrere Einzelauktionen zu je 1 Stück.
-- buyoutAmount ist der Preis für EIN Stück, quantity die Anzahl in der Zeile.
-- PlaceBid(auctionID, buyoutAmount) kauft genau ein Stück zu diesem Preis.
function Search:ReadItems(itemKey)
	local auctions, byPrice = {}, {}
	local n = C_AuctionHouse.GetNumItemSearchResults(itemKey) or 0
	for i = 1, n do
		local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
		if r and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem then
			local avail = r.quantity or 1
			if avail < 1 then avail = 1 end
			local unit = r.buyoutAmount
			table.insert(auctions, { id = r.auctionID, buyout = unit, qty = 1, avail = avail, unit = unit, key = r.itemKey })
			byPrice[unit] = (byPrice[unit] or 0) + avail
		end
	end
	table.sort(auctions, function(a, b) return a.unit < b.unit end)
	local levels = {}
	for p, q in pairs(byPrice) do table.insert(levels, { price = p, qty = q }) end
	table.sort(levels, function(a, b) return a.price < b.price end)
	return levels, auctions
end

----------------------------------------------------------------------
-- Sammelabfrage: bis zu 100 Items mit EINER Anfrage (nur Tiefstpreis + Menge)
-- Grundlage für den schnellen Schnellscan.
----------------------------------------------------------------------
local browseQueue = {}

local function BrowseSorts()
	local E = Enum and Enum.AuctionHouseSortOrder
	return { { sortOrder = E and E.Price or 0, reverseSort = false }, { sortOrder = E and E.Name or 1, reverseSort = false } }
end

function Search:BrowsePump()
	if browse or #browseQueue == 0 or not DH.ahOpen then return end
	if current or (C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady()) then
		C_Timer.After(0.3, function() Search:BrowsePump() end)
		return
	end
	local job = table.remove(browseQueue, 1)
	browse = job
	local keys = {}
	for _, id in ipairs(job.ids) do keys[#keys + 1] = C_AuctionHouse.MakeItemKey(id) end
	lastSend = GetTime()
	C_AuctionHouse.SearchForItemKeys(keys, BrowseSorts())
	C_Timer.After(6, function()
		if browse == job then
			browse = nil
			pcall(job.cb, nil, job.ids)
			Search:BrowsePump()
		end
	end)
end

-- cb(result, ids): result = { [itemID] = { min = Stückpreis, qty = Menge } } oder nil bei Zeitüberschreitung
function Search:Browse(ids, cb)
	table.insert(browseQueue, { ids = ids, cb = cb })
	Search:BrowsePump()
end

function Search:MarkForeign() if browse then browse.foreign = true end end
function Search:BrowseBusy() return browse ~= nil or #browseQueue > 0 end
function Search:ClearBrowse() wipe(browseQueue) end

DH:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
	local job = browse
	if not job then return end
	browse = nil
	if job.foreign then
		-- Jemand hat zwischendurch selbst gesucht: Ergebnis gehört nicht uns
		pcall(job.cb, nil, job.ids)
		C_Timer.After(0.4, function() Search:BrowsePump(); Search:Pump() end)
		return
	end
	local out = {}
	for _, r in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
		local id = r.itemKey and r.itemKey.itemID
		if id and r.minPrice and r.minPrice > 0 then
			local o = out[id]
			if not o or r.minPrice < o.min then out[id] = { min = r.minPrice, qty = r.totalQuantity or 0 } end
		end
	end
	local ok, err = pcall(job.cb, out, job.ids)
	if not ok and geterrorhandler then geterrorhandler()(err) end
	C_Timer.After(0.4, function() Search:BrowsePump(); Search:Pump() end)
end)

DH:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
	if current and current.itemID == itemID then
		DH.db.kind[itemID] = "c"
		Finish({ kind = "c", levels = Search:ReadCommodity(itemID) })
	end
end)

DH:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
	if current and itemKey and itemKey.itemID == current.itemID then
		DH.db.kind[current.itemID] = "i"
		local levels, auctions = Search:ReadItems(itemKey)
		if #auctions == 0 and not current.plainKey and (itemKey.itemLevel or 0) > 0 then
			-- Itemstufe passte evtl. nicht: einmal ohne Stufe wiederholen
			local job = current
			job.plainKey = true
			current = nil
			table.insert(queue, 1, job)
			C_Timer.After(MIN_INTERVAL, function() Search:Pump() end)
			return
		end
		Finish({ kind = "i", levels = levels, auctions = auctions, key = itemKey })
	end
end)

DH:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() Search:Pump(); Search:BrowsePump() end)

-- Eigene Suchen des Spielers im normalen AH nicht mit unseren Sammelabfragen verwechseln
if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then
	hooksecurefunc(C_AuctionHouse, "SendBrowseQuery", function()
		if browse then browse.foreign = true end
	end)
end

DH:Listen("AH_CLOSE", function()
	wipe(queue)
	wipe(browseQueue)
	browse = nil
	current = nil
end)
