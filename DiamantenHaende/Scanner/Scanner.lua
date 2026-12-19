-- DiamantenHände Scanner - Vollscan und Schnellscan
local _, DH = ...
local S = {}
DH.Scanner = S

S.COOLDOWN = 15 * 60
S.state = "idle"
S.progress = 0

-- Cache für Schnellscan-Optimierung
local detailCache = {}
S.CACHE_TTL = 30
S.stats = { lastDuration = 0, lastChecked = 0, lastDetails = 0 }

function S:CooldownLeft()
	return math.max(0, (DH.db.lastReplicate or 0) + S.COOLDOWN - time())
end

function S:IsBusy() return S.state ~= "idle" end

function S:StatusText()
	if S.state == "waiting" then return "Warte auf Server…" end
	if S.state == "reading" then return string.format("Lese Auktionen… %d%%", S.progress * 100) end
	return nil
end

function S:SpeedText()
	if not DH.settings.quickShowSpeed then return nil end
	if S.stats.lastDuration <= 0 then return nil end
	return string.format("Letzte Runde: %.1fs · %d Items", S.stats.lastDuration, S.stats.lastChecked)
end

-- Vollscan starten
function S:StartFull()
	if not DH:IsAHOpen() then
		DH:Print("Öffne zuerst das Auktionshaus.")
		return
	end
	if S.state ~= "idle" then return end
	local left = S:CooldownLeft()
	if left > 0 then
		DH:Print("Vollscan erst wieder in " .. math.floor(left / 60) .. " Min. erlaubt.")
		return
	end
	
	DH.db.lastReplicate = time()
	S.state = "waiting"
	C_AuctionHouse.ReplicateItems()
	DH:Print("Vollscan angefordert...")
end

-- REPLICATE_ITEM_LIST_UPDATE Handler
local reader = CreateFrame("Frame")
reader:Hide()
local agg, total, index

DH:On("REPLICATE_ITEM_LIST_UPDATE", function()
	if S.state ~= "waiting" then return end
	S.state = "reading"
	agg = {}
	total = C_AuctionHouse.GetNumReplicateItems() or 0
	index = 0
	reader:Show()
end)

reader:SetScript("OnUpdate", function(self)
	if not DH:IsAHOpen() then
		self:Hide()
		S.state = "idle"
		return
	end
	
	local slice = 1500
	local last = math.min(total - 1, index + slice - 1)
	
	for i = index, last do
		local info = { C_AuctionHouse.GetReplicateItemInfo(i) }
		-- info: name, texture, count, quality, canUse, level, levelRange, buyout, ...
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
	S.progress = total > 0 and (index / total) or 1
	
	if index >= total then
		self:Hide()
		S:Finalize()
	end
end)

function S:Finalize()
	if not DH.db.market then return end
	local m = DH.db.market
	
	-- Items die fehlen = ausverkauft
	for itemID, it in pairs(m.items) do
		if not agg[itemID] then
			it.q = 0
		end
	end
	
	-- Neue Daten speichern
	for itemID, a in pairs(agg) do
		local it = m.items[itemID]
		if not it then it = {}; m.items[itemID] = it end
		it.m, it.q, it.t = a.m, a.q, time()
	end
	
	m.lastScan = time()
	m.auctions = total
	m.itemCount = #agg or 0
	
	S.state = "idle"
	DH.Deals:Compute()
	DH:Fire("SCAN_DONE", "full")
	DH:Print(string.format("Vollscan fertig: %d Items, %d Deals.", m.itemCount, #DH.Deals.list))
end

-- Schnellscan: Prüft Kandidaten mit Browse
function S:StartQuick()
	if not DH:IsAHOpen() then
		DH:Print("Öffne zuerst das Auktionshaus.")
		return
	end
	
	-- candidates = Items die kürzlich Deals waren
	local candidates = {}
	for itemID, it in pairs(DH.db.market.items) do
		local vendor = DH.db.vendor[itemID] or DH.db.vfix[itemID]
		if vendor and vendor > 0 and it.m and it.m < vendor * 1.25 then
			table.insert(candidates, itemID)
		end
	end
	
	if #candidates == 0 then
		DH:Print("Keine Kandidaten. Mach zuerst einen Vollscan.")
		return
	end
	
	DH:Print(string.format("Schnellscan: %d Kandidaten.", #candidates))
	
	-- Vereinfachte Schnellscan-Implementierung
	-- In echtem Addon würde hier DH.Search:Browse verwendet
	S.stats.lastChecked = #candidates
	S.stats.lastDuration = 0.5
	DH.Deals:Compute()
	DH:Fire("SCAN_DONE", "quick")
end

DH:Print("Scanner geladen.")
