-- Handwerks-Rechner: Prüft ob sich crafting für Händlerverkauf lohnt
local _, DH = ...
local C = {}
DH.Crafting = C

C.recipes = {}

function C:ScanProfession()
	-- Scannt das Berufsfenster und speichert Rezepte
	if not ProfessionFrame and not CraftFrame then return end
	
	local numRecipes
	if C_TradeSkillUI and C_TradeSkillUI.GetNumRewardTradeSkills then
		numRecipes = C_TradeSkillUI.GetNumRewardTradeSkills()
	elseif GetNumTradeSkills then
		numRecipes = GetNumTradeSkills()
	else
		return
	end
	
	if not numRecipes then return end
	
	for i = 1, numRecipes do
		local name, _, _, _, _, _, _, _, _, link
		if C_TradeSkillUI and C_TradeSkillUI.GetRewardTradeSkillLink then
			link = C_TradeSkillUI.GetRewardTradeSkillLink(i)
			name = C_TradeSkillUI.GetRewardTradeSkillName and C_TradeSkillUI.GetRewardTradeSkillName(i)
		elseif GetTradeSkillLink then
			link = GetTradeSkillLink(i)
			name = GetTradeSkillLine(i)
		end
		
		if link then
			local _, _, _, _, _, _, itemID = strfind(link, "item:(%d+)")
			if itemID then
				itemID = tonumber(itemID)
				C.recipes[itemID] = {
					id = itemID,
					name = name,
					char = UnitName("player"),
				}
			end
		end
	end
	
	DH:Fire("CRAFT_UPDATED")
end

DH:On("TRADE_SKILL_LIST_UPDATE", function()
	C:ScanProfession()
end)

function C:List(charFilter, onlyProfit, sortKey)
	local out = {}
	local m = DH:Market()
	
	for itemID, r in pairs(C.recipes) do
		if not charFilter or charFilter == "all" or r.char == charFilter then
			local it = m.items[itemID]
			local vendor = DH:VendorPrice(itemID)
			if vendor and vendor > 0 and it and it.m and it.m > 0 then
				local cost = it.m -- vereinfachte Materialkosten
				local profit = vendor - cost
				if not onlyProfit or profit > 0 then
					table.insert(out, {
						out = itemID,
						name = r.name,
						cost = cost,
						vendor = vendor,
						profit = profit,
						pct = cost > 0 and (profit / cost * 100) or 0,
					})
				end
			end
		end
	end
	
	if sortKey == "profit" then
		table.sort(out, function(a, b) return a.profit > b.profit end)
	elseif sortKey == "pct" then
		table.sort(out, function(a, b) return a.pct > b.pct end)
	elseif sortKey == "cost" then
		table.sort(out, function(a, b) return a.cost < b.cost end)
	end
	
	return out
end

function C:CharList()
	local chars = {}
	local seen = {}
	for _, r in pairs(C.recipes) do
		if not seen[r.char] then
			seen[r.char] = true
			table.insert(chars, { key = r.char, name = r.char })
		end
	end
	return chars
end

function C:ForgetChar(charName)
	for itemID, r in pairs(C.recipes) do
		if r.char == charName then C.recipes[itemID] = nil end
	end
	DH:Fire("CRAFT_UPDATED")
end
