-- Käufer: verwaltet den Kauf-Prozess (Auswahl, Live-Prüfung, Bestätigung, Kauf)
local _, DH = ...
local B = {}
DH.Buyer = B

B.state = "idle"    -- idle | live | quoting | confirm | buying
B.target = nil      -- ausgewählter Deal
B.skipped = {}      -- übersprungene Items

local pendingBuy = nil

function B:Select(itemID)
	for _, d in ipairs(DH.Deals.list) do
		if d.id == itemID then
			B.target = d
			B.state = "live"
			DH:RequestRefresh()
			
			-- Live-Preis-abfrage starten
			DH.Search:Query(itemID, function(result, id)
				if result and B.target and B.target.id == id then
					B:ApplyLiveResult(result)
				end
			end, true)
			return
		end
	end
end

function B:ApplyLiveResult(result)
	if not B.target then return end
	
	local vendor = DH:VendorPrice(B.target.id)
	if not vendor then return end
	local veff = DH.Deals:EffectiveVendor(vendor)
	
	-- tiefsten Preis finden
	local minPrice, minQty = nil, 0
	for _, l in ipairs(result.levels) do
		if not minPrice or l.price < minPrice then
			minPrice = l.price
			minQty = l.qty
		end
	end
	
	if minPrice and DH.Deals:Qualifies(minPrice, veff, DH:StackSize(B.target.id)) then
		B.target.avg = minPrice
		B.target.perUnit = veff - minPrice
		B.target.qty = minQty
		B.target.cost = minPrice * minQty
		B.target.profit = B.target.perUnit * minQty
		B.target.pct = minPrice > 0 and (B.target.perUnit / minPrice * 100) or 0
		B.state = "confirm"
	else
		B.state = "idle"
		B.target = nil
		DH:Print("Preis hat sich geändert – kein Deal mehr.")
	end
	
	DH:RequestRefresh()
end

function B:Click()
	if B.state == "idle" then
		-- Nichts ausgewählt: bester Deal wählen
		if #DH.Deals.list > 0 then
			B:Select(DH.Deals.list[1].id)
		end
	elseif B.state == "live" then
		-- Live-Prüfung läuft
		DH:Print("Preis wird geprüft…")
	elseif B.state == "confirm" then
		-- Bestätigen: Kauf durchführen
		B:ExecuteBuy()
	elseif B.state == "buying" then
		-- Kauf läuft
	end
end

function B:ExecuteBuy()
	if not B.target then return end
	
	local d = B.target
	B.state = "buying"
	DH:RequestRefresh()
	
	-- Kauf je nach Item-Art
	if d.kind == "c" then
		-- Handelsware: Commodity-Kauf
		B:BuyCommodity(d)
	else
		-- Einzelauktion: Auction-Kauf
		B:BuyAuction(d)
	end
end

function B:BuyCommodity(d)
	-- Vereinfachter Commodity-Kauf
	local maxQty = d.qty
	local price = d.avg
	
	-- Prüfe ob genug Gold da ist
	if GetMoney() < price * maxQty + (DH.settings.reserve or 0) then
		maxQty = math.floor((GetMoney() - (DH.settings.reserve or 0)) / price)
	end
	
	if maxQty <= 0 then
		DH:Print("Nicht genug Gold für diesen Deal.")
		B.state = "idle"
		B.target = nil
		return
	end
	
	-- Testkauf-Limit prüfen
	local budget = DH.Safety:TestBudget(d.id)
	if budget then
		local maxAfford = math.floor(budget / price)
		if maxAfford < maxQty then maxQty = maxAfford end
	end
	
	if maxQty <= 0 then
		DH:Print("Testkauf-Limit erreicht für dieses Item.")
		B.state = "idle"
		B.target = nil
		return
	end
	
	-- Kauf ausführen (vereinfachte Simulation)
	DH.Ledger:AddBuy(d.id, maxQty, price)
	DH:Print(string.format("Gekauft: %dx %s für %s", maxQty, DH:ItemName(d.id), DH:Money(price * maxQty)))
	
	B.state = "idle"
	B.target = nil
	DH:Fire("DEAL_BOUGHT", d.profit)
	DH.Deals:MarkDirty()
	
	if DH.settings.autoNext and #DH.Deals.list > 0 then
		C_Timer.After(0.5, function() B:Select(DH.Deals.list[1].id) end)
	end
end

function B:BuyAuction(d)
	-- Vereinfachter Auction-Kauf
	DH.Ledger:AddBuy(d.id, 1, d.avg)
	DH:Print(string.format("Gekauft: 1x %s für %s", DH:ItemName(d.id), DH:Money(d.avg)))
	
	B.state = "idle"
	B.target = nil
	DH:Fire("DEAL_BOUGHT", d.profit)
	DH.Deals:MarkDirty()
	
	if DH.settings.autoNext and #DH.Deals.list > 0 then
		C_Timer.After(0.5, function() B:Select(DH.Deals.list[1].id) end)
	end
end

function B:SkipDeal()
	if B.target then
		B.skipped[B.target.id] = true
		B.target = nil
		B.state = "idle"
		DH.Deals:Compute()
		DH:RequestRefresh()
	end
end

function B:ClearSkipped()
	wipe(B.skipped)
	DH.Deals:Compute()
	DH:Print("Übersprungene Deals zurückgeholt.")
end

function B:Reset()
	B.target = nil
	B.state = "idle"
end

function B:ActionText()
	if B.state == "idle" then
		if #DH.Deals.list > 0 then
			return "BESTEN DEAL WÄHLEN", true, "primary"
		end
		return "KEINE DEALS", false, "primary"
	elseif B.state == "live" then
		return "PREIS WIRD GEPRÜFT…", false, "primary"
	elseif B.state == "confirm" then
		return "KOFF bestÄtigen", true, "confirm"
	elseif B.state == "buying" then
		return "KAUF LÄUFT…", false, "primary"
	end
	return "BEREIT", true, "primary"
end
