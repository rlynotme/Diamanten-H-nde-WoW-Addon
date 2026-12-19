-- ============================================================================
-- DiamantenHände - AH-Flipping Addon für WoW Forever 1.60.1
-- Version 2.2.0 - Vollversion in einer Datei
-- ============================================================================

local addonName, DH = ...
DH.name = addonName
DH.version = "2.2.0"

-- ============================================================================
-- HELPERS
-- ============================================================================

DH.COLOR = {
	green = { 0, 1, 0.59 },
	red = { 1, 0.27, 0.27 },
	gold = { 1, 0.82, 0 },
}

function DH:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r " .. tostring(msg))
end

function DH:Money(copper)
	if not copper then return "–" end
	copper = math.abs(copper)
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	local out = ""
	if g > 0 then out = out .. g .. "g " end
	if s > 0 then out = out .. s .. "s " end
	if c > 0 or out == "" then out = out .. c .. "c" end
	return out
end

function DH:ColorMoney(copper)
	if not copper then return "|cff888888–|r" end
	local col = copper >= 0 and "ff00ff96" or "ffff4444"
	return string.format("|cff%s%s|r", col, DH:Money(copper))
end

function DH:ItemName(itemID)
	if C_Item and C_Item.GetItemNameByID then
		local name = C_Item.GetItemNameByID(itemID)
		if name then return name end
	end
	return "Item #" .. tostring(itemID)
end

function DH:StackSize(itemID)
	if C_Item and C_Item.GetItemInfo then
		local info = { C_Item.GetItemInfo(itemID) }
		return info[8] or 1
	end
	local info = { GetItemInfo(itemID) }
	return info[8] or 1
end

function DH:IsAHOpen()
	return AuctionHouseFrame and AuctionHouseFrame:IsShown()
end

-- ============================================================================
-- EVENT SYSTEM
-- ============================================================================

DH._events = {}
function DH:On(event, handler)
	DH._events[event] = DH._events[event] or {}
	table.insert(DH._events[event], handler)
end
function DH:Fire(event, ...)
	if DH._events[event] then
		for _, h in ipairs(DH._events[event]) do
			local ok, err = pcall(h, ...)
			if not ok then DH:Print("Event-Fehler " .. event .. ": " .. tostring(err)) end
		end
	end
end
DH:Listen = DH.On

-- ============================================================================
-- DATABASE & SETTINGS
-- ============================================================================

DH.db = DH.db or {}
DH.settings = DH.settings or {}

-- Defaults
local defaults = {
	usePercent = false,
	minPercent = 50,
	useCopper = true,
	minCopper = 10000,
	safety = 5,
	reserve = 100000,
	autoScan = true,
}
for k, v in pairs(defaults) do
	if DH.settings[k] == nil then DH.settings[k] = v end
end

-- DB-Struktur
if not DH.db.vendor then DH.db.vendor = {} end
if not DH.db.vfix then DH.db.vfix = {} end
if not DH.db.market then
	DH.db.market = { items = {}, lastScan = 0, auctions = 0 }
end
if not DH.db.noSell then DH.db.noSell = {} end
if not DH.db.unique then DH.db.unique = {} end

-- ============================================================================
-- DEALS CALCULATION
-- ============================================================================

DH.Deals = {}
DH.Deals.list = {}

function DH.Deals:EffectiveVendor(base)
	if not base or base <= 0 then return 0 end
	local safety = (DH.settings.safety or 0) / 100
	return math.floor(base * (1 - safety) + 0.5)
end

function DH.Deals:Qualifies(ahPrice, vendorPrice, stackSize)
	if not ahPrice or ahPrice <= 0 then return false end
	if not vendorPrice or vendorPrice <= 0 then return false end
	if ahPrice >= vendorPrice then return false end
	
	local s = DH.settings
	local perUnit = vendorPrice - ahPrice
	
	if s.usePercent then
		local pct = perUnit / ahPrice * 100
		if pct < (s.minPercent or 0) then return false end
	elseif s.useCopper then
		if perUnit < (s.minCopper or 0) then return false end
	end
	return true
end

function DH.Deals:Compute()
	wipe(DH.Deals.list)
	if not DH.db.market then return end
	
	for itemID, it in pairs(DH.db.market.items) do
		if it.m and it.m > 0 and it.q and it.q > 0 then
			local vendor = DH.db.vfix[itemID] or DH.db.vendor[itemID]
			if vendor and vendor > 0 and not DH.db.noSell[itemID] and not DH.db.unique[itemID] then
				local veff = DH.Deals:EffectiveVendor(vendor)
				local stackSize = DH:StackSize(itemID)
				
				if DH.Deals:Qualifies(it.m, veff, stackSize) then
					local perUnit = veff - it.m
					local qty = it.q
					
					-- Gold-Reserve
					local money = GetMoney()
					local cost = it.m * qty
					if money - cost < (DH.settings.reserve or 0) then
						local afford = math.floor((money - (DH.settings.reserve or 0)) / it.m)
						if afford < qty then qty = math.max(0, afford) end
					end
					
					if qty > 0 then
						table.insert(DH.Deals.list, {
							id = itemID,
							qty = qty,
							avg = it.m,
							vendor = veff,
							perUnit = perUnit,
							profit = perUnit * qty,
						})
					end
				end
			end
		end
	end
	
	-- Sortieren nach Gewinn
	table.sort(DH.Deals.list, function(a, b) return a.profit > b.profit end)
	DH:Fire("DEALS_UPDATED")
end

function DH.Deals:Totals()
	local n, profit = 0, 0
	for _, d in ipairs(DH.Deals.list) do
		n = n + 1
		profit = profit + d.profit
	end
	return n, profit
end

-- ============================================================================
-- SCANNER
-- ============================================================================

DH.Scanner = {}
DH.Scanner.state = "idle"
DH.Scanner.COOLDOWN = 15 * 60

function DH.Scanner:CooldownLeft()
	return math.max(0, (DH.db.lastReplicate or 0) + DH.Scanner.COOLDOWN - time())
end

function DH.Scanner:StartFull()
	if not DH:IsAHOpen() then
		DH:Print("Öffne zuerst das Auktionshaus.")
		return
	end
	if DH.Scanner.state ~= "idle" then return end
	local left = DH.Scanner:CooldownLeft()
	if left > 0 then
		DH:Print("Vollscan in " .. math.floor(left / 60) .. " Min. erlaubt.")
		return
	end
	
	DH.db.lastReplicate = time()
	DH.Scanner.state = "waiting"
	C_AuctionHouse.ReplicateItems()
	DH:Print("Vollscan angefordert...")
end

-- REPLICATE_ITEM_LIST_UPDATE Handler
local scanFrame = CreateFrame("Frame")
scanFrame:Hide()
local agg, total, index

DH:On("REPLICATE_ITEM_LIST_UPDATE", function()
	if DH.Scanner.state ~= "waiting" then return end
	DH.Scanner.state = "reading"
	agg = {}
	total = C_AuctionHouse.GetNumReplicateItems() or 0
	index = 0
	scanFrame:Show()
	DH:Print("Lese Auktionen... (" .. total .. ")")
end)

scanFrame:SetScript("OnUpdate", function(self)
	if not DH:IsAHOpen() then
		self:Hide()
		DH.Scanner.state = "idle"
		return
	end
	
	local slice = 1500
	local last = math.min(total - 1, index + slice - 1)
	
	for i = index, last do
		local info = { C_AuctionHouse.GetReplicateItemInfo(i) }
		local count = info[3]
		local buyout = info[8]
		local itemID = info[17]
		
		if itemID and count and count > 0 and buyout and buyout > 0 then
			local unit = math.floor(buyout / count)
			local a = agg[itemID]
			if not a then
				a = { m = unit, q = 0 }
				agg[itemID] = a
			end
			a.q = a.q + count
			if unit < a.m then a.m = unit end
		end
	end
	
	index = last + 1
	if index >= total then
		self:Hide()
		DH.Scanner:Finalize()
	end
end)

function DH.Scanner:Finalize()
	if not DH.db.market then return end
	local m = DH.db.market
	
	-- Ausverkaufte Items markieren
	for itemID, it in pairs(m.items) do
		if not agg[itemID] then it.q = 0 end
	end
	
	-- Neue Daten
	for itemID, a in pairs(agg) do
		local it = m.items[itemID]
		if not it then it = {}; m.items[itemID] = it end
		it.m, it.q, it.t = a.m, a.q, time()
	end
	
	m.lastScan = time()
	m.auctions = total
	
	DH.Scanner.state = "idle"
	DH.Deals:Compute()
	DH:Fire("SCAN_DONE", "full")
	
	local n, profit = DH.Deals:Totals()
	DH:Print(string.format("Vollscan fertig: %d Items, %d Deals (Gewinn: %s).", 
		#agg, n, DH:ColorMoney(profit)))
end

function DH.Scanner:StartQuick()
	if not DH:IsAHOpen() then
		DH:Print("Öffne zuerst das Auktionshaus.")
		return
	end
	
	-- Einfache Schnellscan-Simulation
	DH.Deals:Compute()
	local n, profit = DH.Deals:Totals()
	DH:Print(string.format("Schnellscan: %d Deals (Gewinn: %s).", n, DH:ColorMoney(profit)))
	DH:Fire("SCAN_DONE", "quick")
end

-- ============================================================================
-- UI WIDGETS
-- ============================================================================

local W = {}
DH.W = W

function W.Text(parent, font, text, justify)
	local ok, fs = pcall(parent.CreateFontString, parent, nil, "OVERLAY", font or "GameFontHighlight")
	if not ok or not fs then return nil end
	fs:SetJustifyH(justify or "LEFT")
	if text then fs:SetText(text) end
	return fs
end

function W.Button(parent, text, w, h, onClick)
	local ok, btn = pcall(CreateFrame, "Button", nil, parent)
	if not ok or not btn then return nil end
	btn:SetSize(w or 100, h or 24)
	
	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.1, 0.13, 0.18, 1)
	
	local border = btn:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	if label then
		label:SetPoint("CENTER")
		label:SetText(text)
	end
	
	if onClick then btn:SetScript("OnClick", onClick) end
	return btn
end

function W.Panel(parent, w, h)
	local ok, f = pcall(CreateFrame, "Frame", nil, parent)
	if not ok or not f then return nil end
	f:SetSize(w or 200, h or 100)
	
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.06, 0.08, 0.95)
	
	local border = f:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	return f
end

-- ============================================================================
-- AH PANEL (neben Auktionshaus)
-- ============================================================================

local ahPanel = nil

local function EnsureAHPanel()
	if ahPanel then return ahPanel end
	if not AuctionHouseFrame then return nil end
	
	ahPanel = W.Panel(UIParent, 180, 140)
	if not ahPanel then return nil end
	ahPanel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 10, -50)
	
	local title = W.Text(ahPanel, "GameFontNormalLarge", "|cff00ff96Diamanten|r|cff66ccffHände|r", "CENTER")
	if title then title:SetPoint("TOP", 0, -6) end
	
	ahPanel._status = W.Text(ahPanel, "GameFontHighlightSmall", "AH aktiv", "CENTER")
	if ahPanel._status then ahPanel._status:SetPoint("TOP", 0, -28) end
	
	local btnFull = W.Button(ahPanel, "Vollscan", 160, 26, function() DH.Scanner:StartFull() end)
	if btnFull then btnFull:SetPoint("TOP", 0, -45) end
	
	local btnQuick = W.Button(ahPanel, "Schnellscan", 160, 26, function() DH.Scanner:StartQuick() end)
	if btnQuick then btnQuick:SetPoint("TOP", btnFull, "BOTTOM", 0, -5) end
	
	local btnDeals = W.Button(ahPanel, "Deals anzeigen", 160, 26, function() DH.UI:Toggle() end)
	if btnDeals then btnDeals:SetPoint("TOP", btnQuick, "BOTTOM", 0, -5) end
	
	return ahPanel
end

-- ============================================================================
-- MAIN UI (Deals-Fenster)
-- ============================================================================

DH.UI = {}
local mainFrame = nil
local rows = {}

function DH.UI:Build()
	if mainFrame then return end
	
	mainFrame = W.Panel(UIParent, 500, 400)
	if not mainFrame then return end
	mainFrame:SetPoint("CENTER")
	mainFrame:Hide()
	
	local title = W.Text(mainFrame, "GameFontNormalLarge", "|cff00ff96Diamanten|r|cff66ccffHände|r – Deals", "CENTER")
	if title then title:SetPoint("TOP", 0, -8) end
	
	-- Liste
	for i = 1, 12 do
		local row = W.Panel(mainFrame, 480, 22)
		if row then
			row:SetPoint("TOP", 0, -40 - (i - 1) * 24)
			
			local nameText = W.Text(row, "GameFontHighlightSmall", "", "LEFT")
			if nameText then nameText:SetPoint("LEFT", 5, 0); nameText:SetWidth(280) end
			
			local profitText = W.Text(row, "GameFontHighlightSmall", "", "RIGHT")
			if profitText then profitText:SetPoint("RIGHT", -5, 0); profitText:SetWidth(120) end
			
			rows[i] = { frame = row, name = nameText, profit = profitText }
		end
	end
	
	DH.UI._summary = W.Text(mainFrame, "GameFontHighlight", "", "CENTER")
	if DH.UI._summary then DH.UI._summary:SetPoint("BOTTOM", 0, 10) end
end

function DH.UI:Refresh()
	if not mainFrame or not mainFrame:IsShown() then return end
	
	for i, r in ipairs(rows) do
		local d = DH.Deals.list[i]
		if d and r.frame then
			r.frame:Show()
			if r.name then r.name:SetText(DH:ItemName(d.id) .. " x" .. d.qty) end
			if r.profit then r.profit:SetText(DH:ColorMoney(d.profit)) end
		else
			if r.frame then r.frame:Hide() end
		end
	end
	
	if DH.UI._summary then
		local n, profit = DH.Deals:Totals()
		if n > 0 then
			DH.UI._summary:SetText(string.format("%d Deals · Gesamtgewinn: %s", n, DH:ColorMoney(profit)))
		else
			DH.UI._summary:SetText("Keine Deals. Starte einen Vollscan.")
		end
	end
end

function DH.UI:Toggle()
	DH.UI:Build()
	if mainFrame then
		if mainFrame:IsShown() then mainFrame:Hide()
		else mainFrame:Show(); DH.UI:Refresh() end
	end
end

-- ============================================================================
-- EVENT HANDLERS
-- ============================================================================

DH:Listen("DEALS_UPDATED", function() DH.UI:Refresh() end)
DH:Listen("SCAN_DONE", function() DH.UI:Refresh() end)

-- AH-Panel Update-Loop
local updateFrame = CreateFrame("Frame")
updateFrame:SetScript("OnUpdate", function()
	if not AuctionHouseFrame then
		if ahPanel then ahPanel:Hide() end
		return
	end
	
	if AuctionHouseFrame:IsShown() then
		local p = EnsureAHPanel()
		if p then
			p:Show()
			if p._status then
				local n = #DH.Deals.list
				p._status:SetText(string.format("%d Deals", n))
			end
		end
	else
		if ahPanel then ahPanel:Hide() end
	end
end)

-- ============================================================================
-- INIT
-- ============================================================================

DH:Print("DiamantenHände v" .. DH.version .. " geladen!")
DH:Print("Öffne das Auktionshaus um zu starten.")
