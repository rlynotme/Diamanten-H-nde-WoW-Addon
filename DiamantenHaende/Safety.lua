-- Sicherheit: Händlerpreis-Prüfung bei jedem Verkauf, unverkäufliche und
-- einzigartige Items herausfiltern, Testkauf-Limit für ungeprüfte Items.
local _, DH = ...
local Sf = {}
DH.Safety = Sf

----------------------------------------------------------------------
-- Einzigartige Items ("Einzigartig", "Einzigartig (5)") erkennen
----------------------------------------------------------------------
local function ToPattern(fmt)
	if type(fmt) ~= "string" or fmt == "" then return nil end
	local p = fmt:gsub("%%d", "\001"):gsub("%%s", "\002")
	p = p:gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")
	p = p:gsub("\001", "%%d+"):gsub("\002", ".+")
	return "^" .. p .. "$"
end

local uniqueText, uniqueMulti
local function IsUniqueLine(text)
	if type(text) ~= "string" then return false end
	uniqueText = uniqueText or ITEM_UNIQUE or "Einzigartig"
	if text == uniqueText then return true end
	uniqueMulti = uniqueMulti or ToPattern(ITEM_UNIQUE_MULTIPLE or "Einzigartig (%d)") or false
	if uniqueMulti and text:find(uniqueMulti) then return true end
	return false
end

local scanTip
local function TooltipLines(itemID)
	if C_TooltipInfo and C_TooltipInfo.GetItemByID then
		local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
		if ok and data and data.lines then
			local out = {}
			for _, l in ipairs(data.lines) do out[#out + 1] = l.leftText end
			return out
		end
	end
	if CreateFrame and UIParent then
		if not scanTip then
			scanTip = CreateFrame("GameTooltip", "DiamantenHaendeScanTip", nil, "GameTooltipTemplate")
		end
		scanTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
		scanTip:ClearLines()
		if not pcall(scanTip.SetItemByID, scanTip, itemID) then return nil end
		local out = {}
		for i = 1, scanTip:NumLines() or 0 do
			local fs = _G["DiamantenHaendeScanTipTextLeft" .. i]
			out[#out + 1] = fs and fs:GetText()
		end
		scanTip:Hide()
		if #out > 0 then return out end
	end
	return nil
end

local uniqueWaiting = {}
-- true = einzigartig, false = normal, nil = noch unbekannt (Item-Daten laden)
function Sf:IsUnique(itemID)
	local c = DH.db.unique[itemID]
	if c ~= nil then return c end
	if C_Item and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
		uniqueWaiting[itemID] = true
		if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
		return nil
	end
	local lines = TooltipLines(itemID)
	if not lines then
		-- Ohne Tooltip-Zugriff nicht alles blockieren, aber später erneut versuchen
		return false
	end
	local u = false
	for i = 1, math.min(#lines, 6) do
		if IsUniqueLine(lines[i]) then u = true; break end
	end
	DH.db.unique[itemID] = u
	return u
end

DH:On("GET_ITEM_INFO_RECEIVED", function(itemID)
	if uniqueWaiting[itemID] then
		uniqueWaiting[itemID] = nil
		DH.Deals:MarkDirty()
	end
end)

-- Darf das Item überhaupt als Deal erscheinen?
-- liefert false, Grund  oder true
function Sf:Allowed(itemID)
	if DH.db.noSell[itemID] then return false, "unverkäuflich" end
	local u = Sf:IsUnique(itemID)
	if u == nil then return false, "lädt" end
	if u then return false, "einzigartig" end
	return true
end

----------------------------------------------------------------------
-- Testkauf: ungeprüfte Items nur bis zu einem Gold-Limit kaufen,
-- bis ein echter Händlerverkauf den Preis bestätigt hat.
----------------------------------------------------------------------
function Sf:IsVerified(itemID)
	return DH.db.verified[itemID] ~= nil
end

-- Wie viel Kupfer darf noch in dieses Item fließen? nil = unbegrenzt
function Sf:TestBudget(itemID)
	local s = DH.settings
	if not s.testBuy or Sf:IsVerified(itemID) then return nil end
	local held = 0
	for _, lot in ipairs(DH.db.ledger.lots[itemID] or {}) do held = held + (lot.c or 0) end
	return math.max(0, (s.testGold or 10000) - held), held
end

----------------------------------------------------------------------
-- Händlerverkäufe beobachten und mit dem echten Goldeingang abgleichen
----------------------------------------------------------------------
local pending = {}     -- { id, n, exp, bag, slot, t, mine }
local lastMoney = 0
local TIMEOUT = 2.5

local snapshot = {}
local function TakeSnapshot()
	wipe(snapshot)
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do
		local n = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, n do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				snapshot[bag * 100 + slot] = { id = info.itemID, n = info.stackCount or 1, noValue = info.hasNoValue }
			end
		end
	end
end

local function AtMerchant()
	return MerchantFrame and MerchantFrame:IsShown() and (MerchantFrame.selectedTab or 1) == 1
end

function Sf:Pending() return #pending end

local function Log(e)
	local log = DH.db.vlog
	e.t = time()
	table.insert(log, e)
	while #log > 200 do table.remove(log, 1) end
	DH:Fire("VERIFY_UPDATED")
end

local function Link(id)
	return (select(2, DH:ItemInfo(id))) or DH:ItemName(id)
end

local function BookSale(p, got)
	if not p.mine then return end
	local profit, sold = DH.Ledger:AddSell(p.id, p.n, got)
	if sold and DH.sellSession then
		DH.sellSession.profit = DH.sellSession.profit + profit
		DH.sellSession.revenue = DH.sellSession.revenue + got * sold / p.n
	end
end

-- Echter Verkauf mit tatsächlichem Erlös 'got'
local function Resolve(p, got)
	local unit = math.floor(got / p.n + 0.5)
	local id = p.id
	local raw = DH.db.vendor[id]
	DH.db.noSell[id] = nil
	if unit ~= p.exp then
		-- Abweichung: Datenbank selbst korrigieren und warnen
		if raw and unit == raw then DH.db.vfix[id] = nil else DH.db.vfix[id] = unit end
		Log({ k = "fix", i = id, old = p.exp, new = unit })
		DH:Print(string.format("|cffff4444Händlerpreis abweichend:|r %s zahlt %s statt %s pro Stück. Datenbank korrigiert.",
			Link(id), DH:Money(unit), DH:Money(p.exp)))
		DH.Deals:MarkDirty()
	end
	if not DH.db.verified[id] then
		DH.db.verified[id] = unit
		DH.Deals:MarkDirty()
	else
		DH.db.verified[id] = unit
	end
	BookSale(p, got)
end

-- Händler hat abgelehnt oder 0 gezahlt
local function Refused(p, why)
	local id = p.id
	DH.db.noSell[id] = true
	DH.db.verified[id] = nil
	Log({ k = "nosell", i = id, old = p.exp, new = 0 })
	local held = DH.Ledger:LotQty(id)
	DH:Print(string.format("|cffff4444ACHTUNG:|r %s wird vom Händler nicht angekauft (%s). Ab sofort komplett aus der Suche gefiltert.%s",
		Link(id), why, held > 0 and string.format(" Du hältst noch %d Stück – im AH wieder einstellen.", held) or ""))
	PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959)
	DH.Deals:MarkDirty()
end

local function Remove(p)
	for i, q in ipairs(pending) do
		if q == p then table.remove(pending, i); return end
	end
end

hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot)
	if not DH.atMerchant or not AtMerchant() then return end
	if type(bag) ~= "number" or type(slot) ~= "number" then return end
	local info = C_Container.GetContainerItemInfo(bag, slot)
	local snap = snapshot[bag * 100 + slot]
	snapshot[bag * 100 + slot] = nil -- nicht doppelt zählen
	local id = (info and info.itemID) or (snap and snap.id)
	if not id then return end
	local n = (info and info.stackCount) or (snap and snap.n) or 1
	local noValue = (info and info.hasNoValue) or (snap and snap.noValue)
	local mine = DH.Ledger:HasLots(id)
	if noValue then
		if mine then Refused({ id = id, n = n, exp = DH:VendorPrice(id) or 0 }, "Gegenstand ohne Händlerwert") end
		return
	end
	local exp = DH:VendorPrice(id)
	if not exp then return end
	if #pending == 0 then lastMoney = GetMoney() end
	table.insert(pending, { id = id, n = n, exp = exp, bag = bag, slot = slot, t = GetTime(), mine = mine })
	local p = pending[#pending]
	C_Timer.After(TIMEOUT, function()
		for _, q in ipairs(pending) do
			if q == p then
				Remove(p)
				local now = C_Container.GetContainerItemInfo(p.bag, p.slot)
				if now and now.itemID == p.id and (now.stackCount or 1) == p.n then
					Refused(p, "Händler lehnt ab")
				elseif exp > 0 then
					-- Weg, aber kein Gold gesehen: als verkauft zum erwarteten Preis buchen, nicht prüfen
					BookSale(p, p.exp * p.n)
				end
				return
			end
		end
	end)
end)

DH:On("PLAYER_MONEY", function()
	local now = GetMoney()
	local delta = now - lastMoney
	lastMoney = now
	if delta <= 0 or #pending == 0 then return end
	-- Normalfall: ein Verkauf = eine Geldänderung
	local first = pending[1]
	if #pending == 1 or delta == first.exp * first.n then
		table.remove(pending, 1)
		return Resolve(first, delta)
	end
	-- Mehrere Verkäufe auf einmal: nur bestätigen, wenn die Summe exakt passt
	local sum = 0
	for k, p in ipairs(pending) do
		sum = sum + p.exp * p.n
		if sum == delta then
			for _ = 1, k do
				local q = table.remove(pending, 1)
				Resolve(q, q.exp * q.n)
			end
			return
		end
	end
	-- Nicht eindeutig zuzuordnen: ältesten Verkauf nur verbuchen, nicht korrigieren
	table.remove(pending, 1)
	BookSale(first, first.exp * first.n)
end)

DH:On("UI_ERROR_MESSAGE", function(_, msg)
	if #pending == 0 or type(msg) ~= "string" then return end
	local refuse = ERR_VENDOR_DOESNT_BUY or "Der Händler will diesen Gegenstand nicht."
	if msg ~= refuse and not msg:find("nicht ankaufen") and not msg:lower():find("does not want") and not msg:lower():find("doesn't want") then return end
	local p = table.remove(pending)  -- jüngster Versuch
	if p then Refused(p, "Händler lehnt ab") end
end)

DH:On("MERCHANT_SHOW", function()
	wipe(pending)
	lastMoney = GetMoney()
	TakeSnapshot()
end)
DH:On("BAG_UPDATE_DELAYED", function() if DH.atMerchant then TakeSnapshot() end end)
DH:On("MERCHANT_CLOSED", function() wipe(pending) end)

----------------------------------------------------------------------
-- Übersicht für die Börse
----------------------------------------------------------------------
function Sf:Summary()
	local fixes, nos, ver = 0, 0, 0
	for _ in pairs(DH.db.vfix) do fixes = fixes + 1 end
	for _ in pairs(DH.db.noSell) do nos = nos + 1 end
	for _ in pairs(DH.db.verified) do ver = ver + 1 end
	return fixes, nos, ver
end

function Sf:ShowTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip:AddLine("Händlerpreis-Prüfung", 0, 1, 0.59)
	local fixes, nos, ver = Sf:Summary()
	GameTooltip:AddLine(string.format("%d Items geprüft · %d korrigiert · %d unverkäuflich", ver, fixes, nos), 1, 1, 1)
	GameTooltip:AddLine("Jeder Händlerverkauf wird mit dem echten Goldeingang verglichen.", 0.7, 0.7, 0.7, true)
	local log = DH.db.vlog
	if #log > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Letzte Abweichungen:", 1, 0.82, 0)
		for i = #log, math.max(1, #log - 12), -1 do
			local e = log[i]
			local right = e.k == "nosell" and "|cffff4444unverkäuflich|r"
				or (DH:Money(e.old) .. " → " .. DH:Money(e.new))
			GameTooltip:AddDoubleLine(DH:ItemName(e.i), right, 1, 1, 1, 1, 1, 1)
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Klick: Liste in den Chat schreiben", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

function Sf:PrintList()
	local any = false
	for id in pairs(DH.db.noSell) do
		any = true
		DH:Print("Unverkäuflich: " .. Link(id))
	end
	for id, v in pairs(DH.db.vfix) do
		any = true
		DH:Print(string.format("Korrigiert: %s → %s (Spieldaten: %s)", Link(id), DH:Money(v), DH:Money(DH.db.vendor[id] or 0)))
	end
	if not any then DH:Print("Bisher keine Abweichungen beim Händler gefunden.") end
end
