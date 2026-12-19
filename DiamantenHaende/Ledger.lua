-- Ledger: Buchführung über Käufe und Verkäufe
local _, DH = ...
local L = {}
DH.Ledger = L

function L:Init()
	if not DH.db.ledger.lots then DH.db.ledger.lots = {} end
	if not DH.db.ledger.trades then DH.db.ledger.trades = {} end
	if not DH.db.ledger.stats then DH.db.ledger.stats = {} end
end

-- Kauf buchen
function L:AddBuy(itemID, qty, unitPrice)
	L:Init()
	local cost = unitPrice * qty
	local lot = { c = cost, q = qty, t = time() }
	DH.db.ledger.lots[itemID] = DH.db.ledger.lots[itemID] or {}
	table.insert(DH.db.ledger.lots[itemID], lot)
	
	table.insert(DH.db.ledger.trades, {
		k = "b", i = itemID, q = qty, a = unitPrice, t = time()
	})
	while #DH.db.ledger.trades > 500 do table.remove(DH.db.ledger.trades, 1) end
	
	DH:Fire("LEDGER_UPDATED")
	return cost
end

-- Verkauf buchen, gibt Gewinn zurück
function L:AddSell(itemID, qty, revenue)
	L:Init()
	local lots = DH.db.ledger.lots[itemID]
	if not lots or #lots == 0 then return 0, 0 end
	
	local remaining = qty
	local costBasis = 0
	
	while remaining > 0 and #lots > 0 do
		local lot = lots[1]
		local take = math.min(remaining, lot.q)
		costBasis = costBasis + (lot.c / lot.q) * take
		lot.q = lot.q - take
		lot.c = lot.c - (lot.c / (lot.q + take)) * take
		remaining = remaining - take
		if lot.q <= 0 then table.remove(lots, 1) end
	end
	
	local sold = qty - remaining
	local profit = revenue - costBasis
	
	table.insert(DH.db.ledger.trades, {
		k = "s", i = itemID, q = sold, p = profit, t = time()
	})
	while #DH.db.ledger.trades > 500 do table.remove(DH.db.ledger.trades, 1) end
	
	DH:Fire("LEDGER_UPDATED")
	return profit, sold
end

function L:HasLots(itemID)
	local lots = DH.db.ledger.lots[itemID]
	return lots and #lots > 0
end

function L:LotQty(itemID)
	local lots = DH.db.ledger.lots[itemID]
	if not lots then return 0 end
	local q = 0
	for _, lot in ipairs(lots) do q = q + lot.q end
	return q
end

function L:OpenCapital()
	local cap, qty = 0, 0
	for _, lots in pairs(DH.db.ledger.lots) do
		for _, lot in ipairs(lots) do
			cap = cap + lot.c
			qty = qty + lot.q
		end
	end
	return cap, qty
end

function L:Stats(seconds)
	local since = time() - (seconds or 86400)
	local profit, revenue, spent = 0, 0, 0
	local sells, units = 0, 0
	local best, worst = nil, nil
	
	for _, tx in ipairs(DH.db.ledger.trades) do
		if tx.t >= since then
			if tx.k == "b" then
				spent = spent + tx.a * tx.q
				units = units + tx.q
			elseif tx.k == "s" then
				profit = profit + (tx.p or 0)
				revenue = revenue + (tx.p or 0) + (tx.a or 0) * tx.q
				sells = sells + 1
				units = units + tx.q
				if tx.p then
					if not best or tx.p > best.p then best = tx end
					if not worst or tx.p < worst.p then worst = tx end
				end
			end
		end
	end
	
	local roi = spent > 0 and (profit / spent * 100) or nil
	return {
		profit = profit,
		revenue = revenue,
		spent = spent,
		sells = sells,
		units = units,
		roi = roi,
		best = best,
		worst = worst,
	}
end

function L:Recent(n)
	local out = {}
	for i = #DH.db.ledger.trades, math.max(1, #DH.db.ledger.trades - (n or 10) + 1), -1 do
		table.insert(out, DH.db.ledger.trades[i])
	end
	return out
end

function L:Series(seconds, buckets)
	buckets = buckets or 100
	local now = time()
	local from = seconds and (now - seconds) or (DH.db.ledger.trades[1] and DH.db.ledger.trades[1].t or now)
	local span = now - from
	if span <= 0 then span = 1 end
	
	local series = {}
	for i = 1, buckets do series[i] = 0 end
	
	local running = 0
	for _, tx in ipairs(DH.db.ledger.trades) do
		if tx.t >= from then
			if tx.k == "s" then running = running + (tx.p or 0) end
			local idx = math.floor((tx.t - from) / span * buckets) + 1
			if idx < 1 then idx = 1 end
			if idx > buckets then idx = buckets end
			for i = idx, buckets do series[i] = running end
		end
	end
	
	return series, from, now
end

function L:ResetStats()
	DH.db.ledger.trades = {}
	DH.db.ledger.stats = {}
	DH:Fire("LEDGER_UPDATED")
end

function L:ResetLots()
	DH.db.ledger.lots = {}
	DH:Fire("LEDGER_UPDATED")
end

L:Init()
