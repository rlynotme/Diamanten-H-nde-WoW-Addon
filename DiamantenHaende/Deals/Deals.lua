-- DiamantenHände Deals - Deal-Berechnung
local _, DH = ...
local D = {}
DH.Deals = D

D.list = {}
D.dirty = true

function D:MarkDirty()
	D.dirty = true
end

-- Effektiver Händlerpreis (mit Sicherheitsabzug)
function D:EffectiveVendor(base)
	if not base or base <= 0 then return 0 end
	local safety = (DH.settings.safety or 0) / 100
	return math.floor(base * (1 - safety) + 0.5)
end

-- Prüft ob ein Preis einen Deal darstellt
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

-- Erwarteter Gewinn für Sortierung
function D:ExpectedProfit(itemID, ahPrice, qty)
	local vendor = DH.db.vendor[itemID] or DH.db.vfix[itemID]
	if not vendor or vendor <= 0 then return 0 end
	local veff = D:EffectiveVendor(vendor)
	if ahPrice >= veff then return 0 end
	return (veff - ahPrice) * (qty or 1)
end

-- Berechnet alle Deals aus den Marktdaten
function D:Compute()
	D.dirty = false
	wipe(D.list)
	
	if not DH.db or not DH.db.market then return end
	local m = DH.db.market
	
	for itemID, it in pairs(m.items) do
		if it.m and it.m > 0 and it.q and it.q > 0 then
			local vendor = DH.db.vfix[itemID] or DH.db.vendor[itemID]
			if vendor and vendor > 0 then
				-- Sicherheits-Checks
				if not DH.db.noSell[itemID] and not DH.db.unique[itemID] then
					local veff = D:EffectiveVendor(vendor)
					local stackSize = DH:StackSize(itemID)
					
					if D:Qualifies(it.m, veff, stackSize) then
						local perUnit = veff - it.m
						local maxQty = it.q
						
						-- Gold-Reserve prüfen
						local money = GetMoney()
						local reserve = DH.settings.reserve or 0
						local cost = it.m * maxQty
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
								vendor = veff,
								perUnit = perUnit,
								cost = cost,
								profit = profit,
								pct = pct,
								stack = stackSize,
								perStack = perUnit * stackSize,
							})
						end
					end
				end
			end
		end
	end
	
	D:Sort()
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
		elseif key == "profit" then
			return desc and a.profit > b.profit or a.profit < b.profit
		elseif key == "pct" then
			return desc and a.pct > b.pct or a.pct < b.pct
		elseif key == "perUnit" then
			return desc and a.perUnit > b.perUnit or a.perUnit < b.perUnit
		end
		return desc and a.profit > b.profit or a.profit < b.profit
	end)
end

function D:Totals()
	local n, qty, cost, profit = 0, 0, 0, 0
	for _, d in ipairs(D.list) do
		n = n + 1
		qty = qty + d.qty
		cost = cost + d.cost
		profit = profit + d.profit
	end
	return n, qty, cost, profit
end

DH:Print("Deals geladen.")
