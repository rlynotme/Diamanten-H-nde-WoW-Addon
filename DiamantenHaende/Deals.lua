-- Deal-Berechnung: findet Items, die unter Händlerpreis im AH liegen
local _, DH = ...
local D = {}
DH.Deals = D

D.list = {}
D.dirty = true
D._totals = { n = 0, qty = 0, cost = 0, profit = 0 }

function D:MarkDirty()
	D.dirty = true
	DH:RequestRefresh()
end

-- Effektiver Händlerpreis (mit Sicherheitsabzug)
function D:EffectiveVendor(base)
	if not base or base <= 0 then return 0 end
	local safety = (DH.settings.safety or 0) / 100
	return math.floor(base * (1 - safety) + 0.5)
end

-- Prüft, ob ein Preis einen Deal darstellt
function D:Qualifies(ahPrice, vendorPrice, stackSize)
	if not ahPrice or ahPrice <= 0 then return false end
	if not vendorPrice or vendorPrice <= 0 then return false end
	if ahPrice >= vendorPrice then return false end
	
	local s = DH.settings
	local perUnit = vendorPrice - ahPrice
	
	if s.usePercent then
		local pct = perUnit / ahPrice * 100
		if pct < (s.minPercent or 0) then return false end
	elseif s.useCopper then
		local minCopper = s.minCopper or 0
		if s.copperPer == "stack" and stackSize and stackSize > 1 then
			if perUnit * stackSize < minCopper then return false end
		else
			if perUnit < minCopper then return false end
		end
	end
	return true
end

-- Berechnet alle Deals aus den Marktdaten
function D:Compute()
	D.dirty = false
	wipe(D.list)
	
	local m = DH:Market()
	local s = DH.settings
	
	for itemID, it in pairs(m.items) do
		if it.m and it.m > 0 and it.q and it.q > 0 then
			local vendor = DH:VendorPrice(itemID)
			if vendor and vendor > 0 then
				local allowed, reason = DH.Safety:Allowed(itemID)
				if allowed then
					local veff = D:EffectiveVendor(vendor)
					local stackSize = DH:StackSize(itemID)
					
					if D:Qualifies(it.m, veff, stackSize) then
						local perUnit = veff - it.m
						local maxQty = it.q
						
						-- Testkauf-Limit prüfen
						local budget = DH.Safety:TestBudget(itemID)
						if budget then
							local maxAfford = math.floor(budget / it.m)
							if maxAfford < maxQty then maxQty = maxAfford end
						end
						
						-- Gold-Reserve prüfen
						local cost = it.m * maxQty
						local money = GetMoney()
						local reserve = s.reserve or 0
						if money - cost < reserve then
							local afford = math.floor((money - reserve) / it.m)
							if afford < maxQty then maxQty = math.max(0, afford) end
						end
						
						if maxQty > 0 then
							local cost = it.m * maxQty
							local profit = perUnit * maxQty
							local pct = it.m > 0 and (perUnit / it.m * 100) or 0
							
							table.insert(D.list, {
								id = itemID,
								qty = maxQty,
								avg = it.m,
								maxPrice = it.m,
								vendor = veff,
								perUnit = perUnit,
								cost = cost,
								profit = profit,
								pct = pct,
								stack = stackSize,
								perStack = perUnit * stackSize,
								kind = DH.db.kind[itemID] or "c",
								age = it.t or 0,
								live = it.live,
								test = not DH.Safety:IsVerified(itemID),
							})
						end
					end
				end
			end
		end
	end
	
	D:Sort()
	D:UpdateTotals()
	DH:Fire("DEALS_UPDATED")
end

function D:Sort()
	local s = DH.settings
	local key = s.sortKey or "profit"
	local desc = s.sortDesc ~= false
	
	table.sort(D.list, function(a, b)
		if key == "name" then
			local na, nb = DH:ItemName(a.id), DH:ItemName(b.id)
			return desc and na > nb or na < nb
		elseif key == "qty" then
			return desc and a.qty > b.qty or a.qty < b.qty
		elseif key == "avg" then
			return desc and a.avg > b.avg or a.avg < b.avg
		elseif key == "vendor" then
			return desc and a.vendor > b.vendor or a.vendor < b.vendor
		elseif key == "perUnit" or key == "unit" then
			return desc and a.perUnit > b.perUnit or a.perUnit < b.perUnit
		elseif key == "pct" then
			return desc and a.pct > b.pct or a.pct < b.pct
		elseif key == "stack" then
			return desc and a.perStack > b.perStack or a.perStack < b.perStack
		else -- profit
			return desc and a.profit > b.profit or a.profit < b.profit
		end
	end)
end

function D:UpdateTotals()
	local n, qty, cost, profit = 0, 0, 0, 0
	for _, d in ipairs(D.list) do
		n = n + 1
		qty = qty + d.qty
		cost = cost + d.cost
		profit = profit + d.profit
	end
	D._totals = { n = n, qty = qty, cost = cost, profit = profit }
end

function D:Totals()
	local t = D._totals
	return t.n, t.qty, t.cost, t.profit
end

-- Najer Deal nach erwartetem Gewinn (für Sortierung im Schnellscan)
function D:ExpectedProfit(itemID, ahPrice, qty)
	local vendor = DH:VendorPrice(itemID)
	if not vendor or vendor <= 0 then return 0 end
	local veff = D:EffectiveVendor(vendor)
	if ahPrice >= veff then return 0 end
	return (veff - ahPrice) * (qty or 1)
end
